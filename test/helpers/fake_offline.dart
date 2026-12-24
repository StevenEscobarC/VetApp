import 'package:vetapp/core/data/copia_local.dart';
import 'package:vetapp/features/offline/data/envio_pendientes.dart';
import 'package:vetapp/features/offline/domain/registro_pendiente.dart';

class FakeCopiaLocal implements CopiaLocal {
  final datos = <String, String>{};
  Object? errorAlGuardar;

  @override
  Future<String?> leer(String clave) async => datos[clave];

  @override
  Future<void> guardar(String clave, String valor) async {
    if (errorAlGuardar != null) throw errorAlGuardar!;
    datos[clave] = valor;
  }

  @override
  Future<void> borrarTodo() async => datos.clear();
}

/// Responde [respuestas] en orden y después siempre [Subido].
class FakeEnvio implements EnvioPendientes {
  FakeEnvio([List<ResultadoEnvio> respuestas = const []])
    : respuestas = List.of(respuestas);

  @override
  String? Function() get usuarioActual =>
      () => 'vet-1';

  final List<ResultadoEnvio> respuestas;
  final enviados = <RegistroPendiente>[];

  /// Se espera antes de responder.
  Future<void>? espera;

  @override
  Future<ResultadoEnvio> enviar(RegistroPendiente r, String usuarioId) async {
    enviados.add(r);
    await espera;
    return respuestas.isEmpty ? const Subido() : respuestas.removeAt(0);
  }
}
