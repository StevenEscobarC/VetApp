import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/features/directory/domain/clinica_directorio.dart';
import 'package:vetapp/features/directory/domain/directorio_failure.dart';
import 'package:vetapp/features/directory/domain/filtro_directorio.dart';
import 'package:vetapp/features/directory/domain/resena.dart';

ClinicaDirectorio _c(String id, String nombre, String ciudad) =>
    ClinicaDirectorio(
      id: id,
      nombre: nombre,
      ciudad: ciudad,
      direccion: 'Calle 1',
      telefono: '',
    );

Map<String, dynamic> _resenaJson({
  String id = 'r1',
  String created = '2026-11-01T10:00:00Z',
  String updated = '2026-11-01T10:00:00Z',
  bool esMia = false,
}) => {
  'id': id,
  'autor': 'María G.',
  'estrellas': 4,
  'comentario': 'Muy bien',
  'created_at': created,
  'updated_at': updated,
  'es_mia': esMia,
};

void main() {
  group('ClinicaDirectorio.desdeFila', () {
    test('mapea calificación, reseñas y normaliza vacíos', () {
      final c = ClinicaDirectorio.desdeFila({
        'id': 'c1',
        'nombre': 'Clínica El Sol',
        'ciudad': 'Bogotá',
        'direccion': 'Calle 1',
        'telefono': '',
        'horario': '  ',
        'logo_path': '',
        'calificacion': 4.3,
        'num_resenas': 7,
      });
      expect(c.calificacion, 4.3);
      expect(c.numResenas, 7);
      expect(c.horario, isNull);
      expect(c.logoPath, isNull);
    });

    test('calificación null es "sin reseñas" y num_resenas null es 0', () {
      final c = ClinicaDirectorio.desdeFila({
        'id': 'c1',
        'nombre': 'A',
        'ciudad': 'B',
        'direccion': 'C',
        'telefono': 'D',
        'horario': '',
        'logo_path': 'c1/logo.png',
        'calificacion': null,
        'num_resenas': null,
      });
      expect(c.calificacion, isNull);
      expect(c.numResenas, 0);
      expect(c.horario, isNull);
      expect(c.logoPath, 'c1/logo.png');
    });

    test('calificación entera llega como double', () {
      final c = ClinicaDirectorio.desdeFila({
        'id': 'c1',
        'nombre': 'A',
        'ciudad': 'B',
        'direccion': 'C',
        'telefono': 'D',
        'calificacion': 4,
        'num_resenas': 1,
      });
      expect(c.calificacion, 4.0);
    });
  });

  group('DetalleClinica.desdeJson', () {
    test('mapea vinculado, total, mi reseña y recientes', () {
      final d = DetalleClinica.desdeJson({
        'id': 'c1',
        'nombre': 'A',
        'ciudad': 'B',
        'direccion': 'C',
        'telefono': 'D',
        'horario': 'L-V 8-6',
        'logo_path': null,
        'calificacion': 4.5,
        'num_resenas': 3,
        'vinculado': true,
        'total_resenas': 3,
        'mi_resena': _resenaJson(id: 'mia', esMia: true),
        'resenas_recientes': [_resenaJson(id: 'r1'), _resenaJson(id: 'r2')],
      });
      expect(d.clinica.id, 'c1');
      expect(d.clinica.horario, 'L-V 8-6');
      expect(d.vinculado, isTrue);
      expect(d.totalResenas, 3);
      expect(d.miResena!.id, 'mia');
      expect(d.miResena!.esMia, isTrue);
      expect(d.recientes.map((r) => r.id), ['r1', 'r2']);
    });

    test('sin mi reseña ni recientes', () {
      final d = DetalleClinica.desdeJson({
        'id': 'c1',
        'nombre': 'A',
        'ciudad': 'B',
        'direccion': 'C',
        'telefono': 'D',
        'vinculado': false,
        'total_resenas': 0,
        'mi_resena': null,
        'resenas_recientes': [],
      });
      expect(d.vinculado, isFalse);
      expect(d.miResena, isNull);
      expect(d.recientes, isEmpty);
      expect(d.totalResenas, 0);
    });
  });

  group('Resena', () {
    test('mapea la fila con fechas en UTC', () {
      final r = Resena.desdeFila(_resenaJson(esMia: true));
      expect(r.autor, 'María G.');
      expect(r.estrellas, 4);
      expect(r.comentario, 'Muy bien');
      expect(r.esMia, isTrue);
      expect(r.creadaEn.isUtc, isTrue);
      expect(r.creadaEn, DateTime.utc(2026, 11, 1, 10));
    });

    test('editada: 30 s después no, 2 min después sí', () {
      expect(
        Resena.desdeFila(
          _resenaJson(updated: '2026-11-01T10:00:30Z'),
        ).editada,
        isFalse,
      );
      expect(
        Resena.desdeFila(
          _resenaJson(updated: '2026-11-01T10:02:00Z'),
        ).editada,
        isTrue,
      );
    });

    test('nombreCortoAutor replica _nombre_corto del servidor', () {
      expect(nombreCortoAutor('María Gómez Ruiz'), 'María G.');
      expect(nombreCortoAutor('Carlos'), 'Carlos');
      expect(nombreCortoAutor('  ana   pérez '), 'ana P.');
      expect(nombreCortoAutor(''), '');
    });
  });

  test('DirectorioFailure lleva el mensaje y sinConexion', () {
    const f = DirectorioFailure('x', sinConexion: true);
    expect(f.message, 'x');
    expect(f.sinConexion, isTrue);
    expect(f.toString(), 'x');
    expect(const DirectorioFailure('y').sinConexion, isFalse);
  });

  group('filtrarDirectorio', () {
    final lista = [
      _c('1', 'Clínica El Sol', 'Bogotá'),
      _c('2', 'Peluditos', 'Medellín'),
      _c('3', 'Solar Vet', 'Medellín'),
      _c('4', 'Huellas', 'Bogotá'),
    ];

    test('"bogota" coincide con la ciudad "Bogotá"', () {
      expect(
        filtrarDirectorio(lista, consulta: 'bogota').map((c) => c.id),
        ['1', '4'],
      );
    });

    test('"SOL" coincide con el nombre, en el orden del servidor', () {
      expect(
        filtrarDirectorio(lista, consulta: 'SOL').map((c) => c.id),
        ['1', '3'],
      );
    });

    test('consulta y ciudad se combinan con AND', () {
      expect(
        filtrarDirectorio(
          lista,
          consulta: 'sol',
          ciudad: 'medellin',
        ).map((c) => c.id),
        ['3'],
      );
    });

    test('sin consulta ni ciudad devuelve la lista igual y en orden', () {
      expect(filtrarDirectorio(lista).map((c) => c.id), ['1', '2', '3', '4']);
      expect(
        filtrarDirectorio(lista, consulta: '   ').map((c) => c.id),
        ['1', '2', '3', '4'],
      );
    });

    test('sin coincidencias da lista vacía', () {
      expect(filtrarDirectorio(lista, consulta: 'cali'), isEmpty);
    });
  });

  test('ciudadesDistintas: un chip por ciudad normalizada, A-Z', () {
    final lista = [
      _c('1', 'A', 'Medellín'),
      _c('2', 'B', 'medellin '),
      _c('3', 'C', 'Bogotá'),
      _c('4', 'D', ''),
      _c('5', 'E', 'Medellín'),
    ];
    final chips = ciudadesDistintas(lista);
    expect(chips.map((c) => c.clave), ['bogota', 'medellin']);
    expect(chips.map((c) => c.etiqueta), ['Bogotá', 'Medellín']);
  });
}
