/// Datos de una clínica. Solo los administradores los editan, siempre a través
/// del RPC `actualizar_clinica`. [logoPath] es la ruta del objeto en el bucket
/// privado `clinica-logos`, nunca una URL (D-26/D-27). [nit] es el NIT o la
/// cédula opcional (D-04) normalizado (`'900123456-7'`); sale en las
/// cotizaciones y cuentas de cobro. [visibleEnDirectorio] y [horario] (D-05)
/// controlan si la clínica sale en el directorio y el horario que se publica
/// ahí; el NIT nunca se publica.
class Clinica {
  const Clinica({
    required this.id,
    required this.nombre,
    required this.ciudad,
    required this.direccion,
    required this.telefono,
    this.logoPath,
    this.nit,
    this.visibleEnDirectorio = true,
    this.horario,
    this.comoPagar,
  });

  factory Clinica.desdeJson(Map<String, dynamic> json) {
    final logo = json['logo_path'] as String?;
    final nit = json['nit'] as String?;
    final horario = json['horario'] as String?;
    return Clinica(
      id: json['id'] as String,
      nombre: json['nombre'] as String? ?? '',
      ciudad: json['ciudad'] as String? ?? '',
      direccion: json['direccion'] as String? ?? '',
      telefono: json['telefono'] as String? ?? '',
      logoPath: (logo == null || logo.isEmpty) ? null : logo,
      nit: (nit == null || nit.isEmpty) ? null : nit,
      visibleEnDirectorio: json['visible_en_directorio'] as bool? ?? false,
      horario: (horario == null || horario.trim().isEmpty) ? null : horario,
      comoPagar: json['como_pagar'] as String?,
    );
  }

  final String id;
  final String nombre;
  final String ciudad;
  final String direccion;
  final String telefono;
  final String? logoPath;
  final String? nit;
  final bool visibleEnDirectorio;
  final String? horario;

  /// Instrucciones de pago (llave, cuenta) que salen en la cuenta de cobro
  /// pendiente. Nunca se publican en el directorio.
  final String? comoPagar;

  /// [quitarLogo] permite poner [logoPath] en null (copyWith no distingue
  /// "no cambiar" de "null" por sí solo).
  Clinica copyWith({
    String? nombre,
    String? ciudad,
    String? direccion,
    String? telefono,
    String? logoPath,
    String? nit,
    bool? visibleEnDirectorio,
    String? horario,
    bool quitarLogo = false,
  }) {
    return Clinica(
      id: id,
      nombre: nombre ?? this.nombre,
      ciudad: ciudad ?? this.ciudad,
      direccion: direccion ?? this.direccion,
      telefono: telefono ?? this.telefono,
      logoPath: quitarLogo ? null : (logoPath ?? this.logoPath),
      nit: nit ?? this.nit,
      visibleEnDirectorio: visibleEnDirectorio ?? this.visibleEnDirectorio,
      horario: horario ?? this.horario,
      comoPagar: comoPagar,
    );
  }
}
