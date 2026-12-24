/// Algo que el veterinario guardó sin señal y espera subir. Es la llamada
/// exacta al servidor: [rpc] con [params], que ya llevan el id definitivo, así
/// que repetirla nunca duplica.
class RegistroPendiente {
  const RegistroPendiente({
    required this.id,
    required this.rpc,
    required this.params,
    required this.titulo,
    required this.creado,
    this.error,
    this.fechaRechazada = false,
  });

  final String id;
  final String rpc;
  final Map<String, dynamic> params;

  /// Cómo lo reconoce el veterinario en la lista ("Consulta de Luna").
  final String titulo;
  final DateTime creado;

  /// Por qué el servidor no lo aceptó; `null` si solo espera señal.
  final String? error;

  /// El servidor no aceptó la fecha (reloj del celular mal puesto o más de 30
  /// días sin subir): reintentar lo sube con la fecha de hoy.
  final bool fechaRechazada;

  bool get rechazado => error != null;

  RegistroPendiente conError(String mensaje, {bool fecha = false}) =>
      _con(params: params, error: mensaje, fechaRechazada: fecha);

  RegistroPendiente paraReintentar() =>
      _con(params: fechaRechazada ? {...params, 'p_fecha': null} : params);

  RegistroPendiente _con({
    required Map<String, dynamic> params,
    String? error,
    bool fechaRechazada = false,
  }) => RegistroPendiente(
    id: id,
    rpc: rpc,
    params: params,
    titulo: titulo,
    creado: creado,
    error: error,
    fechaRechazada: fechaRechazada,
  );

  Map<String, dynamic> aJson() => {
    'id': id,
    'rpc': rpc,
    'params': params,
    'titulo': titulo,
    'creado': creado.toUtc().toIso8601String(),
    'error': error,
    'fecha_rechazada': fechaRechazada,
  };

  factory RegistroPendiente.desdeJson(Map<String, dynamic> j) =>
      RegistroPendiente(
        id: j['id'] as String,
        rpc: j['rpc'] as String,
        params: j['params'] as Map<String, dynamic>,
        titulo: j['titulo'] as String,
        creado: DateTime.parse(j['creado'] as String).toLocal(),
        error: j['error'] as String?,
        fechaRechazada: j['fecha_rechazada'] as bool? ?? false,
      );
}
