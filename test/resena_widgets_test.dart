import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_colors.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/formato_hora.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/core/widgets/cards/app_card.dart';
import 'package:vetapp/core/widgets/status/app_inicial.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/widgets/contacto_fila.dart';
import 'package:vetapp/features/directory/presentation/widgets/estrellas_calificacion.dart';
import 'package:vetapp/features/directory/presentation/widgets/resena_fila.dart';
import 'package:vetapp/features/directory/presentation/widgets/resumen_calificacion.dart';

import 'helpers/contraste.dart';
import 'helpers/fake_directorio.dart';

const _comentarioLargo =
    'Muy buena atención, el doctor fue muy paciente con mi perro y nos '
    'explicó todo el tratamiento con calma. Volveremos sin duda alguna, '
    'recomendada para quienes buscan trato cercano y precios justos en la '
    'ciudad. Además el lugar es limpio y tranquilo para las mascotas.';

final _creada = DateTime.utc(2026, 11, 1, 15);
final _editadaEn = DateTime.utc(2026, 11, 2, 15);

Resena _resena({
  String autor = 'María G.',
  int estrellas = 4,
  String? comentario = 'Muy buena atención',
  bool editada = false,
}) => Resena(
  id: 'r1',
  autor: autor,
  estrellas: estrellas,
  comentario: comentario,
  creadaEn: _creada,
  actualizadaEn: editada ? _editadaEn : _creada,
);

