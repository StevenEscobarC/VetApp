/// Resultado de una vinculación exitosa por código (`vincular_cliente` con
/// `ok: true`): la clínica a la que quedó vinculada la cuenta y cuántas
/// mascotas trae. Los fallos no llegan aquí: son `VinculacionFailure`
/// (D-10).
class ResultadoVinculacion {
  const ResultadoVinculacion({
    required this.clinicaId,
    required this.clinicaNombre,
    required this.mascotas,
  });

  final String clinicaId;
  final String clinicaNombre;
  final int mascotas;
}
