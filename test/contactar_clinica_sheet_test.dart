import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/core/utils/lanzador_externo.dart';
import 'package:vetapp/core/utils/telefono_co.dart';
import 'package:vetapp/core/utils/whatsapp_uri.dart';
import 'package:vetapp/core/widgets/buttons/app_button.dart';
import 'package:vetapp/features/directory/presentation/widgets/contactar_clinica_sheet.dart';

import 'helpers/fake_url_launcher.dart';
import 'helpers/router_harness.dart';

// Fixtures de test/telefono_co_test.dart.
const _celular = '300 123 4567';
const _fijo = '6012345678';

const _mensaje =
    'Hola, Clínica Sol. Quisiera agendar una cita para mi mascota. '
    'Encontré su veterinaria en VetApp.';

Future<FakeLanzadorExterno> _abrir(WidgetTester tester, String telefono) async {
  final lanzador = FakeLanzadorExterno();
  await tester.pumpWidget(
    routerHarness(
      initialLocation: '/',
      overrides: [lanzadorExternoProvider.overrideWithValue(lanzador)],
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(
              child: AppButton(
                label: 'Abrir',
                expand: false,
                onPressed: () => showContactarClinicaSheet(
                  context,
                  clinicaNombre: 'Clínica Sol',
                  telefono: telefono,
                ),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/cliente/vincular',
          builder: (_, _) => const Scaffold(body: Text('Pantalla vincular')),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return lanzador;
}

AppButton _boton(WidgetTester tester, String label) => tester.widget<AppButton>(
  find.byWidgetPredicate((w) => w is AppButton && w.label == label),
);

void main() {
  test('mensajeContactoClinica usa la plantilla fija', () {
    expect(mensajeContactoClinica('Clínica Sol'), _mensaje);
  });

  testWidgets('celular: título, cuerpo y los tres botones', (tester) async {
    await _abrir(tester, _celular);
    expect(find.text('Agendar cita en Clínica Sol'), findsOneWidget);
    expect(
      find.text(
        'Esta veterinaria aún no tiene tu cuenta vinculada. Escríbeles o '
        'llámalos para pedir tu cita.',
      ),
      findsOneWidget,
    );
    expect(
      _boton(tester, 'Contactar por WhatsApp').variant,
      AppButtonVariant.primary,
    );
    expect(_boton(tester, 'Llamar').variant, AppButtonVariant.outline);
    expect(
      _boton(tester, 'Ya tengo un código de mi veterinario').variant,
      AppButtonVariant.text,
    );
    expect(
      find.text('Esta veterinaria no tiene teléfono registrado.'),
      findsNothing,
    );
  });

  testWidgets('WhatsApp abre wa.me con el mensaje por abrir y cierra', (
    tester,
  ) async {
    final lanzador = await _abrir(tester, _celular);
    await tester.tap(find.text('Contactar por WhatsApp'));
    await tester.pumpAndSettle();
    expect(lanzador.abiertos, [
      uriWhatsApp(numeroWhatsApp(_celular)!, _mensaje),
    ]);
    expect(lanzador.metodos, ['abrir']);
    expect(find.text('Agendar cita en Clínica Sol'), findsNothing);
    expect(
      find.text('No pudimos abrir WhatsApp. Inténtalo de nuevo.'),
      findsNothing,
    );
  });

  testWidgets('fijo: sin WhatsApp; Llamar es primario y abre tel:', (
    tester,
  ) async {
    final lanzador = await _abrir(tester, _fijo);
    expect(find.text('Contactar por WhatsApp'), findsNothing);
    expect(_boton(tester, 'Llamar').variant, AppButtonVariant.primary);
    await tester.tap(find.text('Llamar'));
    await tester.pumpAndSettle();
    expect(lanzador.abiertos, [enlaceLlamada(_fijo)!]);
    expect(lanzador.metodos, ['abrir']);
  });

  testWidgets('sin teléfono: aviso y el enlace a vincular sigue', (
    tester,
  ) async {
    await _abrir(tester, '');
    expect(find.text('Contactar por WhatsApp'), findsNothing);
    expect(find.text('Llamar'), findsNothing);
    expect(
      find.text('Esta veterinaria no tiene teléfono registrado.'),
      findsOneWidget,
    );
    expect(find.text('Ya tengo un código de mi veterinario'), findsOneWidget);
  });

  testWidgets('el lanzador falla: snackbar de WhatsApp', (tester) async {
    final lanzador = await _abrir(tester, _celular);
    lanzador.resultado = false;
    await tester.tap(find.text('Contactar por WhatsApp'));
    await tester.pumpAndSettle();
    expect(
      find.text('No pudimos abrir WhatsApp. Inténtalo de nuevo.'),
      findsOneWidget,
    );
  });

  testWidgets('el lanzador falla: snackbar del teléfono', (tester) async {
    final lanzador = await _abrir(tester, _celular);
    lanzador.resultado = false;
    await tester.tap(find.text('Llamar'));
    await tester.pumpAndSettle();
    expect(
      find.text('No pudimos abrir el teléfono. Inténtalo de nuevo.'),
      findsOneWidget,
    );
  });

  testWidgets('"Ya tengo un código" cierra y abre /cliente/vincular', (
    tester,
  ) async {
    await _abrir(tester, _celular);
    await tester.tap(find.text('Ya tengo un código de mi veterinario'));
    await tester.pumpAndSettle();
    expect(find.text('Agendar cita en Clínica Sol'), findsNothing);
    expect(find.text('Pantalla vincular'), findsOneWidget);
  });
}
