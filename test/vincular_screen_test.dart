import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart';
import 'package:vetapp/features/client_portal/domain/vinculacion_failure.dart';
import 'package:vetapp/features/client_portal/presentation/screens/vincular_screen.dart';

import 'helpers/fake_portal_cliente.dart';

Widget _app(FakePortalClienteRepository repo, {ThemeData? tema}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: portalOverrides(repo: repo),
    child: MaterialApp.router(
      theme: tema ?? AppTheme.light,
      routerConfig: GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: Center(
                child: AppButton(
                  label: 'Ir',
                  expand: false,
                  onPressed: () => context.push('/cliente/vincular'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/cliente/vincular',
            builder: (_, _) => const VincularScreen(),
          ),
          GoRoute(
            path: '/cliente/mascotas',
            builder: (_, _) =>
                const Scaffold(body: Text('Pantalla mis mascotas')),
          ),
        ],
      ),
    ),
  );
}

Future<void> _abrir(
  WidgetTester tester,
  FakePortalClienteRepository repo, {
  ThemeData? tema,
}) async {
  await tester.pumpWidget(_app(repo, tema: tema));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ir'));
  await tester.pumpAndSettle();
}

AppButton _vincular(WidgetTester tester) => tester.widget<AppButton>(
  find.byWidgetPredicate((w) => w is AppButton && w.label == 'Vincular'),
);

Finder get _campo => find.byType(TextField);

String _texto(WidgetTester tester) =>
    tester.widget<TextField>(_campo).controller!.text;

void main() {
  testWidgets('anatomía: título, intro y campo de código', (tester) async {
    await _abrir(tester, FakePortalClienteRepository());

    expect(find.text('Vincular con mi veterinario'), findsOneWidget);
    expect(
      find.text(
        'Pídele a tu veterinario el código de 6 dígitos que aparece en tu '
        'ficha de cliente. Vence en 24 horas.',
      ),
      findsOneWidget,
    );
    expect(find.text('Código de 6 dígitos'), findsOneWidget);

    final campo = tester.widget<TextField>(_campo);
    expect(campo.autofillHints, contains(AutofillHints.oneTimeCode));
    expect(campo.keyboardType, TextInputType.number);
    expect(campo.textAlign, TextAlign.center);
    expect(campo.autofocus, isTrue);
    expect(_vincular(tester).icon, Icons.link);
  });

  testWidgets('Vincular solo se habilita con 6 dígitos; normaliza lo pegado', (
    tester,
  ) async {
    await _abrir(tester, FakePortalClienteRepository());

    expect(_vincular(tester).onPressed, isNull);
    await tester.enterText(_campo, '12345');
    await tester.pump();
    expect(_vincular(tester).onPressed, isNull);

    await tester.enterText(_campo, 'ab12c');
    await tester.pump();
    expect(_texto(tester), '12');

    await tester.enterText(_campo, '123 456');
    await tester.pump();
    expect(_texto(tester), '123456');
    expect(_vincular(tester).onPressed, isNotNull);

    await tester.enterText(_campo, '123-456');
    await tester.pump();
    expect(_texto(tester), '123456');

    await tester.enterText(_campo, '1234567');
    await tester.pump();
    expect(_texto(tester), '123456');
  });

  testWidgets('el 6.º dígito no envía solo', (tester) async {
    final repo = FakePortalClienteRepository();
    await _abrir(tester, repo);

    await tester.enterText(_campo, '123456');
    await tester.pumpAndSettle();
    expect(repo.codigos, isEmpty);
  });

  testWidgets('éxito: vuelve, va a Mis mascotas y avisa', (tester) async {
    final repo = FakePortalClienteRepository();
    await _abrir(tester, repo);

    await tester.enterText(_campo, '123456');
    await tester.pump();
    await tester.tap(find.text('Vincular'));
    await tester.pumpAndSettle();

    expect(repo.codigos, ['123456']);
    expect(find.byType(VincularScreen), findsNothing);
    expect(find.text('Pantalla mis mascotas'), findsOneWidget);
    expect(
      find.text('Listo. Ya puedes ver tus mascotas de Clínica Sol.'),
      findsOneWidget,
    );
  });

  testWidgets('la acción "listo" del teclado envía con 6 dígitos', (
    tester,
  ) async {
    final repo = FakePortalClienteRepository();
    await _abrir(tester, repo);

    await tester.enterText(_campo, '12345');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repo.codigos, isEmpty);

    await tester.showKeyboard(_campo);
    await tester.enterText(_campo, '123456');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repo.codigos, ['123456']);
  });

  for (final (tipo, texto) in [
    (TipoVinculacion.invalido, kCodigoInvalido),
    (TipoVinculacion.limite, kLimiteIntentos),
    (TipoVinculacion.sinConexion, kMensajeSinConexionLectura),
    (TipoVinculacion.otro, kErrorVincular),
  ]) {
    testWidgets('error ${tipo.name}: texto exacto bajo el campo', (
      tester,
    ) async {
      final repo = FakePortalClienteRepository(
        errorVincular: VinculacionFailure(texto, tipo: tipo),
      );
      await _abrir(tester, repo);

      await tester.enterText(_campo, '123456');
      await tester.pump();
      await tester.tap(find.text('Vincular'));
      await tester.pumpAndSettle();

      expect(find.text(texto), findsOneWidget);
      expect(find.byType(VincularScreen), findsOneWidget);
      // El botón sigue habilitado (también tras el límite).
      expect(_vincular(tester).onPressed, isNotNull);
      // El foco vuelve al campo.
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue);

      // Editar el código borra el error.
      await tester.enterText(_campo, '12345');
      await tester.pump();
      expect(find.text(texto), findsNothing);
    });
  }

  for (final texto in [
    kCodigoInvalido,
    kLimiteIntentos,
    kVinculacionSaturada,
  ]) {
    testWidgets('en 360 dp el error se lee completo: "$texto"', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _abrir(
        tester,
        FakePortalClienteRepository(
          errorVincular: VinculacionFailure(texto, tipo: TipoVinculacion.otro),
        ),
      );
      await tester.enterText(_campo, '123456');
      await tester.pump();
      await tester.tap(find.text('Vincular'));
      await tester.pumpAndSettle();

      final parrafo = tester.renderObject<RenderParagraph>(find.text(texto));
      expect(parrafo.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('mientras envía: carga y un segundo toque no hace nada', (
    tester,
  ) async {
    final bloqueo = Completer<void>();
    final repo = FakePortalClienteRepository(bloqueo: bloqueo);
    await _abrir(tester, repo);

    await tester.enterText(_campo, '123456');
    await tester.pump();
    await tester.tap(find.text('Vincular'));
    await tester.pump();
    expect(_vincular(tester).isLoading, isTrue);

    await tester.tap(
      find.byWidgetPredicate((w) => w is AppButton && w.label == 'Vincular'),
      warnIfMissed: false,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(repo.codigos, hasLength(1));

    bloqueo.complete();
    await tester.pumpAndSettle();
    expect(find.text('Pantalla mis mascotas'), findsOneWidget);
  });

  testWidgets('tema oscuro sin excepciones', (tester) async {
    await _abrir(tester, FakePortalClienteRepository(), tema: AppTheme.dark);
    expect(find.text('Vincular con mi veterinario'), findsOneWidget);
    await tester.enterText(_campo, '123456');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
