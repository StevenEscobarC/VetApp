import 'resena.dart';

/// Ficha pública de una clínica en el directorio. Solo trae los campos de la
/// lista blanca de `directorio_clinicas` (sin NIT ni datos de clientes).
/// [calificacion] es el promedio ya redondeado por el servidor (REV-05):
/// `null` significa "sin reseñas" y nada se promedia en Dart. [logoPath] es
/// la ruta en el bucket privado, presente solo si el servidor lo permite.
class ClinicaDirectorio {
  const ClinicaDirectorio({
    required this.id,
    required this.nombre,
    required this.ciudad,
    required this.direccion,
    required this.telefono,
    this.horario,
    this.logoPath,
    this.calificacion,
    this.numResenas = 0,
  });

  factory ClinicaDirectorio.desdeFila(Map<String, dynamic> fila) =>
      ClinicaDirectorio(
        id: fila['id'] as String,
        nombre: fila['nombre'] as String? ?? '',
        ciudad: fila['ciudad'] as String? ?? '',
        direccion: fila['direccion'] as String? ?? '',
        telefono: fila['telefono'] as String? ?? '',
        horario: _vacioANull(fila['horario'] as String?),
        logoPath: _vacioANull(fila['logo_path'] as String?),
        calificacion: (fila['calificacion'] as num?)?.toDouble(),
        numResenas: (fila['num_resenas'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final String nombre;
  final String ciudad;
  final String direccion;
  final String telefono;
  final String? horario;
  final String? logoPath;
  final double? calificacion;
  final int numResenas;
}

/// Detalle de una clínica (`directorio_clinica`): la ficha más el vínculo
/// de la cuenta, [miResena] (aparte) y hasta 3 [recientes] ajenas. Con
/// [enDirectorio] `false` la clínica está oculta y solo la recibe un dueño
/// vinculado, sin reseñas ajenas ni promedio. [puedeResenar] lo decide el
/// servidor (ya lo atendieron y su reseña no está moderada); un servidor
/// anterior no manda ninguno de los dos y todo queda como antes.
class DetalleClinica {
  const DetalleClinica({
    required this.clinica,
    required this.vinculado,
    this.miResena,
    this.recientes = const [],
    this.totalResenas = 0,
    this.enDirectorio = true,
    this.puedeResenar = true,
  });

  factory DetalleClinica.desdeJson(Map<String, dynamic> json) {
    final mia = json['mi_resena'];
    return DetalleClinica(
      clinica: ClinicaDirectorio.desdeFila(json),
      vinculado: json['vinculado'] as bool? ?? false,
      totalResenas: (json['total_resenas'] as num?)?.toInt() ?? 0,
      enDirectorio: json['en_directorio'] as bool? ?? true,
      puedeResenar: json['puede_resenar'] as bool? ?? true,
      miResena: mia == null
          ? null
          : Resena.desdeFila(Map<String, dynamic>.from(mia as Map)),
      recientes: [
        for (final r in (json['resenas_recientes'] as List? ?? const []))
          Resena.desdeFila(Map<String, dynamic>.from(r as Map)),
      ],
    );
  }

  final ClinicaDirectorio clinica;
  final bool vinculado;
  final Resena? miResena;
  final List<Resena> recientes;
  final int totalResenas;
  final bool enDirectorio;
  final bool puedeResenar;
}

String? _vacioANull(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : s;
}
