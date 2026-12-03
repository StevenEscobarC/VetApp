import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/features/appointments/domain/cita_failure.dart';
import 'package:vetapp/features/appointments/domain/entities/cita.dart';
import 'package:vetapp/features/appointments/domain/entities/solicitud_cita.dart';

Map<String, dynamic> _fila({
  List<String> mascotas = const ['Luna', 'Rocky'],
  bool conCliente = true,
  String? franja = 'tarde',
}) => {
  'id': 's1',
  'fecha_hora': '2026-12-10T14:00:00+00:00',
  'franja_preferida': franja,
  'motivo': 'Vacuna anual',
  'created_at': '2026-12-01T20:15:00+00:00',
  'veterinario_id': 'vet-1',
  if (conCliente) 'clientes': {'nombre': 'María Pérez', 'telefono': '3000000'},
  'cita_mascotas': [
    for (final n in mascotas)
      {
        'mascotas': {'id': 'm-$n', 'nombre': n, 'especie': 'perro'},
      },
  ],
};

SolicitudCita _con(List<String> nombres) => SolicitudCita(
  id: 's',
  fechaPreferida: DateTime.utc(2026, 12, 10),
  franja: FranjaSolicitud.manana,
  motivo: 'Control',
  recibidaEn: DateTime.utc(2026, 12, 1),
  clienteNombre: 'Ana',
  veterinarioId: 'vet-1',
  mascotas: [
    for (final n in nombres)
      MascotaDeCita(id: 'id-$n', nombre: n, especie: 'perro'),
  ],
);

void main() {
  group('SolicitudCita.desdeFila', () {
    test('mapea mascotas, cliente, franja, motivo y fechas UTC', () {
      final s = SolicitudCita.desdeFila(_fila());
      expect(s.id, 's1');
      expect(s.franja, FranjaSolicitud.tarde);
      expect(s.motivo, 'Vacuna anual');
      expect(s.veterinarioId, 'vet-1');
      expect(s.clienteNombre, 'María Pérez');
      expect(s.clienteTelefono, '3000000');
      expect(s.mascotas.map((m) => m.nombre), ['Luna', 'Rocky']);
      expect(s.mascotas.first.id, 'm-Luna');
      expect(s.fechaPreferida, DateTime.utc(2026, 12, 10, 14));
      expect(s.fechaPreferida.isUtc, isTrue);
      expect(s.recibidaEn, DateTime.utc(2026, 12, 1, 20, 15));
      expect(s.recibidaEn.isUtc, isTrue);
    });

    test('sin embed de clientes el nombre y el teléfono quedan vacíos', () {
      final s = SolicitudCita.desdeFila(_fila(conCliente: false));
      expect(s.clienteNombre, '');
      expect(s.clienteTelefono, '');
    });

    test('franja null se lee como mañana', () {
      expect(
        SolicitudCita.desdeFila(_fila(franja: null)).franja,
        FranjaSolicitud.manana,
      );
    });
  });

  group('nombresMascotas', () {
    test('une como Cita', () {
      expect(_con([]).nombresMascotas, '');
      expect(_con(['Luna']).nombresMascotas, 'Luna');
      expect(_con(['Luna', 'Rocky']).nombresMascotas, 'Luna y Rocky');
      expect(
        _con(['Luna', 'Rocky', 'Max']).nombresMascotas,
        'Luna, Rocky y Max',
      );
    });
  });

  group('FranjaSolicitud', () {
    test('desdeValor', () {
      expect(FranjaSolicitud.desdeValor('manana'), FranjaSolicitud.manana);
      expect(FranjaSolicitud.desdeValor('tarde'), FranjaSolicitud.tarde);
      expect(FranjaSolicitud.desdeValor(null), FranjaSolicitud.manana);
      expect(FranjaSolicitud.desdeValor('raro'), FranjaSolicitud.manana);
    });

    test('etiquetas', () {
      expect(FranjaSolicitud.manana.etiqueta, 'Mañana');
      expect(FranjaSolicitud.tarde.etiqueta, 'Tarde');
    });
  });

  group('CitaFailure.yaAtendida', () {
    test('por defecto es false', () {
      expect(const CitaFailure('x').yaAtendida, isFalse);
      expect(const CitaFailure('x').limite, isNull);
    });

    test('se puede marcar', () {
      expect(const CitaFailure('x', yaAtendida: true).yaAtendida, isTrue);
    });
  });
}
