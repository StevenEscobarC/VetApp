import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/cliente_con_copia.dart';
import '../../../../core/data/supabase_client_provider.dart';
import '../../../appointments/presentation/providers/recordatorios_providers.dart'
    show sharedPreferencesProvider;
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/cola_local.dart';
import '../../data/envio_pendientes.dart';
import '../../domain/registro_pendiente.dart';

/// Si la última petición llegó al servidor (ver [EstadoConexion]).
class Conexion extends Notifier<EstadoConexion> {
  @override
  EstadoConexion build() {
    final estado = ref.watch(clienteConCopiaProvider).estado;
    void copiar() => state = estado.value;
    estado.addListener(copiar);
    ref.onDispose(() => estado.removeListener(copiar));
    return estado.value;
  }
}

final conexionProvider = NotifierProvider<Conexion, EstadoConexion>(
  Conexion.new,
);

final envioPendientesProvider = Provider<EnvioPendientes>(
  (ref) => EnvioPendientes(
    ref.watch(supabaseClientProvider),
    usuarioActual: () => ref.read(sesionClientProvider).auth.currentUser?.id,
  ),
);

/// Registros que esperan subir, de la cuenta con sesión iniciada.
///
/// Un registro solo sale del celular en dos casos: el servidor confirmó que lo
/// tiene, o el veterinario lo descartó.
class Pendientes extends AsyncNotifier<List<RegistroPendiente>> {
  ColaLocal? _cola;
  Future<int>? _subiendo;

  @override
  Future<List<RegistroPendiente>> build() async {
    _cola = null;
    final id = await ref.watch(authProfileProvider.selectAsync((p) => p?.id));
    if (id == null) return const [];
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    final cola = _cola = ColaLocal(prefs, id);
    return cola.leer();
  }

  Future<ColaLocal> _miCola() async {
    await future;
    return _cola ?? (throw StateError('Sin sesión iniciada.'));
  }

  /// Escribe [r] antes de enviarlo por primera vez, sin mostrarlo aún como
  /// pendiente: si Android cierra la app a mitad, sube al volver a abrirla.
  /// `null` si no se pudo escribir.
  Future<ColaLocal?> respaldar(RegistroPendiente r) async {
    try {
      final cola = await _miCola();
      await cola.guardar(r);
      return cola;
    } catch (e) {
      debugPrint('Respaldo en el celular: ${e.runtimeType}');
      return null;
    }
  }

  /// Vuelve a leer [cola] si sigue siendo la de la cuenta actual.
  void mostrar(ColaLocal cola) => _releer(cola);

  /// Los ya subidos de esta cuenta (ver [ColaLocal.subidos]).
  List<RegistroPendiente> get subidos => _cola?.subidos() ?? const [];

  /// El servidor ya los devolvió en una lectura.
  Future<void> olvidarSubidos(Iterable<String> ids) async {
    for (final id in ids) {
      await _cola?.olvidarSubido(id);
    }
  }

  void _releer(ColaLocal cola) {
    if (ref.mounted && identical(cola, _cola)) state = AsyncData(cola.leer());
  }

  /// Lanza si no se pudo escribir en el celular.
  Future<void> agregar(RegistroPendiente r) async {
    final cola = await _miCola();
    await cola.guardar(r);
    _releer(cola);
  }

  Future<void> descartar(String id) async {
    final cola = await _miCola();
    await cola.quitar(id);
    _releer(cola);
  }

  /// Vuelve a intentar uno que el servidor rechazó.
  Future<void> reintentar(RegistroPendiente r) async {
    await agregar(r.paraReintentar());
    await subir();
  }

  /// Sube lo que espera señal, en orden, y devuelve cuántos subió. Dos
  /// llamadas a la vez comparten la misma subida.
  Future<int> subir() =>
      _subiendo ??= _subir().whenComplete(() => _subiendo = null);

  Future<int> _subir() async {
    final cola = await _miCola();
    var subidos = 0;
    final saltados = <String>{};
    // Se relee en cada vuelta: puede haberse agregado uno durante la subida.
    while (true) {
      final r = cola
          .leer()
          .where((r) => !r.rechazado && !saltados.contains(r.id))
          .firstOrNull;
      // Otra cuenta entró a mitad: lo de esta espera a que vuelva.
      if (r == null || !identical(cola, _cola)) break;
      final resultado = await ref
          .read(envioPendientesProvider)
          .enviar(r, cola.usuarioId);
      if (resultado is Aplazado && resultado.sinServidor) break;
      switch (resultado) {
        case Subido():
          await cola.marcarSubido(r);
          subidos++;
        case Rechazado(:final mensaje, :final porFecha):
          // Descartado mientras subía: no se revive.
          if (cola.leer().any((x) => x.id == r.id)) {
            await cola.guardar(r.conError(mensaje, fecha: porFecha));
          }
        case Aplazado():
          saltados.add(r.id);
      }
      _releer(cola);
    }
    return subidos;
  }
}

final pendientesProvider =
    AsyncNotifierProvider<Pendientes, List<RegistroPendiente>>(Pendientes.new);
