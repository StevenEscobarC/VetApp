import 'package:flutter_riverpod/misc.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_cierre_repository.dart';
import 'package:vetapp/features/auth/domain/cierre_cuenta.dart';
import 'package:vetapp/features/auth/presentation/providers/cierre_cuenta_providers.dart';
import 'package:vetapp/features/auth/presentation/providers/limpieza_local.dart';

/// [SupabaseCierreRepository] en memoria: [resumenActual] y [resultado] son
/// lo que responde, y cada `error*` se lanza en su lugar.
class FakeCierreRepository implements SupabaseCierreRepository {
  FakeCierreRepository([
    this.resumenActual = const ResumenCuenta(caso: CasoCierre.dueno),
  ]);

  ResumenCuenta resumenActual;
  ResultadoCierre resultado = const ResultadoCierre(accesoPendiente: false);
  Object? errorResumen;
  CierreFailure? errorEliminar;
  CierreFailure? errorComprobar;
  bool accesoQuitado = true;

  /// Si no es null, [eliminar] espera este future antes de responder.
  Future<void>? retener;

  final eliminaciones = <({String password, bool cerrarClinica})>[];
  int comprobaciones = 0;

  /// Orden de los pasos finales.
  final pasos = <String>[];

  @override
  String? usuarioId = 'vet-1';

  @override
  Future<ResumenCuenta> resumen() async {
    if (errorResumen case final e?) throw e;
    return resumenActual;
  }

  @override
  Future<ResultadoCierre> eliminar({
    required String password,
    required bool cerrarClinica,
  }) async {
    eliminaciones.add((password: password, cerrarClinica: cerrarClinica));
    await retener;
    if (errorEliminar case final e?) throw e;
    return resultado;
  }

  @override
  Future<ResultadoCierre> comprobar() async {
    comprobaciones++;
    if (errorComprobar case final e?) throw e;
    return resultado;
  }

  @override
  Future<bool> quitarAcceso() async {
    pasos.add('quitarAcceso');
    return accesoQuitado;
  }

  @override
  Future<void> cerrarSesionLocal() async => pasos.add('cerrarSesion');
}

List<Override> cierreOverrides([FakeCierreRepository? repo]) => [
  cierreRepositoryProvider.overrideWithValue(repo ?? FakeCierreRepository()),
  vaciarCacheProvider.overrideWithValue(() async {}),
];
