import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/domain/portal_failure.dart';
import 'package:vetapp/features/client_portal/domain/resultado_vinculacion.dart';
import 'package:vetapp/features/client_portal/domain/vinculacion_failure.dart';

Map<String, dynamic> _grupo() => {
  'clinica': {
    'id': 'k1',
    'nombre': 'Clínica Sol',
    'ciudad': 'Medellín',
    'telefono': 'tel-clinica',
    'logo_path': '',
    'en_directorio': false,
  },
  'mascotas': [
    {
      'id': 'm1',
      'nombre': 'Luna',
      'especie': 'perro',
      'raza': 'Criolla',
      'fecha_nacimiento': '2020-03-15',
    },
    {
      'id': 'm2',
      'nombre': 'Michi',
      'especie': 'gato',
      'raza': '',
      'fecha_nacimiento': null,
    },
  ],
  'citas': [
    {
      'id': 'c1',
      'fecha_hora': '2026-12-10T14:00:00+00:00',
      'estado': 'solicitada',
      'franja_preferida': 'manana',
      'motivo': 'Vacuna',
      'motivo_rechazo': null,
      'es_solicitud': true,
      'mascotas': ['Luna'],
    },
    {
      'id': 'c2',
      'fecha_hora': '2026-12-05T20:30:00+00:00',
      'estado': 'confirmada',
      'franja_preferida': null,
      'motivo': 'Control',
      'motivo_rechazo': null,
      'es_solicitud': false,
      'mascotas': ['Luna', 'Michi'],
    },
    {
      'id': 'c3',
      'fecha_hora': '2026-12-01T19:00:00+00:00',
      'estado': 'cancelada',
      'franja_preferida': 'tarde',
      'motivo': 'Baño',
      'motivo_rechazo': 'No hay agenda esa semana',
      'rechazada': true,
      'es_solicitud': true,
      'mascotas': ['Michi'],
    },
  ],
};

