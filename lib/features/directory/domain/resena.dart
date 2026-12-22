/// Reseña pública de una clínica tal como la entrega el servidor. [autor]
/// ya llega como "Nombre I." (`_nombre_corto`, D-13): nunca hay email ni id
/// del autor en el cliente. [esMia] lo calcula el servidor con `auth.uid()`.
class Resena {
  const Resena({
    required this.id,
    required this.autor,
    required this.estrellas,
    required this.creadaEn,
    required this.actualizadaEn,
    this.comentario,
    this.esMia = false,
    this.oculta = false,
  });

  factory Resena.desdeFila(Map<String, dynamic> fila) {
    final comentario = (fila['comentario'] as String?)?.trim();
    return Resena(
      id: fila['id'] as String,
      autor: fila['autor'] as String? ?? '',
      estrellas: (fila['estrellas'] as num?)?.toInt() ?? 0,
      comentario: (comentario == null || comentario.isEmpty)
          ? null
          : comentario,
      creadaEn: DateTime.parse(fila['created_at'] as String).toUtc(),
      actualizadaEn: DateTime.parse(fila['updated_at'] as String).toUtc(),
      esMia: fila['es_mia'] as bool? ?? false,
      oculta: fila['oculta'] as bool? ?? false,
    );
  }

  final String id;
  final String autor;
  final int estrellas;
  final String? comentario;
  final DateTime creadaEn;
  final DateTime actualizadaEn;
  final bool esMia;

  /// Solo llega en la propia: nadie más la ve ni cuenta en el promedio.
  final bool oculta;

  /// Marca "editada" (UI-SPEC §3.4): el servidor toca `updated_at` al
  /// guardar; un minuto de margen evita marcar la creación misma.
  bool get editada =>
      actualizadaEn.difference(creadaEn) > const Duration(minutes: 1);
}

/// Réplica de `public._nombre_corto` solo para la vista previa "Se
/// publicará como …" antes de que exista la reseña: con menos de dos
/// palabras, la primera; si no, la primera más la inicial de la segunda en
/// mayúscula y un punto.
String nombreCortoAutor(String nombreCompleto) {
  final palabras = nombreCompleto
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (palabras.isEmpty) return '';
  if (palabras.length < 2) return palabras.first;
  final inicial = String.fromCharCode(palabras[1].runes.first).toUpperCase();
  return '${palabras.first} $inicial.';
}
