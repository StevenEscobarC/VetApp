/// Motivo de un reporte de reseña: [clave] es el valor que acepta el
/// servidor y [etiqueta] lo que lee la persona en la hoja.
enum MotivoReporte {
  ofensiva('ofensiva', 'Es ofensiva o irrespetuosa'),
  falsa('falsa', 'Es falsa o engañosa'),
  spam('spam', 'Es publicidad o spam'),
  datosPersonales('datos_personales', 'Muestra datos personales'),
  otro('otro', 'Otro motivo');

  const MotivoReporte(this.clave, this.etiqueta);

  final String clave;
  final String etiqueta;
}

/// Persona cuyas reseñas ya no ve la cuenta. [id] es el del bloqueo, nunca el
/// de la persona, y [autor] es el mismo "Nombre I." de las reseñas.
class AutorBloqueado {
  const AutorBloqueado({
    required this.id,
    required this.autor,
    required this.bloqueadoEn,
  });

  factory AutorBloqueado.desdeFila(Map<String, dynamic> fila) => AutorBloqueado(
    id: fila['id'] as String,
    autor: fila['autor'] as String? ?? '',
    bloqueadoEn: DateTime.parse(fila['bloqueado_at'] as String).toUtc(),
  );

  final String id;
  final String autor;
  final DateTime bloqueadoEn;
}
