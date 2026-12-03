import 'cita.dart';

/// Franja del día que el dueño prefiere para una [SolicitudCita]. Se guarda
/// en `citas.franja_preferida` como `manana` o `tarde`.
enum FranjaSolicitud {
  manana,
  tarde;

  /// Defensivo: un valor desconocido o ausente se lee como mañana.
  static FranjaSolicitud desdeValor(String? v) =>
      v == 'tarde' ? FranjaSolicitud.tarde : FranjaSolicitud.manana;

  String get etiqueta => switch (this) {
    FranjaSolicitud.manana => 'Mañana',
    FranjaSolicitud.tarde => 'Tarde',
  };
}

/// Solicitud de cita hecha por un dueño desde el directorio (fila de `citas`
/// con `estado = 'solicitada'`). Una solicitud no es una cita: no ocupa
/// agenda hasta aceptarse (D-08); por eso no es un valor de [EstadoCita] y
/// tiene su propia consulta. [fechaPreferida] es el instante UTC que armó el
/// servidor para el día pedido (marcador, la hora real la elige el
/// veterinario al aceptar); [recibidaEn] es `created_at`. [veterinarioId] es
/// el marcador que asignó el servidor y se reescribe al aceptar.
class SolicitudCita {
  const SolicitudCita({
    required this.id,
    required this.fechaPreferida,
    required this.franja,
    required this.motivo,
    required this.recibidaEn,
    required this.clienteNombre,
    this.clienteTelefono = '',
    this.mascotas = const [],
    required this.veterinarioId,
  });

  /// Fila de `citas` (con embeds de cliente y mascotas) a [SolicitudCita].
  factory SolicitudCita.desdeFila(Map<String, dynamic> row) {
    final cliente = row['clientes'] as Map<String, dynamic>?;
    final mascotas = ((row['cita_mascotas'] as List?) ?? const [])
        .map((e) => (e as Map<String, dynamic>)['mascotas'])
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => MascotaDeCita(
            id: m['id'] as String,
            nombre: m['nombre'] as String,
            especie: m['especie'] as String,
            fotoPath: m['foto_path'] as String?,
          ),
        )
        .toList();
    return SolicitudCita(
      id: row['id'] as String,
      fechaPreferida: DateTime.parse(row['fecha_hora'] as String).toUtc(),
      franja: FranjaSolicitud.desdeValor(row['franja_preferida'] as String?),
      motivo: (row['motivo'] as String?) ?? '',
      recibidaEn: DateTime.parse(row['created_at'] as String).toUtc(),
      clienteNombre: (cliente?['nombre'] as String?) ?? '',
      clienteTelefono: (cliente?['telefono'] as String?) ?? '',
      mascotas: mascotas,
      veterinarioId: row['veterinario_id'] as String,
    );
  }

  final String id;
  final DateTime fechaPreferida;
  final FranjaSolicitud franja;
  final String motivo;
  final DateTime recibidaEn;
  final String clienteNombre;
  final String clienteTelefono;
  final List<MascotaDeCita> mascotas;
  final String veterinarioId;

  /// `Luna` / `Luna y Rocky` / `Luna, Rocky y Max` (igual que [Cita]).
  String get nombresMascotas {
    final n = mascotas.map((m) => m.nombre).toList();
    if (n.isEmpty) return '';
    if (n.length == 1) return n.first;
    return '${n.sublist(0, n.length - 1).join(', ')} y ${n.last}';
  }
}
