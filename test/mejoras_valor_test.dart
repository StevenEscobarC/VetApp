import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/features/billing/data/services/cobro_pdf_service.dart';
import 'package:vetapp/features/billing/domain/entities/cobro.dart';
import 'package:vetapp/features/billing/domain/whatsapp_cobro.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/patients/domain/entities/mascota.dart';

import 'helpers/fake_cobros.dart';

void main() {
  const clinica = ClinicaCobroPdf(nombre: 'Sol', comoPagar: 'Llave de prueba');
  bool dice(EstadoCobro e, {TipoCobro tipo = TipoCobro.cuentaCobro}) =>
      CobroPdfService.textosPdf(
        cobroDePrueba(estado: e, tipo: tipo),
        clinica,
      ).contains('Cómo pagar: Llave de prueba');

  test('cómo pagar sale solo en la cuenta de cobro pendiente', () {
    expect(dice(EstadoCobro.pendiente), isTrue);
    expect(dice(EstadoCobro.pagada), isFalse);
    expect(dice(EstadoCobro.anulada), isFalse);
    expect(dice(EstadoCobro.pendiente, tipo: TipoCobro.cotizacion), isFalse);
  });

  test('el mensaje de WhatsApp lo incluye solo si falta pagar', () {
    String m({bool pagada = false, String? como = ' Llave de prueba '}) =>
        mensajeCobroWhatsApp(
          cliente: 'Rita',
          numero: 'CC-0001',
          totalCop: 1000,
          clinica: 'Sol',
          veterinario: '',
          esCotizacion: false,
          pagada: pagada,
          comoPagar: como,
        );
    expect(m(), contains('. Cómo pagar: Llave de prueba. Quedamos'));
    expect(m(pagada: true), isNot(contains('Cómo pagar')));
    expect(m(como: ' '), isNot(contains('Cómo pagar')));
  });

  test('la edad de una mascota fallecida se detiene ese día', () {
    final m = Mascota(
      id: 'm',
      duenoId: 'c',
      clinicaId: 'k',
      nombre: 'x',
      especie: Especie.perro,
      fechaNacimiento: DateTime(2010, 5, 1),
      fallecidaEn: DateTime(2020, 4, 30),
    );
    expect(m.edadEnAnios, 9);
  });

  test('el dueño recibe la fecha de fallecimiento', () {
    final j = {'id': 'm', 'nombre': 'x', 'especie': 'perro'};
    expect(MascotaCliente.desdeJson(j).fallecidaEn, isNull);
    expect(
      MascotaCliente.desdeJson({
        ...j,
        'fallecida_en': '2026-12-01',
      }).fallecidaEn,
      DateTime(2026, 12),
    );
  });
}
