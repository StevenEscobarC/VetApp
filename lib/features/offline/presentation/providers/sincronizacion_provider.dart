import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/al_reanudar.dart';
import '../../../../core/data/inicio_revision.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../../appointments/presentation/providers/citas_providers.dart';
import '../../../appointments/presentation/providers/recordatorios_providers.dart'
    show sharedPreferencesProvider;
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../clients/presentation/providers/clientes_providers.dart';
import '../../../clinical_history/presentation/providers/consultas_providers.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../vaccination/presentation/providers/vacuna_providers.dart';
import '../../data/cola_local.dart';
import 'descarga_providers.dart';
import 'offline_providers.dart';

/// Durante toda la sesión: sube lo pendiente al volver la señal, relee lo que
/// estaba en pantalla, mantiene guardada la agenda cercana y borra la copia al
/// cerrar sesión o perder el acceso.
class SincronizacionOffline {
  SincronizacionOffline(this._ref) {
    _ref.listen(authProfileProvider, (_, siguiente) {
      if (siguiente.isLoading || siguiente.hasError) return;
      final perfil = siguiente.value;
      _ref.read(clienteConCopiaProvider).pausada =
          perfil != null && !perfil.activo;
      if (perfil == null || !perfil.activo) {
        _ultimaDescarga = null;
        unawaited(_intentar(_borrarCopia));
      } else if (perfil.esVeterinario) {
        unawaited(_prepararAgenda());
      }
    }, fireImmediately: true);
    _ref.listen(conexionProvider.select((c) => c.sinSenal), (antes, sinSenal) {
      if (antes == true && !sinSenal) unawaited(_alVolverLaSenal());
      _programar();
    });
    _ref.listen(pendientesProvider, (_, _) => _programar());
    AlReanudar.enRef(_ref, () {
      unawaited(_intentar(_subir));
      unawaited(_prepararAgenda());
    });
    _ref.onDispose(() {
      _reloj?.cancel();
      _relectura?.cancel();
    });
    // Lo que quedó de la última vez que se usó la app.
    unawaited(_intentar(_subir));
  }

  static const _cada = Duration(seconds: 30);
  static const _vigenciaAgenda = Duration(hours: 1);
  static const _entreRelecturas = Duration(minutes: 1);

  final Ref _ref;
  Timer? _reloj;
  DateTime? _ultimaDescarga;
  bool _preparando = false;
  Timer? _relectura;
  DateTime? _ultimaRelectura;

  bool get _hayPorSubir =>
      _ref.read(pendientesProvider).value?.any((r) => !r.rechazado) ?? false;

  /// Reintenta cada 30 s solo mientras haga falta: sin señal o con algo por
  /// subir.
  void _programar() {
    final hace = _ref.read(conexionProvider).sinSenal || _hayPorSubir;
    if (!hace) {
      _reloj?.cancel();
      _reloj = null;
      return;
    }
    if (_reloj != null) return;
    late final Timer este;
    este = _reloj = Timer(_cada, () async {
      await _intentar(_hayPorSubir ? _subir : _probarSenal);
      if (!_ref.mounted || !identical(_reloj, este)) return;
      _reloj = null;
      _programar();
    });
  }

  Future<void> _probarSenal() async {
    if (_ref.read(authProfileProvider).value?.esVeterinario ?? false) {
      await _ref.read(planRepositoryProvider).miPlan();
    }
  }

  Future<void> _subir() async {
    final n = await _ref.read(pendientesProvider.notifier).subir();
    if (n > 0) _releerPronto();
  }

  Future<void> _alVolverLaSenal() async {
    await _intentar(_subir);
    _releerPronto();
    await _prepararAgenda();
  }

  /// Como mucho una vez por minuto: con señal muy lenta cada lectura agota la
  /// espera y luego llega, y releer todo cada vez no pararía nunca.
  void _releerPronto() {
    if (!_ref.mounted || _relectura != null) return;
    final ultima = _ultimaRelectura;
    final falta = ultima == null
        ? Duration.zero
        : _entreRelecturas - DateTime.now().difference(ultima);
    if (falta <= Duration.zero) return _releer();
    _relectura = Timer(falta, () {
      _relectura = null;
      if (_ref.mounted) _releer();
    });
  }

  Future<void> _borrarCopia() async {
    await _ref.read(copiaLocalProvider).borrarTodo();
    if (_ref.mounted) _ref.invalidate(descargaProvider);
    await ColaLocal.borrarSubidos(
      await _ref.read(sharedPreferencesProvider.future),
    );
  }

  /// Lo que esté en pantalla venía de la copia: se pide de nuevo.
  void _releer() {
    _ultimaRelectura = DateTime.now();
    _ref.invalidate(miPlanProvider);
    _ref.invalidate(mascotaProvider);
    _ref.invalidate(consultasProvider);
    _ref.invalidate(pesosProvider);
    _ref.invalidate(carneProvider);
    _ref.invalidate(clienteProvider);
    _ref.invalidate(mascotasDeClienteProvider);
    _ref.invalidate(citaProvider);
    _ref.invalidate(agendaSemanaProvider);
    if (_ref.exists(mascotasProvider)) {
      unawaited(_ref.read(mascotasProvider.notifier).refrescar());
    }
    if (_ref.exists(clientesProvider)) {
      unawaited(_ref.read(clientesProvider.notifier).refrescar());
    }
    _ref.read(inicioRevisionProvider.notifier).incrementar();
  }

  /// Sin que el veterinario haga nada, lo de sus citas cercanas queda en el
  /// celular. En web no: la copia se pierde al recargar.
  Future<void> _prepararAgenda() async {
    if (kIsWeb || _preparando || _ref.read(conexionProvider).sinSenal) return;
    final ahora = DateTime.now();
    final ultima = _ultimaDescarga;
    if (ultima != null && ahora.difference(ultima) < _vigenciaAgenda) return;
    _preparando = true;
    await _intentar(() async {
      final completa = await _ref
          .read(descargaProvider.notifier)
          .descargar(todo: false);
      if (completa) _ultimaDescarga = ahora;
    });
    _preparando = false;
  }

  /// Trabajo de fondo: si falla se reintenta en la siguiente ocasión, y lo
  /// pendiente sigue a la vista en "Trabajo sin conexión".
  Future<void> _intentar(Future<void> Function() accion) async {
    try {
      await accion();
    } catch (e, s) {
      debugPrint('Sincronización sin conexión: $e\n$s');
    }
  }
}

final sincronizacionOfflineProvider = Provider<SincronizacionOffline>(
  SincronizacionOffline.new,
);
