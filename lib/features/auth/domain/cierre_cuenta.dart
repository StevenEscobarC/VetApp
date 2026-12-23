/// Qué pasa si esta cuenta se elimina. Lo decide el servidor
/// (`_caso_cierre`), con la misma regla que usa al borrar.
enum CasoCierre {
  /// Dueño de mascota.
  dueno,

  /// Veterinario activo con colegas que siguen en la clínica.
  colega,

  /// Veterinario que ya no tiene acceso a la clínica.
  retirado,

  /// Único veterinario activo: su cuenta cierra la clínica.
  cierraClinica,

  /// Único administrador con equipo: primero debe nombrar a otro.
  adminUnico,

  /// La cuenta ya fue eliminada.
  cerrada,
}

/// Lo que la pantalla de confirmación necesita decir antes de eliminar.
class ResumenCuenta {
  const ResumenCuenta({
    required this.caso,
    this.diasConservacion = 30,
    this.clinica = '',
    this.pacientes = 0,
    this.colegas = 0,
    this.misCitasFuturas = 0,
    this.resenas = 0,
    this.veterinariasVinculadas = 0,
  });

  final CasoCierre caso;
  final int diasConservacion;
  final String clinica;
  final int pacientes;
  final int colegas;
  final int misCitasFuturas;
  final int resenas;
  final int veterinariasVinculadas;
}

/// La cuenta ya está eliminada en el servidor.
class ResultadoCierre {
  const ResultadoCierre({
    required this.accesoPendiente,
    this.clinicaCerrada = false,
  });

  /// Falta que `borrar-acceso` quite el correo y la contraseña.
  final bool accesoPendiente;

  /// La clínica se cerró con la cuenta. También es `false` cuando se perdió
  /// la respuesta: en ese caso no se puede afirmar.
  final bool clinicaCerrada;
}

enum MotivoCierre {
  contrasena,
  contrasenaReciente,
  adminUnico,
  cierraClinica,
  sinConexion,

  /// Se perdió la respuesta y tampoco se pudo releer el estado.
  incierto,

  /// Se perdió la respuesta, pero al releer la cuenta seguía abierta.
  sigueActiva,
  otro,
}

/// Fallo al eliminar la cuenta, con mensaje en español para la pantalla. La
/// capa de datos traduce a este tipo todos los errores del SDK.
class CierreFailure implements Exception {
  const CierreFailure(this.message, [this.motivo = MotivoCierre.otro]);

  final String message;
  final MotivoCierre motivo;

  @override
  String toString() => message;
}
