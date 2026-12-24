import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vetapp/core/data/cliente_con_copia.dart';
import 'package:vetapp/core/data/copia_local_archivos.dart';
import 'package:vetapp/core/data/supabase_client_provider.dart';

import 'helpers/fake_gotrue.dart';
import 'helpers/fake_offline.dart';

void main() {
  late FakeCopiaLocal copia;
  late Future<http.Response> Function(http.Request) red;
  late ClienteConCopia cliente;
  late SupabaseClient supabase;
  String? usuario;
  var ahora = DateTime.utc(2026);

  http.Response ok(Object o) => http.Response(
    jsonEncode(o),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  Future<http.Response> sinSenal(http.Request _) async =>
      throw http.ClientException('sin señal');

  setUp(() {
    copia = FakeCopiaLocal();
    usuario = 'vet-1';
    ahora = DateTime.utc(2026, 12, 23, 14);
    red = (_) async => ok([]);
    cliente = ClienteConCopia(
      // Como en la red real, la respuesta lleva su petición (postgrest la usa).
      MockClient((r) async {
        final x = await red(r);
        return http.Response.bytes(
          x.bodyBytes,
          x.statusCode,
          headers: x.headers,
          request: r,
        );
      }),
      copia,
      usuarioId: () => usuario,
      reloj: () => ahora,
    );
    supabase = SupabaseClient(
      'http://localhost',
      'clave',
      httpClient: cliente,
      accessToken: () async => 'token',
      postgrestOptions: const PostgrestClientOptions(),
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
  });

  test('sin señal devuelve la última lectura, con tildes', () async {
    red = (_) async => ok([
      {'nombre': 'Ñandú'},
    ]);
    await supabase.from('mascotas').select();
    expect(cliente.estado.value.sinSenal, isFalse);

    red = sinSenal;
    expect(await supabase.from('mascotas').select(), [
      {'nombre': 'Ñandú'},
    ]);
    expect(cliente.estado.value.sinSenal, isTrue);
    expect(cliente.estado.value.datosDe, DateTime.utc(2026, 12, 23, 14));

    red = (_) async => ok([]);
    expect(await supabase.from('mascotas').select(), isEmpty);
    expect(cliente.estado.value.sinSenal, isFalse);
  });

  test('.single() y las funciones de lectura también se guardan', () async {
    red = (_) async => ok({'id': 'a'});
    await supabase.from('mascotas').select().eq('id', 'a').single();
    await supabase.rpc('carne_de_mascota', params: {'p_mascota_id': 'a'});
    red = sinSenal;
    expect(await supabase.from('mascotas').select().eq('id', 'a').single(), {
      'id': 'a',
    });
    expect(
      await supabase.rpc('carne_de_mascota', params: {'p_mascota_id': 'a'}),
      {'id': 'a'},
    );
    await expectLater(
      supabase.rpc('carne_de_mascota', params: {'p_mascota_id': 'b'}),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('una cuenta nunca recibe la copia de otra', () async {
    await supabase.from('mascotas').select();
    usuario = 'vet-2';
    red = sinSenal;
    await expectLater(
      supabase.from('mascotas').select().retry(enabled: false),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('si la sesión se cierra a mitad de una lectura, no se guarda', () async {
    red = (_) async {
      usuario = null;
      return ok([]);
    };
    await supabase.from('mascotas').select();
    expect(copia.datos, isEmpty);
  });

  test('ni escrituras, ni errores, ni cobros quedan en la copia', () async {
    await supabase.rpc('registrar_consulta', params: {});
    await supabase.from('mascotas').insert({'a': 1});
    await supabase.from('cobros').select();
    await supabase.rpc('cobros_resumen');
    red = (_) async => http.Response('{"message":"no"}', 403);
    await expectLater(
      supabase.from('mascotas').select(),
      throwsA(isA<PostgrestException>()),
    );
    expect(copia.datos, isEmpty);
  });

  test('un rechazo del servidor llega tal cual aunque haya copia', () async {
    await supabase.from('mascotas').select();
    red = (_) async => http.Response('{"code":"42501","message":"no"}', 403);
    await expectLater(
      supabase.from('mascotas').select(),
      throwsA(isA<PostgrestException>()),
    );
    expect(cliente.estado.value.sinSenal, isFalse);
  });

  test('sesión vencida (401) o servidor caído (503): usa la copia', () async {
    await supabase.from('mascotas').select();
    final cambios = <bool>[];
    cliente.estado.addListener(
      () => cambios.add(cliente.estado.value.sinSenal),
    );
    for (final codigo in [401, 503]) {
      red = (_) async => http.Response('{}', codigo);
      expect(await supabase.from('mascotas').select(), isEmpty);
    }
    // Sin parpadeos: cada "volvió la señal" hace releer todo.
    expect(cambios, everyElement(isTrue));
  });

  test('un fallo de TLS cuenta como falta de señal', () async {
    await supabase.from('mascotas').select();
    red = (_) async => throw const HandshakeException('portal de acceso');
    expect(await supabase.from('mascotas').select(), isEmpty);
    expect(cliente.estado.value.sinSenal, isTrue);
    await expectLater(
      supabase.rpc('registrar_consulta', params: {}),
      throwsA(isA<http.ClientException>()),
    );
  });

  test('anuncia la fecha de la copia más vieja que se está viendo', () async {
    await supabase.from('mascotas').select();
    ahora = DateTime.utc(2026, 12, 30);
    await supabase.from('citas').select();
    red = sinSenal;
    await supabase.from('mascotas').select();
    await supabase.from('citas').select();
    expect(cliente.estado.value.datosDe, DateTime.utc(2026, 12, 23, 14));
  });

  test('en pausa (perdió el acceso) no guarda nada', () async {
    cliente.pausada = true;
    await supabase.from('mascotas').select();
    expect(copia.datos, isEmpty);
  });

  test(
    'sin espacio en el celular, la lectura con señal sigue sirviendo',
    () async {
      copia.errorAlGuardar = const FileSystemException('lleno');
      expect(await supabase.from('mascotas').select(), isEmpty);
      expect(cliente.lecturasSinGuardar, 1);
    },
  );

  testWidgets('servidor que no contesta: copia a los 8 s, luego a los 2 s', (
    tester,
  ) async {
    http.Request pedir() => http.Request(
      'GET',
      Uri.parse('http://localhost/rest/v1/mascotas?select=*'),
    );
    await tester.runAsync(() => cliente.send(pedir()));
    final nunca = Completer<http.Response>();
    red = (_) => nunca.future;
    var llego = false;
    unawaited(cliente.send(pedir()).then((_) => llego = true));
    await tester.pump(const Duration(seconds: 7));
    expect(llego, isFalse);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(llego, isTrue);

    llego = false;
    unawaited(cliente.send(pedir()).then((_) => llego = true));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(llego, isTrue);
  });

  test('"próximas citas" encuentra su copia aunque cambie la hora', () {
    String? clave(String q) => claveDeCopia(
      http.Request('GET', Uri.parse('http://x/rest/v1/citas?$q')),
      'u',
    );
    expect(
      clave('fecha_hora=gte.2026-12-23T14:00:00.000Z&limit=5'),
      clave('fecha_hora=gte.2026-12-23T19%3A30%3A05.123Z&limit=5'),
    );
    expect(
      clave('fecha_hora=gte.2026-12-23T14:00:00.000Z&limit=5'),
      clave('fecha_hora=gte.2026-12-24T14:00:00.000Z&limit=5'),
    );
    // Los rangos exactos de la agenda sí llevan la hora.
    expect(
      clave('fecha_hora=gte.2026-12-23T14:00:00.000Z'),
      isNot(clave('fecha_hora=gte.2026-12-23T19:00:00.000Z')),
    );
  });

  group('tokenDeDatos', () {
    Map<String, dynamic> vencida() => {
      ...FakeGotrue.sesionJson('password'),
      'expires_at': 1000,
      'access_token': [
        base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}')),
        base64Url.encode(utf8.encode('{"sub":"user-1","exp":1000}')),
        'firma',
      ].join('.').replaceAll('=', ''),
    };

    testWidgets('vencido y sin señal: devuelve el vencido, sin colgarse', (
      tester,
    ) async {
      final servidor = FakeGotrue();
      servidor.forzadas['/token'] = [
        for (var i = 0; i < 20; i++) http.ClientException('sin señal'),
      ];
      final auth = servidor.cliente.auth;
      auth.onAuthStateChange.listen((_) {}, onError: (_) {});
      await auth.setInitialSession(jsonEncode(vencida()));
      String? token;
      unawaited(tokenDeDatos(auth).then((t) => token = t));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(token, vencida()['access_token']);
      expect(auth.currentSession, isNotNull);
      await tester.pump(const Duration(seconds: 30));
    });

    test('vigente: no pide nada', () async {
      final servidor = FakeGotrue();
      final auth = servidor.cliente.auth;
      await auth.setInitialSession(
        jsonEncode(FakeGotrue.sesionJson('password')),
      );
      expect(await tokenDeDatos(auth), isNotNull);
      expect(servidor.peticiones, isEmpty);
    });
  });

  test(
    'archivos: lo que se estaba guardando no sobrevive al borrado',
    () async {
      final dir = await Directory.systemTemp.createTemp('copia');
      addTearDown(() => dir.delete(recursive: true));
      final a = CopiaLocalPlataforma(carpeta: dir);
      await a.guardar('viejo', 'v');
      final escrituras = [for (var i = 0; i < 30; i++) a.guardar('k$i', 'v')];
      final borrado = a.borrarTodo();
      final nueva = a.guardar('nuevo', 'de la otra cuenta');
      await Future.wait([...escrituras, borrado, nueva]);
      expect(
        Directory(
          '${dir.path}/copia',
        ).listSync().map((f) => f.path.split(RegExp(r'[/\\]')).last),
        ['nuevo'],
      );
    },
  );

  test('archivos: guarda, relee, vence a los 30 días y borra todo', () async {
    final dir = await Directory.systemTemp.createTemp('copia');
    addTearDown(() => dir.delete(recursive: true));
    final a = CopiaLocalPlataforma(carpeta: dir);
    await a.guardar('x', 'ñ');
    await a.guardar('x', 'ñu');
    await a.guardar('viejo', 'v');
    expect(await a.leer('x'), 'ñu');
    await File(
      '${dir.path}/copia/viejo',
    ).setLastModified(DateTime.now().subtract(const Duration(days: 31)));
    final b = CopiaLocalPlataforma(carpeta: dir);
    expect(await b.leer('viejo'), isNull);
    expect(await b.leer('x'), 'ñu');
    await b.borrarTodo();
    expect(await b.leer('x'), isNull);
    await b.guardar('y', '1');
    expect(await b.leer('y'), '1');
  });
}
