import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/errors/limite_plan.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';
import 'package:vetapp/features/clinic/domain/clinica.dart';
import 'package:vetapp/features/plan/domain/mi_plan.dart';
import 'package:vetapp/features/clinic/domain/clinica_failure.dart';
import 'package:vetapp/features/clinic/presentation/providers/clinica_providers.dart';
import 'package:vetapp/features/clinic/presentation/providers/datos_clinica_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_clinica.dart';
import 'helpers/fake_plan.dart';

const _conLogo = Clinica(
  id: 'cli-1',
  nombre: 'Veterinaria El Roble',
  ciudad: 'Medellín',
  direccion: 'Cra 70 # 45-12',
  telefono: '3001234567',
  logoPath: 'cli-1/logo-1.jpg',
);

({
  ProviderContainer c,
  FakeClinicaRepository repo,
  FakeClinicaLogoDatasource logos,
})
_armar(
  Clinica clinica, {
  ClinicaFailure? error,
  Object? errorPlan,
  MiPlan? planActual,
}) {
  final repo = FakeClinicaRepository(clinica: clinica, error: error);
  final logos = FakeClinicaLogoDatasource();
  final c = ProviderContainer(
    overrides: [
      clinicaRepositoryProvider.overrideWithValue(repo),
      clinicaLogoDatasourceProvider.overrideWithValue(logos),
      authProfileProvider.overrideWith(
        () => FakeAuthProfileNotifier(profile: vetProfile),
      ),
      ...planOverrides(plan: planActual, error: errorPlan),
    ],
  );
  addTearDown(c.dispose);
  return (c: c, repo: repo, logos: logos);
}

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  test('logo nuevo: sube, actualiza con la ruta y borra el anterior', () async {
    final t = _armar(_conLogo);
    final r = await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: '  Nueva  ',
          ciudad: 'Bogotá ',
          direccion: ' Calle 1',
          telefono: '300 ',
          nuevoLogo: bytes,
        );
    expect(t.logos.subidas, hasLength(1));
    expect(
      t.repo.llamadasActualizar.single['logoPath'],
      t.logos.subidas.single,
    );
    expect(t.repo.llamadasActualizar.single['nombre'], 'Nueva');
    expect(t.repo.llamadasActualizar.single['ciudad'], 'Bogotá');
    expect(t.logos.eliminados, ['cli-1/logo-1.jpg']);
    expect(r.logoPath, t.logos.subidas.single);
  });

  test('quitarLogo: no sube, logoPath null, borra el anterior', () async {
    final t = _armar(_conLogo);
    await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          quitarLogo: true,
        );
    expect(t.logos.subidas, isEmpty);
    expect(t.repo.llamadasActualizar.single['logoPath'], isNull);
    expect(t.logos.eliminados, ['cli-1/logo-1.jpg']);
  });

  test('sin cambios de logo: conserva la ruta y no borra nada', () async {
    final t = _armar(_conLogo);
    await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
        );
    expect(t.logos.subidas, isEmpty);
    expect(t.repo.llamadasActualizar.single['logoPath'], 'cli-1/logo-1.jpg');
    expect(t.logos.eliminados, isEmpty);
  });

  test('si actualizar falla borra el logo subido y no el anterior', () async {
    const falla = ClinicaFailure(
      'Solo los administradores pueden cambiar los datos de la clínica.',
    );
    final t = _armar(_conLogo, error: falla);
    await expectLater(
      t.c
          .read(guardarDatosClinicaProvider)
          .call(
            actual: _conLogo,
            visibleEnDirectorio: true,
            nombre: 'A',
            ciudad: '',
            direccion: '',
            telefono: '',
            nuevoLogo: bytes,
          ),
      throwsA(same(falla)),
    );
    expect(t.logos.eliminados, t.logos.subidas);
    expect(t.logos.eliminados, isNot(contains('cli-1/logo-1.jpg')));
  });

  test('bytes demasiado grandes fallan antes de subir', () async {
    final t = _armar(_conLogo);
    await expectLater(
      t.c
          .read(guardarDatosClinicaProvider)
          .call(
            actual: _conLogo,
            visibleEnDirectorio: true,
            nombre: 'A',
            ciudad: '',
            direccion: '',
            telefono: '',
            nuevoLogo: Uint8List(kMaxBytesLogo + 1),
          ),
      throwsA(
        isA<ClinicaFailure>().having(
          (e) => e.message,
          'message',
          'El logo es muy pesado. Prueba con otra imagen.',
        ),
      ),
    );
    expect(t.logos.subidas, isEmpty);
    expect(t.repo.llamadasActualizar, isEmpty);
  });

  test('falla al borrar el logo anterior se ignora', () async {
    final t = _armar(_conLogo);
    t.logos.errorEliminar = const ClinicaFailure('x');
    final r = await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          quitarLogo: true,
        );
    expect(r.logoPath, isNull);
  });

  test('logo nuevo con plan Gratis falla con LP003 sin subir nada', () async {
    final t = _armar(_conLogo, planActual: planGratis);
    await expectLater(
      t.c
          .read(guardarDatosClinicaProvider)
          .call(
            actual: _conLogo,
            visibleEnDirectorio: true,
            nombre: 'A',
            ciudad: '',
            direccion: '',
            telefono: '',
            nuevoLogo: bytes,
          ),
      throwsA(
        isA<ClinicaFailure>().having(
          (e) => e.limite,
          'limite',
          LimitePlan.funcion,
        ),
      ),
    );
    expect(t.logos.subidas, isEmpty);
    expect(t.repo.llamadasActualizar, isEmpty);
  });

  test('logo nuevo con la lectura del plan fallida sigue como antes', () async {
    final t = _armar(_conLogo, errorPlan: Exception('sin red'));
    await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          nuevoLogo: bytes,
        );
    expect(t.logos.subidas, hasLength(1));
  });

  test('quitar logo en Gratis no consulta el plan ni se bloquea', () async {
    final t = _armar(_conLogo, planActual: planGratis);
    await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          quitarLogo: true,
        );
    expect(t.repo.llamadasActualizar.single['logoPath'], isNull);
  });

  test('nit pasa tal cual al repositorio (D-04)', () async {
    final t = _armar(_conLogo);
    final r = await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          visibleEnDirectorio: true,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          nit: '900123456-7',
        );
    expect(t.repo.llamadasActualizar.single['nit'], '900123456-7');
    expect(r.nit, '900123456-7');
  });

  test('visibilidad y horario pasan al repositorio (D-05)', () async {
    final t = _armar(_conLogo);
    final r = await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          visibleEnDirectorio: false,
          horario: 'Lun a vie 8 a. m. – 6 p. m.',
        );
    final llamada = t.repo.llamadasActualizar.single;
    expect(llamada['visibleEnDirectorio'], isFalse);
    expect(llamada['horario'], 'Lun a vie 8 a. m. – 6 p. m.');
    expect(r.visibleEnDirectorio, isFalse);
    expect(r.horario, 'Lun a vie 8 a. m. – 6 p. m.');
  });

  test('horario null y visible true también se registran', () async {
    final t = _armar(_conLogo);
    await t.c
        .read(guardarDatosClinicaProvider)
        .call(
          actual: _conLogo,
          nombre: 'A',
          ciudad: '',
          direccion: '',
          telefono: '',
          visibleEnDirectorio: true,
        );
    final llamada = t.repo.llamadasActualizar.single;
    expect(llamada['visibleEnDirectorio'], isTrue);
    expect(llamada.containsKey('horario'), isTrue);
    expect(llamada['horario'], isNull);
  });
}
