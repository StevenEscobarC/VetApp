import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vetapp/features/team/data/repositories/supabase_team_repository.dart';

/// Repositorio que responde [body] y guarda cada petición.
SupabaseTeamRepository _repoQueGuarda(
  List<http.BaseRequest> peticiones, {
  String body = '[]',
}) => SupabaseTeamRepository(
  SupabaseClient(
    'http://localhost:54321',
    'clave-de-prueba',
    httpClient: MockClient((r) async {
      peticiones.add(r);
      return http.Response(
        body,
        200,
        headers: {'content-type': 'application/json'},
        request: r,
      );
    }),
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  ),
);

void main() {
  group('contarCitasAbiertas', () {
    test('cuenta también las solicitudes, como retirar_miembro', () async {
      final peticiones = <http.BaseRequest>[];
      final n = await _repoQueGuarda(
        peticiones,
        body: '[{"id":"a"},{"id":"b"},{"id":"c"}]',
      ).contarCitasAbiertas('vet-1', DateTime.utc(2026, 12, 3, 14));
      expect(n, 3);
      final req = peticiones.single;
      expect(req.method, 'GET');
      expect(req.url.path, endsWith('/rest/v1/citas'));
      final q = req.url.queryParameters;
      expect(q['veterinario_id'], 'eq.vet-1');
      // postgrest-dart cita cada valor; PostgREST lo lee igual que sin comillas.
      expect(
        q['estado'],
        anyOf(
          'in.(solicitada,pendiente,confirmada)',
          'in.("solicitada","pendiente","confirmada")',
        ),
      );
      expect(q['fecha_hora'], 'gte.2026-12-03T14:00:00.000Z');
    });
  });

  test(
    'un código gastado no sale como vigente aunque su dueño se borre',
    () async {
      final peticiones = <http.BaseRequest>[];
      await _repoQueGuarda(peticiones).invitacionVigente('clinica-1');
      // Al borrar la cuenta que lo usó, el servidor vacía usada_por.
      expect(peticiones.single.url.queryParameters['usada_en'], 'is.null');
    },
  );
}
