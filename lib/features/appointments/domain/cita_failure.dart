import '../../../core/errors/limite_plan.dart';

/// Error de datos de citas con mensaje ya traducido al español para
/// mostrar en UI. La capa de datos ([SupabaseCitaRepository]) traduce las
/// excepciones de Supabase (`PostgrestException`) a este tipo, así la
/// presentación nunca depende del SDK — mismo patrón que [ConsultaFailure].
/// Si el servidor rechazó la escritura por un límite del plan (`LP004` solo
/// lectura, ...), [limite] lo indica y la UI abre la hoja explicativa.
/// [yaAtendida] marca que otra persona ya aceptó o rechazó la solicitud
/// (update guardado de 0 filas): la hoja se cierra y la lista se refresca.
class CitaFailure implements Exception, ConLimitePlan {
  const CitaFailure(this.message, {this.limite, this.yaAtendida = false});

  final String message;

  final bool yaAtendida;

  @override
  final LimitePlan? limite;

  @override
  String toString() => message;
}
