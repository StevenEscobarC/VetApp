import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/data/vinculacion_revision.dart';
import 'package:vetapp/features/directory/data/repositories/supabase_directorio_repository.dart';
import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/moderacion_resenas.dart';
import 'package:vetapp/features/directory/domain/resena.dart';
import 'package:vetapp/features/directory/presentation/providers/directorio_providers.dart';

import 'helpers/fake_directorio.dart';

const _clinica = ClinicaDirectorio(
  id: 'c',
  nombre: 'Clínica El Sol',
  ciudad: 'Bogotá',
  direccion: 'Calle 1',
  telefono: '',
  calificacion: 4.5,
  numResenas: 2,
);

Resena _r(int i) => Resena(
  id: 'r$i',
  autor: 'Ana P.',
  estrellas: 5,
  creadaEn: DateTime.utc(2026, 11, 1).subtract(Duration(hours: i)),
  actualizadaEn: DateTime.utc(2026, 11, 1).subtract(Duration(hours: i)),
);

FakeDirectorioRepository _fake({int resenas = 25}) => FakeDirectorioRepository(
  clinicas: [_clinica],
  detalles: {'c': const DetalleClinica(clinica: _clinica, vinculado: false)},
  resenasPorClinica: {
    'c': [for (var i = 0; i < resenas; i++) _r(i)],
  },
);

ProviderContainer _contenedor(FakeDirectorioRepository repo) {
  final c = ProviderContainer(
    // Sin el reintento de Riverpod 3: un error a propósito queda como error.
    retry: (retryCount, error) => null,
    overrides: directorioOverrides(repo: repo),
  );
  addTearDown(c.dispose);
  c.listen(directorioProvider, (_, _) {});
  c.listen(clinicaDetalleProvider('c'), (_, _) {});
  c.listen(resenasClinicaProvider('c'), (_, _) {});
  return c;
}

int _cuenta(FakeDirectorioRepository f, String llamada) =>
    f.llamadas.where((l) => l == llamada).length;

