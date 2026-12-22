import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/protocolo.dart';
import 'invalidar_vacunas.dart';
import 'vacuna_providers.dart';

/// Escrituras del catálogo de protocolos. Cada una invalida el catálogo y las
/// lecturas con próximas dosis (alertas, insignias y carnés): el servidor
/// deriva sus fechas del protocolo (D-02).
class ProtocolosActions {
  ProtocolosActions(this._ref);

  final Ref _ref;

  void _refrescar() {
    _ref.invalidate(protocolosProvider);
    invalidarVacunas(_ref);
  }

  Future<String> guardar({
    String? codigo,
    required String nombre,
    required TipoDosis tipo,
    required List<String> especies,
    required int dosisSerie,
    int? intervaloSerieDias,
    int? intervaloRefuerzoDias,
    required List<int> opcionesDuracionDias,
  }) async {
    final r = await _ref
        .read(vacunaRepositoryProvider)
        .guardarProtocolo(
          codigo: codigo,
          nombre: nombre,
          tipo: tipo,
          especies: especies,
          dosisSerie: dosisSerie,
          intervaloSerieDias: intervaloSerieDias,
          intervaloRefuerzoDias: intervaloRefuerzoDias,
          opcionesDuracionDias: opcionesDuracionDias,
        );
    _refrescar();
    return r;
  }

  Future<void> restablecer(String codigo) async {
    await _ref.read(vacunaRepositoryProvider).restablecerProtocolo(codigo);
    _refrescar();
  }

  Future<void> desactivar(String codigo) async {
    await _ref.read(vacunaRepositoryProvider).desactivarProtocolo(codigo);
    _refrescar();
  }
}

final protocolosActionsProvider = Provider<ProtocolosActions>(
  (ref) => ProtocolosActions(ref),
);

/// Solo administradores editan el catálogo (D-24). En una clínica de un solo
/// veterinario ese veterinario es administrador (4.1 D-04). El servidor es la
/// autoridad; esto solo oculta acciones.
final puedeEditarProtocolosProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(authProfileProvider).value?.esAdmin ?? false,
);
