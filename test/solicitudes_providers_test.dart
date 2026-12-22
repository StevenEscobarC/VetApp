import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/data/inicio_revision.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';
import 'package:vetapp/features/appointments/presentation/providers/citas_providers.dart';

import 'helpers/fake_citas.dart';

final _lunes = DateTime.utc(2026, 11, 30);

SolicitudCita _solicitud(String id) => SolicitudCita(
  id: id,
  fechaPreferida: DateTime.utc(2026, 12, 10, 14),
  franja: FranjaSolicitud.manana,
  motivo: 'Control',
  recibidaEn: DateTime.utc(2026, 12, 1, 15),
  clienteNombre: 'María Pérez',
  veterinarioId: 'vet-1',
);

ProviderContainer _contenedor(FakeCitaRepository fake) {
  final c = ProviderContainer(
    retry: (retryCount, error) => null,
    overrides: [citaRepositoryProvider.overrideWithValue(fake)],
  );
  addTearDown(c.dispose);
  // Mantiene vivos los providers autoDispose para observar el refresco.
  c.listen(solicitudesProvider, (_, _) {});
  c.listen(agendaSemanaProvider(_lunes), (_, _) {});
  return c;
}

Future<void> _aceptar(ProviderContainer c) => c
    .read(citaActionsProvider)
    .aceptarSolicitud(
      id: 's1',
      fechaHoraUtc: DateTime.utc(2026, 12, 10, 15),
      veterinarioId: 'vet-2',
      confirmar: true,
      duracionMin: 30,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('solicitudesProvider', () {
    test('devuelve las solicitudes del repositorio', () async {
      final fake = FakeCitaRepository(
        solicitudesData: [_solicitud('s1'), _solicitud('s2')],
      );
      final c = _contenedor(fake);
      final r = await c.read(solicitudesProvider.future);
      expect(r.map((s) => s.id), ['s1', 's2']);
    });

    test('se vuelve a leer cuando sube citasRevisionProvider', () async {
      final fake = FakeCitaRepository(solicitudesData: [_solicitud('s1')]);
      final c = _contenedor(fake);
      await c.read(solicitudesProvider.future);
      expect(fake.lecturasSolicitudes, 1);
      c.read(citasRevisionProvider.notifier).incrementar();
      await c.read(solicitudesProvider.future);
      expect(fake.lecturasSolicitudes, 2);
    });

    test('se vuelve a leer con los demás bloques de Inicio (I-4)', () async {
      final fake = FakeCitaRepository(solicitudesData: [_solicitud('s1')]);
      final c = _contenedor(fake);
      await c.read(solicitudesProvider.future);
      c.read(inicioRevisionProvider.notifier).incrementar();
      await c.read(solicitudesProvider.future);
      expect(fake.lecturasSolicitudes, 2);
    });
  });

  group('CitaActions.aceptarSolicitud', () {
    test('registra y refresca solicitudes, agenda, citas e Inicio', () async {
      final fake = FakeCitaRepository(solicitudesData: [_solicitud('s1')]);
      final c = _contenedor(fake);
      await c.read(solicitudesProvider.future);
      await c.read(agendaSemanaProvider(_lunes).future);
      final lecturasAgenda = fake.consultasEntre.length;

      await _aceptar(c);

      expect(fake.aceptadas.single, (
        id: 's1',
        fechaHoraUtc: DateTime.utc(2026, 12, 10, 15),
        veterinarioId: 'vet-2',
        confirmar: true,
        duracionMin: 30,
      ));
      expect(await c.read(solicitudesProvider.future), isEmpty);
      await c.read(agendaSemanaProvider(_lunes).future);
      expect(fake.lecturasSolicitudes, 2);
      expect(fake.consultasEntre.length, lecturasAgenda + 1);
      expect(c.read(citasRevisionProvider), 1);
      expect(c.read(inicioRevisionProvider), 1);
    });

    test(
      'ya atendida: relanza, igual refresca la lista e Inicio (finally)',
      () async {
        final fake = FakeCitaRepository(
          solicitudesData: [_solicitud('s1')],
          errorAceptar: const CitaFailure(
            'Esta solicitud ya fue atendida.',
            yaAtendida: true,
          ),
        );
        final c = _contenedor(fake);
        await c.read(solicitudesProvider.future);

        await expectLater(
          _aceptar(c),
          throwsA(
            isA<CitaFailure>().having((f) => f.yaAtendida, 'yaAtendida', true),
          ),
        );

        await c.read(solicitudesProvider.future);
        expect(fake.lecturasSolicitudes, 2);
        expect(c.read(inicioRevisionProvider), 1);
      },
    );
  });

  group('CitaActions.rechazarSolicitud', () {
    test('registra el motivo con las mismas invalidaciones', () async {
      final fake = FakeCitaRepository(solicitudesData: [_solicitud('c1')]);
      final c = _contenedor(fake);
      await c.read(solicitudesProvider.future);
      await c.read(agendaSemanaProvider(_lunes).future);
      final lecturasAgenda = fake.consultasEntre.length;

      await c
          .read(citaActionsProvider)
          .rechazarSolicitud('c1', motivo: 'Sin agenda');

      expect(fake.rechazadas.single, ('c1', 'Sin agenda'));
      expect(await c.read(solicitudesProvider.future), isEmpty);
      await c.read(agendaSemanaProvider(_lunes).future);
      expect(fake.consultasEntre.length, lecturasAgenda + 1);
      expect(c.read(citasRevisionProvider), 1);
      expect(c.read(inicioRevisionProvider), 1);
    });
  });
}
