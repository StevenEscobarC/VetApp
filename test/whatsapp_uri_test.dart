import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/utils/whatsapp_uri.dart';

void main() {
  group('uriWhatsApp', () {
    test('codifica con %20 y caracteres especiales', () {
      const mensaje = 'Hola María ¿SÍ? — # &';
      final u = uriWhatsApp('573001234567', mensaje).toString();
      expect(u, startsWith('https://wa.me/573001234567?text='));
      expect(u, isNot(contains('+')));
      expect(u, contains('%20'));
      for (final s in ['%C2%BF', 'S%C3%8D', '%E2%80%94', '%23', '%26']) {
        expect(u, contains(s));
      }
      final texto = u.substring(u.indexOf('?text=') + '?text='.length);
      expect(Uri.decodeComponent(texto), mensaje);
    });

    test('el salto de línea se codifica como %0A', () {
      final u = uriWhatsApp('573001234567', 'Hola\nmundo').toString();
      expect(u, contains('Hola%0Amundo'));
    });
  });
}
