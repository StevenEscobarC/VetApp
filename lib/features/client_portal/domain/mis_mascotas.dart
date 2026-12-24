/// Clínica a la que está vinculada la cuenta CLIENTE, tal como la devuelve
/// la RPC `mis_mascotas`. Solo datos públicos de contacto: nunca NIT ni
/// datos de otros clientes (D-11, T-09-01). [logoPath] es la ruta del
/// objeto en Storage (nunca una URL firmada); `''` llega como `null`.
class ClinicaVinculada {
  const ClinicaVinculada({
    required this.id,
    required this.nombre,
    required this.ciudad,
    required this.telefono,
    this.logoPath,
    required this.enDirectorio,
    bool? aceptaSolicitudes,
  }) : aceptaSolicitudes = aceptaSolicitudes ?? enDirectorio;

  final String id;
  final String nombre;
  final String ciudad;
  final String telefono;
  final String? logoPath;

  /// `false` si la clínica no aparece en el directorio público; el dueño ya
  /// vinculado la sigue viendo aquí.
  final bool enDirectorio;

  /// `true` si alguien en la clínica recibe solicitudes: habilita su detalle y
  /// "Agendar cita" aunque esté oculta. Si el servidor no lo manda, vale
  /// [enDirectorio].
  final bool aceptaSolicitudes;

  factory ClinicaVinculada.desdeJson(Map<String, dynamic> j) =>
      ClinicaVinculada(
        id: j['id'] as String,
        nombre: (j['nombre'] as String?) ?? '',
        ciudad: (j['ciudad'] as String?) ?? '',
        telefono: (j['telefono'] as String?) ?? '',
        logoPath: _textoONull(j['logo_path']),
        enDirectorio: (j['en_directorio'] as bool?) ?? false,
        aceptaSolicitudes: j['acepta_solicitudes'] as bool?,
      );
}

/// Mascota del dueño vista desde el portal. A propósito sin historia
/// clínica, sin cobros, sin notas y sin foto (D-11): aunque el servidor
/// mandara más campos, este modelo los descarta. [especie] es el texto crudo
/// de la BD; [especieEtiqueta] lo traduce para la UI.
class MascotaCliente {
  const MascotaCliente({
    required this.id,
    required this.nombre,
    required this.especie,
    this.raza,
    this.fechaNacimiento,
    this.fallecidaEn,
  });

  final String id;
  final String nombre;
  final String especie;
  final String? raza;
  final DateTime? fechaNacimiento;

  /// Día en que falleció; null si vive.
  final DateTime? fallecidaEn;

  factory MascotaCliente.desdeJson(Map<String, dynamic> j) => MascotaCliente(
    id: j['id'] as String,
    nombre: (j['nombre'] as String?) ?? '',
    especie: (j['especie'] as String?) ?? '',
    raza: _textoONull(j['raza']),
    fechaNacimiento: switch (j['fecha_nacimiento']) {
      final String s when s.isNotEmpty => DateTime.parse(s),
      _ => null,
    },
    fallecidaEn: switch (j['fallecida_en']) {
      final String s when s.isNotEmpty => DateTime.parse(s),
      _ => null,
    },
  );

  /// Años completos, misma regla que `Mascota.edadEnAnios`.
  int? get edadEnAnios {
    if (fechaNacimiento == null) return null;
    final now = DateTime.now();
    var edad = now.year - fechaNacimiento!.year;
    if (now.month < fechaNacimiento!.month ||
        (now.month == fechaNacimiento!.month &&
            now.day < fechaNacimiento!.day)) {
      edad--;
    }
    return edad;
  }

  /// 'Perro', 'Gato' u 'Otro' para cualquier valor no reconocido.
  String get especieEtiqueta => switch (especie.trim().toLowerCase()) {
    'perro' => 'Perro',
    'gato' => 'Gato',
    _ => 'Otro',
  };
}

/// Cita o solicitud del dueño en una clínica vinculada. [fechaHora] es el
/// instante UTC; en una solicitud es el marcador 09:00/14:00 de Bogotá que
/// arma el servidor según [franjaPreferida] (D-08). Sin notas internas de
/// la clínica (D-11).
class CitaCliente {
  const CitaCliente({
    required this.id,
    required this.fechaHora,
    required this.estado,
    this.franjaPreferida,
    required this.motivo,
    this.motivoRechazo,
    required this.esSolicitud,
    required this.nombresMascotas,
    this.rechazada = false,
    this.vencida = false,
  });

  final String id;
  final DateTime fechaHora;
  final String estado;

  /// 'manana', 'tarde' o `null` si no es una solicitud.
  final String? franjaPreferida;
  final String motivo;
  final String? motivoRechazo;
  final bool esSolicitud;
  final List<String> nombresMascotas;

  /// Solicitud que la clínica no aceptó: el servidor la devuelve 7 días
  /// (UI-SPEC §8.2). Una cita que la clínica canceló no cuenta. El servidor
  /// la marca solo en el paso solicitada -> cancelada (`citas.rechazada_at`,
  /// 09-23); el cliente no deduce nada.
  final bool rechazada;

  /// Solicitud sin respuesta cuyo día preferido ya pasó (antes de hoy en
  /// Bogotá). El servidor la devuelve 7 días más (09-24); el lado del
  /// veterinario nunca la muestra.
  final bool vencida;

  factory CitaCliente.desdeJson(Map<String, dynamic> j) => CitaCliente(
    id: j['id'] as String,
    fechaHora: DateTime.parse(j['fecha_hora'] as String).toUtc(),
    estado: (j['estado'] as String?) ?? '',
    franjaPreferida: _textoONull(j['franja_preferida']),
    motivo: (j['motivo'] as String?) ?? '',
    motivoRechazo: _textoONull(j['motivo_rechazo']),
    esSolicitud: (j['es_solicitud'] as bool?) ?? false,
    nombresMascotas: [
      for (final n in (j['mascotas'] as List? ?? const [])) n as String,
    ],
    rechazada: (j['rechazada'] as bool?) ?? false,
    vencida: (j['vencida'] as bool?) ?? false,
  );
}

/// Un bloque de "Mis mascotas": una clínica vinculada con las mascotas del
/// dueño en ella y sus citas/solicitudes, en el orden del servidor.
class GrupoMisMascotas {
  const GrupoMisMascotas({
    required this.clinica,
    required this.mascotas,
    required this.citas,
  });

  final ClinicaVinculada clinica;
  final List<MascotaCliente> mascotas;
  final List<CitaCliente> citas;

  factory GrupoMisMascotas.desdeJson(Map<String, dynamic> j) =>
      GrupoMisMascotas(
        clinica: ClinicaVinculada.desdeJson(
          Map<String, dynamic>.from(j['clinica'] as Map),
        ),
        mascotas: [
          for (final m in (j['mascotas'] as List? ?? const []))
            MascotaCliente.desdeJson(Map<String, dynamic>.from(m as Map)),
        ],
        citas: [
          for (final c in (j['citas'] as List? ?? const []))
            CitaCliente.desdeJson(Map<String, dynamic>.from(c as Map)),
        ],
      );
}

String? _textoONull(Object? v) {
  final t = (v as String?)?.trim();
  return (t == null || t.isEmpty) ? null : t;
}
