import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/data/al_reanudar.dart';

/// Observador registrado antes que el del provider: invalida el provider en
/// el mismo reparto del regreso a primer plano, como hace Inicio.
class _Invalidador with WidgetsBindingObserver {
  _Invalidador(this._accion);

  final VoidCallback _accion;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _accion();
  }
}

Future<void> _reanudar(WidgetTester tester) async {
  for (final estado in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(estado);
    await tester.pump();
  }
}

void main() {
  testWidgets('llama al volver a primer plano y nunca después de quitarse', (
    tester,
  ) async {
    var llamadas = 0;
    final observador = AlReanudar(() => llamadas++);

    await _reanudar(tester);
    expect(llamadas, 1);

    observador.quitar();
    await _reanudar(tester);
    expect(llamadas, 1);
  });

  testWidgets('solo reacciona a resumed', (tester) async {
    var llamadas = 0;
    final observador = AlReanudar(() => llamadas++);
    addTearDown(observador.quitar);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(llamadas, 0);
  });

  testWidgets('invalidar el provider dueño en el mismo reparto no falla y '
      'llama a lo sumo una vez', (tester) async {
    var lecturas = 0;
    var llamadas = 0;
    final provider = Provider.autoDispose<int>((ref) {
      AlReanudar.enRef(ref, () {
        llamadas++;
        ref.invalidateSelf();
      });
      return ++lecturas;
    });

    final container = ProviderContainer();
    final sub = container.listen(provider, (_, _) {});

    final invalidador = _Invalidador(() => container.invalidate(provider));
    tester.binding.addObserver(invalidador);
    addTearDown(() => tester.binding.removeObserver(invalidador));

    // Reconstruido después del invalidador: su observador queda detrás en la
    // lista que el binding recorre (el caso de 08-17).
    container.invalidate(provider);
    expect(container.read(provider), 2);

    await _reanudar(tester);

    expect(tester.takeException(), isNull);
    expect(llamadas, lessThanOrEqualTo(1));
    expect(container.read(provider), greaterThan(2));

    // Cierra dentro del test: Riverpod agenda su limpieza con un timer.
    sub.close();
    container.dispose();
    await tester.pump();
  });

  testWidgets('enRef se quita al desechar el provider', (tester) async {
    var llamadas = 0;
    final provider = Provider.autoDispose<int>((ref) {
      AlReanudar.enRef(ref, () => llamadas++);
      return 0;
    });
    final container = ProviderContainer();
    final sub = container.listen(provider, (_, _) {});
    sub.close();
    container.dispose();

    await _reanudar(tester);
    expect(llamadas, 0);
  });
}