Widget _app(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  group('EstrellasCalificacion', () {
    testWidgets('4,6: cuatro llenas y una media en acentoFuerte', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const EstrellasCalificacion(valor: 4.6)));
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
      expect(find.byIcon(Icons.star_half_rounded), findsOneWidget);
      expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
      final llena = tester.widget<Icon>(find.byIcon(Icons.star_rounded).first);
      final media = tester.widget<Icon>(find.byIcon(Icons.star_half_rounded));
      expect(llena.color, AppColors.primaryStrong);
      expect(media.color, AppColors.primaryStrong);
      expect(llena.size, 16);
    });

    testWidgets('4,4: cuatro llenas y una vacía en textoTenue', (tester) async {
      await tester.pumpWidget(_app(const EstrellasCalificacion(valor: 4.4)));
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
      expect(find.byIcon(Icons.star_half_rounded), findsNothing);
      final vacia = tester.widget<Icon>(
        find.byIcon(Icons.star_outline_rounded),
      );
      expect(vacia.color, AppColors.textMuted);
    });

    testWidgets('5,0: cinco llenas; en oscuro usa primaryHover', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const EstrellasCalificacion(valor: 5, size: 20),
          theme: AppTheme.dark,
        ),
      );
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
      final llena = tester.widget<Icon>(find.byIcon(Icons.star_rounded).first);
      expect(llena.color, AppColors.primaryHover);
      expect(llena.size, 20);
    });

    testWidgets('no agrega nodos de semántica', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const EstrellasCalificacion(valor: 3)));
      expect(
        find.ancestor(
          of: find.byIcon(Icons.star_rounded).first,
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      handle.dispose();
    });
  });

  group('ResumenCalificacion', () {
    testWidgets('con reseñas: número, estrellas, conteo y un nodo', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(const ResumenCalificacion(calificacion: 4.6, numResenas: 12)),
      );
      expect(find.text('4,6'), findsOneWidget);
      expect(find.text('12 reseñas'), findsOneWidget);
      expect(find.byType(EstrellasCalificacion), findsOneWidget);
      expect(
        tester
            .widget<EstrellasCalificacion>(find.byType(EstrellasCalificacion))
            .size,
        20,
      );
      expect(
        find.bySemanticsLabel('Calificación 4,6 de 5, 12 reseñas'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('sin reseñas: invita a calificar', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(const ResumenCalificacion(calificacion: null, numResenas: 0)),
      );
      expect(find.text('Sin reseñas todavía'), findsOneWidget);
      expect(
        find.text('Sé el primero en calificar esta veterinaria.'),
        findsOneWidget,
      );
      expect(find.byType(EstrellasCalificacion), findsNothing);
      expect(find.byIcon(Icons.rate_review_outlined), findsOneWidget);
      handle.dispose();
    });
  });

  group('ResenaFila', () {
    final fecha = fechaLarga(aBogota(_editadaEn));
    final fechaCreada = fechaLarga(aBogota(_creada));

    testWidgets('autor, fecha, estrellas, comentario y editada', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(ResenaFila(resena: _resena(editada: true))));
      expect(find.text('María G.'), findsOneWidget);
      expect(find.text(fecha), findsOneWidget);
      expect(find.text('Muy buena atención'), findsOneWidget);
      expect(find.text('editada'), findsOneWidget);
      expect(find.byType(EstrellasCalificacion), findsOneWidget);
      final inicial = tester.widget<AppInicial>(find.byType(AppInicial));
      expect(inicial.size, 40);
      expect(
        find.bySemanticsLabel(
          'María G., 4 de 5 estrellas, $fecha. Muy buena atención, editada',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('sin editar no muestra la marca', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(ResenaFila(resena: _resena())));
      expect(find.text('editada'), findsNothing);
      expect(
        find.bySemanticsLabel(
          'María G., 4 de 5 estrellas, $fechaCreada. Muy buena atención',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('detalle: comentario a 4 líneas; lista: completo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(ResenaFila(resena: _resena(comentario: _comentarioLargo))),
      );
      expect(tester.widget<Text>(find.text(_comentarioLargo)).maxLines, 4);

      await tester.pumpWidget(
        _app(
          ResenaFila(
            resena: _resena(comentario: _comentarioLargo),
            completa: true,
          ),
        ),
      );
      expect(tester.widget<Text>(find.text(_comentarioLargo)).maxLines, isNull);
    });

    testWidgets('oscuro: autor y comentario AA sobre surfaceDark', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          AppCard(child: ResenaFila(resena: _resena(editada: true))),
          theme: AppTheme.dark,
        ),
      );
      expect(tester.takeException(), isNull);
      esperarContrasteAA(
        tester,
        find.text('María G.'),
        base: AppColors.backgroundDark,
      );
      esperarContrasteAA(
        tester,
        find.text('Muy buena atención'),
        base: AppColors.backgroundDark,
      );
      esperarContrasteAA(
        tester,
        find.text(fecha),
        base: AppColors.backgroundDark,
      );
    });
  });

  group('ContactoFila', () {
    testWidgets('tocable: 56 de alto, botón con etiqueta y onTap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var toques = 0;
      await tester.pumpWidget(
        _app(
          ContactoFila(
            icono: Icons.call_outlined,
            texto: '300 123 4567',
            accion: 'Llamar',
            etiqueta: 'Llamar a Clínica Sol, 300 123 4567',
            onTap: () => toques++,
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(ContactoFila)).height,
        greaterThanOrEqualTo(56),
      );
      expect(find.text('Llamar'), findsOneWidget);
      final nodo = find.bySemanticsLabel('Llamar a Clínica Sol, 300 123 4567');
      expect(nodo, findsOneWidget);
      expect(tester.getSemantics(nodo), isSemantics(isButton: true));
      await tester.tap(find.byType(ContactoFila));
      expect(toques, 1);
      handle.dispose();
    });

    testWidgets('no tocable: texto seleccionable', (tester) async {
      await tester.pumpWidget(
        _app(
          const ContactoFila(
            icono: Icons.location_on_outlined,
            texto: 'Calle 1 # 2-3',
          ),
        ),
      );
      expect(find.byType(SelectableText), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
      expect(
        tester.getSize(find.byType(ContactoFila)).height,
        greaterThanOrEqualTo(56),
      );
    });

    testWidgets('no tocable: un texto corto no reserva líneas vacías', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const Center(
            child: ContactoFila(icono: Icons.schedule, texto: 'Lun a vie'),
          ),
        ),
      );
      expect(tester.getSize(find.byType(ContactoFila)).height, 56);
    });
  });

  group('eliminarResenaConConfirmacion', () {
    Widget host(FakeDirectorioRepository repo) => ProviderScope(
      retry: (retryCount, error) => null,
      overrides: directorioOverrides(repo: repo),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => Center(
              child: AppButton(
                label: 'Abrir',
                expand: false,
                onPressed: () => eliminarResenaConConfirmacion(
                  context,
                  ref,
                  clinicaId: 'c1',
                  clinicaNombre: 'Clínica Sol',
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> abrir(WidgetTester tester, FakeDirectorioRepository r) async {
      await tester.pumpWidget(host(r));
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('copia exacta; Cancelar no borra', (tester) async {
      final repo = FakeDirectorioRepository();
      await abrir(tester, repo);
      expect(find.text('¿Eliminar tu reseña?'), findsOneWidget);
      expect(
        find.text(
          'Se quitará del directorio y dejará de contar en la calificación '
          'de Clínica Sol.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cancelar'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar tu reseña?'), findsNothing);
      expect(repo.borradas, isEmpty);
    });

    testWidgets('Eliminar borra y avisa "Reseña eliminada"', (tester) async {
      final repo = FakeDirectorioRepository();
      await abrir(tester, repo);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Eliminar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.borradas, ['c1']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Reseña eliminada'), findsOneWidget);
    });

    testWidgets('si falla, avisa el error de borrado', (tester) async {
      final repo = FakeDirectorioRepository();
      await abrir(tester, repo);
      repo.error = const DirectorioFailure(kErrorBorrarResena);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Eliminar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('No pudimos eliminar tu reseña. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      expect(find.text('Reseña eliminada'), findsNothing);
    });
  });
}
