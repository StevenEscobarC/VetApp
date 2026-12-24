import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vetapp/features/auth/domain/auth_failure.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';

import 'helpers/fake_auth.dart';
import 'helpers/fake_auth_repository.dart';

ProviderContainer _container(FakeAuthRepository repo) {
  final container = ProviderContainer(
    retry: (retryCount, error) => null,
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

/// Invalida el perfil y espera a que la relectura termine (con o sin error).
Future<void> _releer(ProviderContainer container) async {
  container.invalidate(authProfileProvider);
  try {
    await container.read(authProfileProvider.future);
  } catch (_) {}
}

void main() {
  // AppLifecycleListener dentro del notifier necesita el binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthProfileNotifier sin conexión (F6)', () {
    for (final (nombre, error) in <(String, Object)>[
      ('SocketException', const SocketException('sin red')),
      ('http.ClientException', http.ClientException('sin red')),
      ('HandshakeException', const HandshakeException('portal cautivo')),
    ]) {
      test('refresco con $nombre conserva sesión y perfil', () async {
        final repo = FakeAuthRepository();
        final container = _container(repo);
        expect(await container.read(authProfileProvider.future), vetProfile);

        repo.errorPerfil = error;
        await _releer(container);

        final state = container.read(authProfileProvider);
        expect(state.hasError, isTrue);
        expect(state.value, vetProfile);
        expect(repo.signOutLlamadas, 0);
        expect(repo.lecturasPerfil, 2);
      });
    }

    test('control: AuthFailure cierra sesión una vez y deja null', () async {
      final repo = FakeAuthRepository();
      final container = _container(repo);
      expect(await container.read(authProfileProvider.future), vetProfile);

      repo.errorPerfil = const AuthFailure(
        'No encontramos tu perfil. Intenta de nuevo.',
      );
      await _releer(container);

      expect(repo.signOutLlamadas, 1);
      expect(container.read(authProfileProvider).value, isNull);
    });

    test('control: sin sesión devuelve null sin leer el perfil', () async {
      final repo = FakeAuthRepository()..sesion = null;
      final container = _container(repo);
      expect(await container.read(authProfileProvider.future), isNull);
      expect(repo.lecturasPerfil, 0);
    });

    testWidgets('al reanudar sin red conserva sesión y perfil', (tester) async {
      final repo = FakeAuthRepository();
      await tester.pumpWidget(
        ProviderScope(
          retry: (retryCount, error) => null,
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                final p = ref.watch(authProfileProvider);
                return Text(p.value?.nombre ?? 'sin perfil');
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ana Ramírez'), findsOneWidget);
      final lecturas = repo.lecturasPerfil;

      repo.errorPerfil = const SocketException('sin red');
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
      await tester.pumpAndSettle();

      expect(repo.lecturasPerfil, greaterThan(lecturas));
      expect(repo.signOutLlamadas, 0);
      expect(find.text('Ana Ramírez'), findsOneWidget);
    });
  });
}
