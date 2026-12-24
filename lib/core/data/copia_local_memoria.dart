import 'copia_local.dart';

class CopiaLocalPlataforma implements CopiaLocal {
  final _datos = <String, String>{};

  @override
  Future<String?> leer(String clave) async => _datos[clave];

  @override
  Future<void> guardar(String clave, String valor) async =>
      _datos[clave] = valor;

  @override
  Future<void> borrarTodo() async => _datos.clear();
}