void main() {
  group('GrupoMisMascotas.desdeJson', () {
    test('mapea clínica, mascotas y citas en el orden del servidor', () {
      final g = GrupoMisMascotas.desdeJson(_grupo());

      expect(g.clinica.id, 'k1');
      expect(g.clinica.nombre, 'Clínica Sol');
      expect(g.clinica.ciudad, 'Medellín');
      expect(g.clinica.telefono, 'tel-clinica');
      expect(g.clinica.logoPath, isNull, reason: "logo_path '' -> null");
      expect(g.clinica.enDirectorio, isFalse);

      expect(g.mascotas.map((m) => m.id), ['m1', 'm2']);
      final luna = g.mascotas[0];
      expect(luna.nombre, 'Luna');
      expect(luna.especie, 'perro');
      expect(luna.raza, 'Criolla');
      expect(luna.fechaNacimiento, DateTime(2020, 3, 15));
      expect(luna.edadEnAnios, isNotNull);

      final michi = g.mascotas[1];
      expect(michi.raza, isNull, reason: "raza '' -> null");
      expect(michi.fechaNacimiento, isNull);
      expect(michi.edadEnAnios, isNull);

      expect(g.citas.map((c) => c.id), ['c1', 'c2', 'c3']);
      final solicitada = g.citas[0];
      expect(solicitada.estado, 'solicitada');
      expect(solicitada.franjaPreferida, 'manana');
      expect(solicitada.esSolicitud, isTrue);
      expect(solicitada.motivo, 'Vacuna');
      expect(solicitada.nombresMascotas, ['Luna']);
      expect(solicitada.fechaHora, DateTime.utc(2026, 12, 10, 14));
      expect(solicitada.fechaHora.isUtc, isTrue);
      expect(solicitada.rechazada, isFalse);

      final confirmada = g.citas[1];
      expect(confirmada.franjaPreferida, isNull);
      expect(confirmada.nombresMascotas, ['Luna', 'Michi']);
      expect(confirmada.rechazada, isFalse);

      final rechazada = g.citas[2];
      expect(rechazada.motivoRechazo, 'No hay agenda esa semana');
      expect(rechazada.rechazada, isTrue);
    });

    test('mascotas y citas vacías dan listas vacías', () {
      final json = _grupo()
        ..['mascotas'] = <dynamic>[]
        ..['citas'] = <dynamic>[];
      final g = GrupoMisMascotas.desdeJson(json);
      expect(g.mascotas, isEmpty);
      expect(g.citas, isEmpty);
    });

    test('en_directorio true y logo_path con ruta se conservan', () {
      final json = _grupo();
      (json['clinica'] as Map<String, dynamic>)
        ..['logo_path'] = 'k1/logo.png'
        ..['en_directorio'] = true;
      final g = GrupoMisMascotas.desdeJson(json);
      expect(g.clinica.logoPath, 'k1/logo.png');
      expect(g.clinica.enDirectorio, isTrue);
    });

    test('acepta_solicitudes manda; si falta, vale en_directorio', () {
      GrupoMisMascotas con(Map<String, dynamic> extra) {
        final json = _grupo();
        (json['clinica'] as Map<String, dynamic>).addAll(extra);
        return GrupoMisMascotas.desdeJson(json);
      }

      expect(con({}).clinica.aceptaSolicitudes, isFalse);
      expect(
        con({'en_directorio': true}).clinica.aceptaSolicitudes,
        isTrue,
      );
      final oculta = con({'acepta_solicitudes': true}).clinica;
      expect(oculta.enDirectorio, isFalse);
      expect(oculta.aceptaSolicitudes, isTrue);
    });
  });

  group('MascotaCliente', () {
    MascotaCliente m(String especie, {DateTime? nacimiento}) => MascotaCliente(
      id: 'm',
      nombre: 'X',
      especie: especie,
      fechaNacimiento: nacimiento,
    );

    test('especieEtiqueta', () {
      expect(m('perro').especieEtiqueta, 'Perro');
      expect(m('gato').especieEtiqueta, 'Gato');
      expect(m('conejo').especieEtiqueta, 'Otro');
      expect(m('otro').especieEtiqueta, 'Otro');
      expect(m(' Perro ').especieEtiqueta, 'Perro');
    });

    test('edadEnAnios cuenta años completos', () {
      final hoy = DateTime.now();
      final hace3 = DateTime(hoy.year - 3, hoy.month, hoy.day);
      expect(m('perro', nacimiento: hace3).edadEnAnios, 3);
      final manana = hoy.add(const Duration(days: 1));
      final casi2 = DateTime(manana.year - 2, manana.month, manana.day);
      expect(m('perro', nacimiento: casi2).edadEnAnios, 1);
      expect(m('perro').edadEnAnios, isNull);
    });
  });

  group('CitaCliente.rechazada', () {
    CitaCliente c({required bool esSolicitud, required String estado}) =>
        CitaCliente(
          id: 'c',
          fechaHora: DateTime.utc(2026, 12, 1, 14),
          estado: estado,
          motivo: 'Control',
          esSolicitud: esSolicitud,
          nombresMascotas: const ['Luna'],
        );

    test('el constructor no deduce rechazada: por defecto false (09-24)', () {
      expect(c(esSolicitud: true, estado: 'cancelada').rechazada, isFalse);
      expect(c(esSolicitud: false, estado: 'cancelada').rechazada, isFalse);
      expect(c(esSolicitud: true, estado: 'solicitada').rechazada, isFalse);
      expect(c(esSolicitud: true, estado: 'confirmada').rechazada, isFalse);
      expect(c(esSolicitud: true, estado: 'solicitada').vencida, isFalse);
    });

    Map<String, dynamic> json({Object? rechazada, bool conClave = true}) => {
      'id': 'c',
      'fecha_hora': '2026-12-01T19:00:00+00:00',
      'estado': 'cancelada',
      'franja_preferida': 'tarde',
      'motivo': 'Baño',
      'motivo_rechazo': null,
      'es_solicitud': true,
      'mascotas': ['Michi'],
      if (conClave) 'rechazada': rechazada,
    };

    test(
      "aceptada y luego cancelada: 'rechazada' false del servidor manda (WR-02)",
      () {
        expect(
          CitaCliente.desdeJson(json(rechazada: false)).rechazada,
          isFalse,
        );
      },
    );

    test("rechazo real: 'rechazada' true del servidor", () {
      expect(CitaCliente.desdeJson(json(rechazada: true)).rechazada, isTrue);
    });

    test("sin la clave 'rechazada' o con null: false, sin regla del cliente "
        '(09-24)', () {
      expect(CitaCliente.desdeJson(json(conClave: false)).rechazada, isFalse);
      expect(CitaCliente.desdeJson(json(rechazada: null)).rechazada, isFalse);
      final confirmada = Map<String, dynamic>.from(json(conClave: false))
        ..['estado'] = 'confirmada';
      expect(CitaCliente.desdeJson(confirmada).rechazada, isFalse);
    });

    test('el constructor respeta rechazada explícita', () {
      final rechazo = CitaCliente(
        id: 'c',
        fechaHora: DateTime.utc(2026, 12, 1, 14),
        estado: 'cancelada',
        motivo: 'Control',
        esSolicitud: true,
        rechazada: true,
        nombresMascotas: const ['Luna'],
      );
      expect(rechazo.rechazada, isTrue);
      final explicita = CitaCliente(
        id: 'c',
        fechaHora: DateTime.utc(2026, 12, 1, 14),
        estado: 'cancelada',
        motivo: 'Control',
        esSolicitud: true,
        rechazada: false,
        nombresMascotas: const ['Luna'],
      );
      expect(explicita.rechazada, isFalse);
    });
  });

  group('CitaCliente.vencida (09-24)', () {
    Map<String, dynamic> json({Object? vencida, bool conClave = true}) => {
      'id': 'v',
      'fecha_hora': '2026-12-01T14:00:00+00:00',
      'estado': 'solicitada',
      'franja_preferida': 'manana',
      'motivo': 'Control',
      'motivo_rechazo': null,
      'rechazada': false,
      'es_solicitud': true,
      'mascotas': ['Luna'],
      if (conClave) 'vencida': vencida,
    };

    test("'vencida' true del servidor", () {
      expect(CitaCliente.desdeJson(json(vencida: true)).vencida, isTrue);
    });

    test("'vencida' false, null o sin la clave -> false", () {
      expect(CitaCliente.desdeJson(json(vencida: false)).vencida, isFalse);
      expect(CitaCliente.desdeJson(json(vencida: null)).vencida, isFalse);
      expect(CitaCliente.desdeJson(json(conClave: false)).vencida, isFalse);
    });

    test('el constructor respeta vencida explícita', () {
      final c = CitaCliente(
        id: 'v',
        fechaHora: DateTime.utc(2026, 12, 1, 14),
        estado: 'solicitada',
        motivo: 'Control',
        esSolicitud: true,
        vencida: true,
        nombresMascotas: const ['Luna'],
      );
      expect(c.vencida, isTrue);
      expect(c.rechazada, isFalse);
    });
  });

  group('fallos y resultado', () {
    test('VinculacionFailure.toString devuelve el mensaje', () {
      const f = VinculacionFailure(
        'Código no válido',
        tipo: TipoVinculacion.invalido,
      );
      expect(f.toString(), 'Código no válido');
      expect(f.tipo, TipoVinculacion.invalido);
      expect(TipoVinculacion.values, [
        TipoVinculacion.invalido,
        TipoVinculacion.limite,
        TipoVinculacion.sinConexion,
        TipoVinculacion.otro,
      ]);
    });

    test(
      'PortalFailure.toString devuelve el mensaje; sinConexion por defecto false',
      () {
        const f = PortalFailure('No pudimos cargar tus mascotas.');
        expect(f.toString(), 'No pudimos cargar tus mascotas.');
        expect(f.sinConexion, isFalse);
        const g = PortalFailure('Sin conexión', sinConexion: true);
        expect(g.sinConexion, isTrue);
      },
    );

    test('ResultadoVinculacion guarda clínica y número de mascotas', () {
      const r = ResultadoVinculacion(
        clinicaId: 'k',
        clinicaNombre: 'Clínica Sol',
        mascotas: 2,
      );
      expect(r.clinicaId, 'k');
      expect(r.clinicaNombre, 'Clínica Sol');
      expect(r.mascotas, 2);
    });
  });
}
