import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/clinical_history/data/services/formula_pdf_service.dart';
import 'package:vetapp/features/clinical_history/domain/entities/consulta.dart';
import 'package:vetapp/features/clinical_history/presentation/providers/historia_clinica_pdf_providers.dart';
import 'package:vetapp/features/clinical_history/presentation/widgets/formula_boton.dart';
import 'package:vetapp/features/patients/presentation/providers/mascotas_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_clinica.dart';
import 'helpers/fake_mascotas.dart';
import 'helpers/fake_pdf.dart';
import 'helpers/router_harness.dart';

Consulta _consulta({
  String vet = 'vet-1',
  String tratamiento = 'Amoxicilina 250 mg\nCada 12 horas, 7 días',
}) => Consulta(
  id: 'c1',
  mascotaId: 'm-1',
  veterinarioId: vet,
  fecha: DateTime(2026, 5, 1),
  diagnostico: 'Diagnóstico reservado',
  tratamiento: tratamiento,
  examenFisico: const ExamenFisico(pesoKg: 12.5),
);

void main() {
  final servicio = FormulaPdfService(cargarFuentes: fuentesDePrueba);

  test('lleva paciente, indicaciones y firma, nunca el diagnóstico', () {
    final t = FormulaPdfService.textos(
      mascota: mascotaRocky,
      consulta: _consulta(),
      clinica: clinicaDePrueba,
      veterinario: 'Ana Ramírez',
      matricula: '12345',
    );
    expect(t.clinica.first, 'Veterinaria El Roble');
    expect(t.paciente, [
      'Fecha: 01/05/2026',
      'Paciente: Rocky',
      'Perro · Labrador · 12,5 kg',
      'Dueño: Rita Gómez',
    ]);
    expect(t.firma, ['Dr(a). Ana Ramírez', 'Matrícula profesional: 12345']);
    expect('$t', isNot(contains('reservado')));
  });

  test('sin matrícula deja la línea para escribirla', () {
    final t = FormulaPdfService.textos(
      mascota: mascotaRocky,
      consulta: _consulta(),
      clinica: null,
      veterinario: 'Ana',
    );
    expect(t.clinica, isEmpty);
    expect(t.firma.last, contains('____'));
  });

  test('un tratamiento muy largo no rompe el PDF', () async {
    final bytes = await servicio.generar(
      mascota: mascotaRocky,
      consulta: _consulta(tratamiento: 'dosis larga ' * 700),
      clinica: clinicaDePrueba,
      veterinario: 'Ana',
    );
    expect(bytes, isNotEmpty);
    final salida = Platform.environment['FORMULA_PDF'];
    if (salida != null) {
      File(salida).writeAsBytesSync(
        await servicio.generar(
          mascota: mascotaRocky,
          consulta: _consulta(),
          clinica: clinicaDePrueba,
          veterinario: 'Ana Ramírez',
        ),
      );
    }
  });

  group('botón', () {
    Future<CompartirPdfFalso> abrir(WidgetTester tester, String vet) async {
      final compartir = CompartirPdfFalso();
      await tester.pumpWidget(
        routerHarness(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => Scaffold(
                body: FormulaBoton(consulta: _consulta(vet: vet)),
              ),
            ),
          ],
          overrides: [
            authProfileProvider.overrideWith(
              () => FakeAuthProfileNotifier(profile: vetProfile),
            ),
            mascotaRepositoryProvider.overrideWithValue(
              FakeMascotaRepository(mascotas: [mascotaRocky]),
            ),
            clinicaRepositoryProvider.overrideWithValue(
              FakeClinicaRepository(),
            ),
            formulaPdfServiceProvider.overrideWithValue(servicio),
            compartirPdfProvider.overrideWithValue(compartir.call),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return compartir;
    }

    testWidgets('quien atendió comparte la hoja', (tester) async {
      final compartir = await abrir(tester, 'vet-1');
      await tester.tap(find.text('Compartir fórmula'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(compartir.llamadas.single.filename, 'formula_Rocky.pdf');
    });

    testWidgets('un colega no la firma: no hay botón', (tester) async {
      await abrir(tester, 'vet-2');
      expect(find.text('Compartir fórmula'), findsNothing);
    });
  });
}
