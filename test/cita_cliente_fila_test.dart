import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/utils/formato_hora.dart';
import 'package:vetapp/core/utils/zona_bogota.dart';
import 'package:vetapp/features/client_portal/domain/mis_mascotas.dart';
import 'package:vetapp/features/client_portal/presentation/widgets/cita_cliente_fila.dart';

final _hoy = diaBogota(DateTime.utc(2026, 12, 2, 15));

/// Mañana 10:30 de Bogotá: no coincide con el marcador 09:00/14:00 de una
/// solicitud, así se nota si la fila muestra la hora real de la clínica.
final _manana = deBogota(2026, 12, 3, 10, 30);

String get _dia => encabezadoDia(diaBogota(_manana), _hoy);
String get _conHora => '$_dia · ${hora12(aBogota(_manana))}';
String get _conFranja => '$_dia · Mañana';

CitaCliente _cita({
  required String estado,
  bool esSolicitud = true,
  bool rechazada = false,
  bool vencida = false,
  String? motivoRechazo,
}) => CitaCliente(
  id: 'c',
  fechaHora: _manana,
  estado: estado,
  franjaPreferida: 'manana',
  motivo: 'Control',
  motivoRechazo: motivoRechazo,
  esSolicitud: esSolicitud,
  rechazada: rechazada,
  vencida: vencida,
  nombresMascotas: const ['Luna'],
);

const _lineaVencida =
    'Vencida sin respuesta. Si aún la necesitas, pide otra cita.';

/// [oscuro] elige el tema dentro del test: `AppTheme` carga fuentes y no
/// puede crearse antes de que exista el binding.
Future<void> _pump(WidgetTester tester, CitaCliente cita, bool oscuro) =>
    tester.pumpWidget(
      MaterialApp(
        theme: oscuro ? AppTheme.dark : AppTheme.light,
        home: Scaffold(
          body: CitaClienteFila(cita: cita, hoy: _hoy),
        ),
      ),
    );

void main() {
  for (final tema in [false, true]) {
    group('CitaClienteFila (tema ${tema ? 'oscuro' : 'claro'})', () {
      testWidgets('solicitud aceptada muestra la hora confirmada (CR-02)', (
        tester,
      ) async {
        await _pump(tester, _cita(estado: 'confirmada'), tema);
        expect(find.text(_conHora), findsOneWidget);
        expect(find.textContaining(RegExp(r' · Mañana$')), findsNothing);
        expect(find.text('Confirmada'), findsOneWidget);
        expect(find.textContaining('Motivo:'), findsNothing);
      });

      testWidgets('solicitud aceptada pendiente muestra la hora', (
        tester,
      ) async {
        await _pump(tester, _cita(estado: 'pendiente'), tema);
        expect(find.text(_conHora), findsOneWidget);
        expect(find.textContaining(RegExp(r' · Mañana$')), findsNothing);
        expect(find.text('Pendiente'), findsOneWidget);
      });

      testWidgets('solicitada muestra la franja pedida', (tester) async {
        await _pump(tester, _cita(estado: 'solicitada'), tema);
        expect(find.text(_conFranja), findsOneWidget);
        expect(find.text(_conHora), findsNothing);
        expect(find.text('Solicitada'), findsOneWidget);
        expect(find.text(_lineaVencida), findsNothing);
      });

      testWidgets('vencida: franja, chip Vencida y la línea sin respuesta '
          '(09-24)', (tester) async {
        await _pump(tester, _cita(estado: 'solicitada', vencida: true), tema);
        expect(find.text(_conFranja), findsOneWidget);
        expect(find.text('Vencida'), findsOneWidget);
        expect(find.byIcon(Icons.hourglass_disabled), findsOneWidget);
        expect(find.text(_lineaVencida), findsOneWidget);
        expect(find.text('Solicitada'), findsNothing);
      });

      testWidgets('rechazada gana sobre vencida (09-24)', (tester) async {
        await _pump(
          tester,
          _cita(
            estado: 'cancelada',
            rechazada: true,
            vencida: true,
            motivoRechazo: 'Sin agenda',
          ),
          tema,
        );
        expect(find.text('No aceptada'), findsOneWidget);
        expect(find.text('Motivo: Sin agenda'), findsOneWidget);
        expect(find.text('Vencida'), findsNothing);
        expect(find.text(_lineaVencida), findsNothing);
      });

      testWidgets('rechazada muestra la franja, No aceptada y el motivo', (
        tester,
      ) async {
        await _pump(
          tester,
          _cita(
            estado: 'cancelada',
            rechazada: true,
            motivoRechazo: 'Sin agenda',
          ),
          tema,
        );
        expect(find.text(_conFranja), findsOneWidget);
        expect(find.text('No aceptada'), findsOneWidget);
        expect(find.text('Motivo: Sin agenda'), findsOneWidget);
      });

      testWidgets(
        'aceptada y luego cancelada: hora, Cancelada y sin motivo (WR-02)',
        (tester) async {
          await _pump(
            tester,
            _cita(
              estado: 'cancelada',
              rechazada: false,
              motivoRechazo: 'Sin agenda',
            ),
            tema,
          );
          expect(find.text(_conHora), findsOneWidget);
          expect(find.textContaining(RegExp(r' · Mañana$')), findsNothing);
          expect(find.text('Cancelada'), findsOneWidget);
          expect(find.text('No aceptada'), findsNothing);
          expect(find.textContaining('Motivo:'), findsNothing);
        },
      );
    });
  }
}
