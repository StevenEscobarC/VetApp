import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/data/vinculacion_revision.dart';
import 'package:vetapp/features/client_portal/data/repositories/supabase_portal_cliente_repository.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/domain/portal_failure.dart';
import 'package:vetapp/features/client_portal/domain/resultado_vinculacion.dart';
import 'package:vetapp/features/client_portal/domain/vinculacion_failure.dart';
import 'package:vetapp/features/client_portal/presentation/providers/portal_cliente_providers.dart';

import 'helpers/fake_portal_cliente.dart';

GrupoMisMascotas _grupo(String id, String nombre) => GrupoMisMascotas(
  clinica: ClinicaVinculada(
    id: id,
    nombre: nombre,
    ciudad: 'Medellín',
    telefono: 'tel-$id',
    enDirectorio: true,
  ),
  mascotas: [MascotaCliente(id: 'm-$id', nombre: 'Luna', especie: 'perro')],
  citas: const [],
);

ProviderContainer _contenedor(FakePortalClienteRepository repo) {
  final c = ProviderContainer(
    retry: (retryCount, error) => null,
    overrides: portalOverrides(repo: repo),
  );
  addTearDown(c.dispose);
  c.listen(misMascotasProvider, (_, _) {});
  c.listen(clinicasVinculadasProvider, (_, _) {});
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('misMascotasProvider', () {
    test('devuelve los grupos del repositorio', () async {
      final repo = FakePortalClienteRepository(grupos: [_grupo('k1', 'Sol')]);
      final c = _contenedor(repo);
      final g = await c.read(misMascotasProvider.future);
      expect(g.single.clinica.id, 'k1');
      expect(repo.llamadas, ['misMascotas']);
    });

    test('se relee cuando vinculacionRevisionProvider sube', () async {
      final repo = FakePortalClienteRepository(grupos: [_grupo('k1', 'Sol')]);
      final c = _contenedor(repo);
      await c.read(misMascotasProvider.future);
      c.read(vinculacionRevisionProvider.notifier).incrementar();
      await c.read(misMascotasProvider.future);
      expect(repo.llamadas, ['misMascotas', 'misMascotas']);
    });
  });

  group('clinicasVinculadasProvider', () {
    test('ordena A-Z ignorando tildes', () async {
      final repo = FakePortalClienteRepository(
        grupos: [
          _grupo('b', 'Bosque'),
          _grupo('z', 'zoo'),
          _grupo('a', 'Árbol'),
        ],
      );
      final c = _contenedor(repo);
      await c.read(misMascotasProvider.future);
      final v = c.read(clinicasVinculadasProvider);
      expect(v.value!.map((k) => k.nombre), ['Árbol', 'Bosque', 'zoo']);
    });

    test('carga y error se propagan como AsyncValue', () async {
      final repo = FakePortalClienteRepository(
        error: const PortalFailure(kErrorMisMascotas),
      );
      final c = _contenedor(repo);
      expect(c.read(clinicasVinculadasProvider).isLoading, isTrue);
      await expectLater(
        c.read(misMascotasProvider.future),
        throwsA(isA<PortalFailure>()),
      );
      final v = c.read(clinicasVinculadasProvider);
      expect(v.hasError, isTrue);
      expect(v.error, isA<PortalFailure>());
    });
  });

  group('PortalActions', () {
    test('vincular devuelve el resultado e incrementa la revisión', () async {
      final repo = FakePortalClienteRepository(
        resultadoVinculacion: const ResultadoVinculacion(
          clinicaId: 'k9',
          clinicaNombre: 'Clínica Nueve',
          mascotas: 3,
        ),
      );
      final c = _contenedor(repo);
      final r = await c.read(portalActionsProvider).vincular('123456');
      expect(r.clinicaId, 'k9');
      expect(repo.codigos, ['123456']);
      expect(c.read(vinculacionRevisionProvider), 1);
    });

    test('vincular con fallo igual incrementa y relanza', () async {
      final repo = FakePortalClienteRepository(
        errorVincular: const VinculacionFailure(
          kCodigoInvalido,
          tipo: TipoVinculacion.invalido,
        ),
      );
      final c = _contenedor(repo);
      await expectLater(
        c.read(portalActionsProvider).vincular('000000'),
        throwsA(isA<VinculacionFailure>()),
      );
      expect(c.read(vinculacionRevisionProvider), 1);
    });

    test('solicitar registra e invalida misMascotasProvider', () async {
      final repo = FakePortalClienteRepository(grupos: [_grupo('k1', 'Sol')]);
      final c = _contenedor(repo);
      await c.read(misMascotasProvider.future);
      await c
          .read(portalActionsProvider)
          .solicitar(
            mascotaId: 'm-k1',
            fecha: DateTime.utc(2026, 12, 10),
            franja: 'manana',
            motivo: 'Vacuna',
          );
      await c.read(misMascotasProvider.future);
      expect(repo.solicitudes.single.mascotaId, 'm-k1');
      expect(repo.llamadas, ['misMascotas', 'solicitarCita', 'misMascotas']);
    });

    test('solicitar con fallo igual invalida y relanza', () async {
      final repo = FakePortalClienteRepository(
        grupos: [_grupo('k1', 'Sol')],
        errorSolicitar: const PortalFailure(kTopeSolicitudes),
      );
      final c = _contenedor(repo);
      await c.read(misMascotasProvider.future);
      await expectLater(
        c
            .read(portalActionsProvider)
            .solicitar(
              mascotaId: 'm-k1',
              fecha: DateTime.utc(2026, 12, 10),
              franja: 'tarde',
            ),
        throwsA(
          isA<PortalFailure>().having(
            (f) => f.message,
            'message',
            kTopeSolicitudes,
          ),
        ),
      );
      await c.read(misMascotasProvider.future);
      expect(repo.llamadas, ['misMascotas', 'solicitarCita', 'misMascotas']);
    });
  });

  test('portalOverrides reemplaza el repositorio', () {
    final repo = FakePortalClienteRepository();
    final c = ProviderContainer(overrides: portalOverrides(repo: repo));
    addTearDown(c.dispose);
    expect(c.read(portalClienteRepositoryProvider), same(repo));
  });
}
