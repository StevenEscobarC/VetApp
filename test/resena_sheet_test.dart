import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/widgets/resena_sheet.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_directorio.dart';

const _maria = AuthProfile(
  id: 'cli-user-2',
  nombre: 'María Gómez',
  email: 'maria@vetapp.co',
  rol: 'CLIENTE',
  telefono: '',
  clinicaId: null,
  clinicaNombre: null,
);

final _existente = Resena(
  id: 'r1',
  autor: 'María G.',
  estrellas: 3,
  comentario: 'Bien',
  creadaEn: DateTime.utc(2026, 11, 1),
  actualizadaEn: DateTime.utc(2026, 11, 1),
  esMia: true,
);

Widget _host(
  FakeDirectorioRepository repo, {
  Resena? existente,
  ThemeData? theme,
}) => ProviderScope(
  retry: (retryCount, error) => null,
  overrides: [
    ...directorioOverrides(repo: repo),
    authProfileProvider.overrideWith(
      () => FakeAuthProfileNotifier(profile: _maria),
    ),
  ],
  child: MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: AppButton(
            label: 'Abrir',
            expand: false,
            onPressed: () => showResenaSheet(
              context,
              clinicaId: 'c',
              clinicaNombre: 'Clínica Sol',
              existente: existente,
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _abrir(
  WidgetTester tester,
  FakeDirectorioRepository repo, {
  Resena? existente,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(_host(repo, existente: existente, theme: theme));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

/// Por `label` (no por texto): con `isLoading` el botón muestra un spinner.
AppButton _boton(WidgetTester tester, String label) => tester.widget<AppButton>(
  find.byWidgetPredicate((w) => w is AppButton && w.label == label),
);

Finder _estrella(int i) => find.byKey(ValueKey('estrella-$i'));

void main() {
  testWidgets('modo crear: título, leyenda, botón deshabilitado y vista '
      'previa del autor', (tester) async {
    await _abrir(tester, FakeDirectorioRepository());
    expect(find.text('Calificar Clínica Sol'), findsOneWidget);
    expect(find.text('Toca una estrella para calificar'), findsOneWidget);
    expect(find.text('Comentario (opcional)'), findsOneWidget);
    expect(
      find.text('Cuéntales a otros dueños cómo te atendieron'),
      findsOneWidget,
    );
    expect(find.text('Se publicará como María G.'), findsOneWidget);
    expect(_boton(tester, 'Publicar reseña').onPressed, isNull);
    expect(find.text('Eliminar reseña'), findsNothing);
  });

  testWidgets('4 estrellas + comentario en blanco publica con null y cierra', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository();
    await _abrir(tester, repo);
    await tester.tap(_estrella(4));
    await tester.pump();
    expect(find.text('4 de 5 · Buena'), findsOneWidget);
    expect(_boton(tester, 'Publicar reseña').onPressed, isNotNull);
    await tester.enterText(find.byType(TextFormField), '  ');
    await tester.tap(find.text('Publicar reseña'));
    await tester.pumpAndSettle();
    expect(repo.guardadas, hasLength(1));
    expect(repo.guardadas.single.clinicaId, 'c');
    expect(repo.guardadas.single.estrellas, 4);
    expect(repo.guardadas.single.comentario, isNull);
    expect(find.text('Calificar Clínica Sol'), findsNothing);
    expect(find.text('Reseña publicada'), findsOneWidget);
  });

  for (final mensaje in [kFaltaPrimeraVisita, kResenaModerada]) {
    testWidgets('carrera: "$mensaje" se muestra y la hoja sigue abierta', (
      tester,
    ) async {
      final repo = FakeDirectorioRepository()
        ..errorEscritura = DirectorioFailure(mensaje);
      await _abrir(tester, repo);
      await tester.tap(_estrella(4));
      await tester.pump();
      await tester.tap(find.text('Publicar reseña'));
      await tester.pumpAndSettle();
      expect(find.text(mensaje), findsOneWidget);
      expect(find.text('Calificar Clínica Sol'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('el comentario se recorta a 500 y muestra 500/500', (
    tester,
  ) async {
    await _abrir(tester, FakeDirectorioRepository());
    await tester.enterText(find.byType(TextFormField), 'a' * 600);
    await tester.pump();
    final campo = tester.widget<EditableText>(find.byType(EditableText));
    expect(campo.controller.text.length, 500);
    expect(find.text('500/500'), findsOneWidget);
    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.minLines, 3);
    expect(tf.maxLines, 5);
  });

  testWidgets('un comentario de más de 500 runes se detiene en la hoja '
      '(IN-02)', (tester) async {
    final repo = FakeDirectorioRepository();
    await _abrir(tester, repo);
    await tester.tap(_estrella(5));
    await tester.pump();
    // 499 'a' + bandera de Colombia: 500 grafemas (el contador lo acepta)
    // pero 501 runes, la unidad de char_length en el servidor.
    final texto = '${'a' * 499}\u{1F1E8}\u{1F1F4}';
    await tester.enterText(find.byType(TextFormField), texto);
    await tester.pump();
    final campo = tester.widget<EditableText>(find.byType(EditableText));
    expect(campo.controller.text, texto);
    expect(campo.controller.text.runes.length, 501);
    await tester.tap(find.text('Publicar reseña'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tu comentario es muy largo. Acórtalo un poco.'),
      findsOneWidget,
    );
    expect(repo.guardadas, isEmpty);
    expect(repo.llamadas.where((l) => l.startsWith('guardar')), isEmpty);
    expect(find.text('Calificar Clínica Sol'), findsOneWidget);
  });

  testWidgets('un comentario de 500 runes exactos se guarda', (tester) async {
    final repo = FakeDirectorioRepository();
    await _abrir(tester, repo);
    await tester.tap(_estrella(5));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'a' * 500);
    await tester.tap(find.text('Publicar reseña'));
    await tester.pumpAndSettle();
    expect(repo.guardadas.single.comentario, 'a' * 500);
    expect(
      find.text('Tu comentario es muy largo. Acórtalo un poco.'),
      findsNothing,
    );
    expect(find.text('Reseña publicada'), findsOneWidget);
  });

  testWidgets('modo editar precarga y guarda con "Reseña actualizada"', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository();
    await _abrir(tester, repo, existente: _existente);
    expect(find.text('Editar tu reseña'), findsOneWidget);
    expect(find.text('3 de 5 · Regular'), findsOneWidget);
    expect(find.text('Bien'), findsOneWidget);
    expect(find.text('Se publicará como María G.'), findsOneWidget);
    expect(find.text('Eliminar reseña'), findsOneWidget);
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    expect(repo.guardadas.single.estrellas, 3);
    expect(repo.guardadas.single.comentario, 'Bien');
    expect(find.text('Editar tu reseña'), findsNothing);
    expect(find.text('Reseña actualizada'), findsOneWidget);
  });

  testWidgets('error del servidor: queda abierta con error en línea y '
      'conserva el texto', (tester) async {
    final repo = FakeDirectorioRepository(
      error: const DirectorioFailure(kClinicaFueraDelDirectorio),
    );
    final handle = tester.ensureSemantics();
    await _abrir(tester, repo);
    await tester.tap(_estrella(5));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'Muy amables');
    await tester.tap(find.text('Publicar reseña'));
    await tester.pumpAndSettle();
    expect(find.text('Calificar Clínica Sol'), findsOneWidget);
    expect(find.text(kClinicaFueraDelDirectorio), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(
      tester.getSemantics(find.text(kClinicaFueraDelDirectorio)),
      isSemantics(isLiveRegion: true),
    );
    expect(find.text('Muy amables'), findsOneWidget);
    expect(find.text('5 de 5 · Excelente'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('sin conexión muestra el texto offline', (tester) async {
    final repo = FakeDirectorioRepository(
      error: const DirectorioFailure(
        kMensajeSinConexionLectura,
        sinConexion: true,
      ),
    );
    await _abrir(tester, repo);
    await tester.tap(_estrella(2));
    await tester.pump();
    await tester.tap(find.text('Publicar reseña'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sin conexión. Inténtalo de nuevo cuando tengas señal.'),
      findsOneWidget,
    );
  });

  testWidgets('mientras guarda no se cierra con la barrera y muestra carga', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository(bloqueo: Completer<void>());
    await _abrir(tester, repo);
    await tester.tap(_estrella(4));
    await tester.pump();
    await tester.tap(find.text('Publicar reseña'));
    await tester.pump();
    expect(_boton(tester, 'Publicar reseña').isLoading, isTrue);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Calificar Clínica Sol'), findsOneWidget);
    repo.bloqueo!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Calificar Clínica Sol'), findsNothing);
    expect(find.text('Reseña publicada'), findsOneWidget);
  });

  testWidgets('eliminar: diálogo exacto, Cancelar solo cierra el diálogo', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository();
    await _abrir(tester, repo, existente: _existente);
    await tester.tap(find.text('Eliminar reseña'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar tu reseña?'), findsOneWidget);
    expect(
      find.text(
        'Se quitará del directorio y dejará de contar en la calificación '
        'de Clínica Sol.',
      ),
      findsOneWidget,
    );
    expect(_boton(tester, 'Eliminar').variant, AppButtonVariant.destructive);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar tu reseña?'), findsNothing);
    expect(find.text('Editar tu reseña'), findsOneWidget);
    expect(repo.borradas, isEmpty);
  });

  testWidgets('eliminar: confirma, borra y cierra todo con "Reseña '
      'eliminada"', (tester) async {
    final repo = FakeDirectorioRepository();
    await _abrir(tester, repo, existente: _existente);
    await tester.tap(find.text('Eliminar reseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(repo.borradas, ['c']);
    expect(find.text('¿Eliminar tu reseña?'), findsNothing);
    expect(find.text('Editar tu reseña'), findsNothing);
    expect(find.text('Reseña eliminada'), findsOneWidget);
  });

  testWidgets('eliminar con fallo muestra el snackbar de error', (
    tester,
  ) async {
    final repo = FakeDirectorioRepository(
      error: const DirectorioFailure(kErrorBorrarResena),
    );
    await _abrir(tester, repo, existente: _existente);
    await tester.tap(find.text('Eliminar reseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(
      find.text('No pudimos eliminar tu reseña. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(find.text('¿Eliminar tu reseña?'), findsNothing);
  });

  testWidgets('se dibuja en AppTheme.dark sin errores', (tester) async {
    await _abrir(
      tester,
      FakeDirectorioRepository(),
      existente: _existente,
      theme: AppTheme.dark,
    );
    expect(find.text('Editar tu reseña'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