Future<void> _releerTodo(ProviderContainer c) async {
  await c.read(directorioProvider.future);
  await c.read(clinicaDetalleProvider('c').future);
  await c.read(resenasClinicaProvider('c').future);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('directorioOverrides reemplaza el repositorio', () {
    final fake = _fake();
    final c = ProviderContainer(overrides: directorioOverrides(repo: fake));
    addTearDown(c.dispose);
    expect(c.read(directorioRepositoryProvider), same(fake));
  });

  group('directorioProvider', () {
    test('devuelve la lista del repositorio; releer no repite', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      final lista = await c.read(directorioProvider.future);
      expect(lista.single.id, 'c');
      await c.read(directorioProvider.future);
      expect(_cuenta(fake, 'directorio'), 1);
      c.invalidate(directorioProvider);
      await c.read(directorioProvider.future);
      expect(_cuenta(fake, 'directorio'), 2);
    });
  });

  group('clinicaDetalleProvider', () {
    test('relee al incrementar vinculacionRevisionProvider', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      final d = await c.read(clinicaDetalleProvider('c').future);
      expect(d!.clinica.id, 'c');
      expect(_cuenta(fake, 'detalle:c'), 1);
      c.read(vinculacionRevisionProvider.notifier).incrementar();
      await c.read(clinicaDetalleProvider('c').future);
      expect(_cuenta(fake, 'detalle:c'), 2);
    });

    test('una clínica oculta da null', () async {
      final fake = _fake()..detalles = {};
      final c = _contenedor(fake);
      expect(await c.read(clinicaDetalleProvider('c').future), isNull);
    });
  });

  group('resenasClinicaProvider', () {
    test('carga la primera página con límite 20', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      final p = await c.read(resenasClinicaProvider('c').future);
      expect(p.items, hasLength(20));
      expect(p.hayMas, isTrue);
      expect(p.cargandoMas, isFalse);
      expect(p.errorMas, isNull);
      expect(fake.paginas.single.limite, 20);
      expect(fake.paginas.single.antes, isNull);
      expect(fake.paginas.single.antesId, isNull);
    });

    test('cargarMas pide con el cursor del último y agrega', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await c.read(resenasClinicaProvider('c').future);
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      final segunda = fake.paginas[1];
      expect(segunda.antesId, 'r19');
      expect(segunda.antes, _r(19).actualizadaEn);
      expect(segunda.limite, 20);
      final p = c.read(resenasClinicaProvider('c')).value!;
      expect(p.items, hasLength(25));
      expect(p.items.last.id, 'r24');
      expect(p.hayMas, isFalse);
    });

    test('cargarMas usa actualizadaEn (columna del ORDER BY del servidor) '
        'cuando la reseña del borde fue editada (CR-01)', () async {
      final t0 = DateTime.utc(2026, 10, 1);
      final editadaEn = t0.add(const Duration(days: 3));
      final fake = _fake();
      final todas = fake.resenasPorClinica['c']!;
      final borde = Resena(
        id: 'r19',
        autor: 'Ana P.',
        estrellas: 4,
        creadaEn: t0,
        actualizadaEn: editadaEn,
      );
      todas[kResenasPorPagina - 1] = borde;
      final c = _contenedor(fake);
      await c.read(resenasClinicaProvider('c').future);
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      final segunda = fake.paginas[1];
      expect(segunda.antes, editadaEn);
      expect(segunda.antes, isNot(t0));
      expect(segunda.antesId, 'r19');
    });

    test('una reseña del borde sin editar envía esa misma fecha', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await c.read(resenasClinicaProvider('c').future);
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      final borde = _r(kResenasPorPagina - 1);
      expect(borde.creadaEn, borde.actualizadaEn);
      expect(fake.paginas[1].antes, borde.actualizadaEn);
      expect(fake.paginas[1].antesId, borde.id);
    });

    test('una página corta deja hayMas en false y cargarMas no pide', () async {
      final fake = _fake(resenas: 3);
      final c = _contenedor(fake);
      final p = await c.read(resenasClinicaProvider('c').future);
      expect(p.hayMas, isFalse);
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      expect(fake.paginas, hasLength(1));
    });

    test('un fallo en cargarMas conserva los items y fija errorMas', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await c.read(resenasClinicaProvider('c').future);
      fake.error = const DirectorioFailure(kErrorResenas);
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      final s = c.read(resenasClinicaProvider('c'));
      expect(s.hasError, isFalse);
      expect(s.value!.items, hasLength(20));
      expect(s.value!.errorMas, kErrorMasResenas);
      expect(s.value!.cargandoMas, isFalse);
      expect(s.value!.hayMas, isTrue);
    });

    test('sin señal en cargarMas muestra el texto sin conexión', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await c.read(resenasClinicaProvider('c').future);
      fake.error = const DirectorioFailure(
        kMensajeSinConexionLectura,
        sinConexion: true,
      );
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      expect(
        c.read(resenasClinicaProvider('c')).value!.errorMas,
        kMensajeSinConexionLectura,
      );
    });

    test('reintentar tras el fallo limpia errorMas y agrega', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await c.read(resenasClinicaProvider('c').future);
      fake.error = const DirectorioFailure(kErrorResenas);
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      fake.error = null;
      await c.read(resenasClinicaProvider('c').notifier).cargarMas();
      final p = c.read(resenasClinicaProvider('c')).value!;
      expect(p.errorMas, isNull);
      expect(p.items, hasLength(25));
    });
  });

  group('resenasRecientesProvider', () {
    test('pide 4 y devuelve hasta 3 ajenas, sin la mía', () async {
      final fake = _fake(resenas: 0);
      final mia = Resena(
        id: 'm',
        autor: 'María G.',
        estrellas: 5,
        creadaEn: DateTime.utc(2026, 11, 2),
        actualizadaEn: DateTime.utc(2026, 11, 2),
        esMia: true,
      );
      fake.resenasPorClinica['c'] = [mia, _r(0), _r(1), _r(2), _r(3)];
      final c = _contenedor(fake);
      c.listen(resenasRecientesProvider('c'), (_, _) {});
      final recientes = await c.read(resenasRecientesProvider('c').future);
      expect(recientes.map((r) => r.id), ['r0', 'r1', 'r2']);
      final pedida = fake.paginas.lastWhere((p) => p.limite == 4);
      expect(pedida.antes, isNull);
      expect(pedida.antesId, isNull);
    });

    test('un fallo queda como error del provider', () async {
      final fake = _fake()
        ..errorResenas = const DirectorioFailure(kErrorResenas);
      final c = ProviderContainer(
        retry: (retryCount, error) => null,
        overrides: directorioOverrides(repo: fake),
      );
      addTearDown(c.dispose);
      c.listen(resenasRecientesProvider('c'), (_, _) {});
      await expectLater(
        c.read(resenasRecientesProvider('c').future),
        throwsA(isA<DirectorioFailure>()),
      );
    });

    test('guardar y borrar lo releen', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      c.listen(resenasRecientesProvider('c'), (_, _) {});
      int recientes() => fake.paginas.where((p) => p.limite == 4).length;
      await c.read(resenasRecientesProvider('c').future);
      expect(recientes(), 1);
      await c.read(resenaActionsProvider).guardar(clinicaId: 'c', estrellas: 4);
      await c.read(resenasRecientesProvider('c').future);
      expect(recientes(), 2);
      await c.read(resenaActionsProvider).borrar('c');
      await c.read(resenasRecientesProvider('c').future);
      expect(recientes(), 3);
    });
  });

  group('moderación', () {
    test('bloquear quita al autor de las listas y lo agrega a los '
        'bloqueados', () async {
      final fake = _fake(resenas: 3);
      final c = _contenedor(fake);
      c.listen(resenasRecientesProvider('c'), (_, _) {});
      c.listen(autoresBloqueadosProvider, (_, _) {});
      await _releerTodo(c);
      expect(await c.read(resenasRecientesProvider('c').future), hasLength(3));
      expect(await c.read(autoresBloqueadosProvider.future), isEmpty);

      await c.read(resenaActionsProvider).bloquear('r0');
      expect(await c.read(resenasRecientesProvider('c').future), isEmpty);
      expect((await c.read(resenasClinicaProvider('c').future)).items, isEmpty);
      final bloqueados = await c.read(autoresBloqueadosProvider.future);
      expect(bloqueados.single.autor, 'Ana P.');

      await c.read(resenaActionsProvider).desbloquear(bloqueados.single.id);
      expect(await c.read(autoresBloqueadosProvider.future), isEmpty);
      await c.read(resenasClinicaProvider('c').future);
      expect(_cuenta(fake, 'resenas:c'), greaterThanOrEqualTo(6));
    });

    test('reportar no relee nada si sale bien', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await _releerTodo(c);
      final ya = await c
          .read(resenaActionsProvider)
          .reportar(resenaId: 'r1', motivo: MotivoReporte.falsa, detalle: 'x');
      expect(ya, isFalse);
      await _releerTodo(c);
      expect(_cuenta(fake, 'resenas:c'), 1);
      expect(fake.reportadas.single, (
        resenaId: 'r1',
        motivo: MotivoReporte.falsa,
        detalle: 'x',
      ));
    });

    test('un fallo del servidor relee las listas; sin señal, no', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await _releerTodo(c);
      fake.errorEscritura = const DirectorioFailure(
        kMensajeSinConexionLectura,
        sinConexion: true,
      );
      final acciones = c.read(resenaActionsProvider);
      await expectLater(
        acciones.bloquear('r1'),
        throwsA(isA<DirectorioFailure>()),
      );
      await _releerTodo(c);
      expect(_cuenta(fake, 'resenas:c'), 1);

      fake.errorEscritura = const DirectorioFailure(kResenaNoDisponible);
      await expectLater(
        acciones.reportar(resenaId: 'r1', motivo: MotivoReporte.spam),
        throwsA(isA<DirectorioFailure>()),
      );
      await _releerTodo(c);
      expect(_cuenta(fake, 'resenas:c'), 2);
      expect(_cuenta(fake, 'detalle:c'), 2);
    });
  });

  group('ResenaActions', () {
    test('guardar escribe e invalida detalle, reseñas y directorio', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await _releerTodo(c);
      await c
          .read(resenaActionsProvider)
          .guardar(clinicaId: 'c', estrellas: 4, comentario: 'Bien');
      expect(fake.guardadas.single, (
        clinicaId: 'c',
        estrellas: 4,
        comentario: 'Bien',
      ));
      await _releerTodo(c);
      expect(_cuenta(fake, 'directorio'), 2);
      expect(_cuenta(fake, 'detalle:c'), 2);
      expect(_cuenta(fake, 'resenas:c'), 2);
    });

    test('guardar invalida también si falla y relanza el fallo', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await _releerTodo(c);
      fake.error = const DirectorioFailure(kSoloDuenosResenan);
      await expectLater(
        c.read(resenaActionsProvider).guardar(clinicaId: 'c', estrellas: 4),
        throwsA(
          isA<DirectorioFailure>().having(
            (f) => f.message,
            'message',
            kSoloDuenosResenan,
          ),
        ),
      );
      fake.error = null;
      await _releerTodo(c);
      expect(_cuenta(fake, 'directorio'), 2);
      expect(_cuenta(fake, 'detalle:c'), 2);
      expect(_cuenta(fake, 'resenas:c'), 2);
    });

    test('borrar escribe e invalida las tres vistas', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await _releerTodo(c);
      await c.read(resenaActionsProvider).borrar('c');
      expect(fake.borradas, ['c']);
      await _releerTodo(c);
      expect(_cuenta(fake, 'directorio'), 2);
      expect(_cuenta(fake, 'detalle:c'), 2);
      expect(_cuenta(fake, 'resenas:c'), 2);
    });

    test('borrar invalida también si falla y relanza el fallo', () async {
      final fake = _fake();
      final c = _contenedor(fake);
      await _releerTodo(c);
      fake.error = const DirectorioFailure(kErrorBorrarResena);
      await expectLater(
        c.read(resenaActionsProvider).borrar('c'),
        throwsA(isA<DirectorioFailure>()),
      );
      fake.error = null;
      await _releerTodo(c);
      expect(_cuenta(fake, 'directorio'), 2);
      expect(_cuenta(fake, 'detalle:c'), 2);
      expect(_cuenta(fake, 'resenas:c'), 2);
    });
  });
}
