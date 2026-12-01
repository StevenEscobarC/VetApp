import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Escucha "la app volvió a primer plano" que, una vez quitada, ignora
/// cualquier llamada. Reemplaza a [AppLifecycleListener] en providers y
/// pantallas: Inicio invalida varios providers en su propio regreso, lo que
/// desecha sus escuchas en medio del reparto del evento; el binding igual las
/// llama (recorre una copia de la lista) y un [AppLifecycleListener]
/// desechado falla (assert en debug, `Ref` muerto en release). Esta escucha,
/// ya quitada, simplemente no hace nada.
///
/// Se registra al crearse; quien la crea llama [quitar] al desecharse.
class AlReanudar with WidgetsBindingObserver {
  AlReanudar(this._alReanudar) {
    WidgetsBinding.instance.addObserver(this);
  }

  /// Registra la escucha para un provider y la quita en su `onDispose`.
  factory AlReanudar.enRef(Ref ref, VoidCallback alReanudar) {
    final escucha = AlReanudar(alReanudar);
    ref.onDispose(escucha.quitar);
    return escucha;
  }

  final VoidCallback _alReanudar;
  bool _activa = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_activa && state == AppLifecycleState.resumed) _alReanudar();
  }

  void quitar() {
    if (!_activa) return;
    _activa = false;
    WidgetsBinding.instance.removeObserver(this);
  }
}
