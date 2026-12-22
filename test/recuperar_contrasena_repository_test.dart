import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:vetapp/features/auth/domain/auth_failure.dart';
import 'package:vetapp/features/auth/presentation/providers/auth_providers.dart';

import 'helpers/fake_gotrue.dart';

const _correo = 'ana@vetapp.co';

Matcher _falla(String mensaje) =>
    throwsA(isA<AuthFailure>().having((f) => f.message, 'message', mensaje));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeGotrue servidor;
  late SupabaseAuthRepository repo;

  setUp(() {
    servidor = FakeGotrue();
    repo = SupabaseAuthRepository(servidor.cliente);
  });

  Future<void> cambiar({
    String codigo = '123456',
    String password = 'nueva-clave',
  }) => repo.cambiarContrasenaConCodigo(
    email: ' $_correo ',
    codigo: codigo,
    password: password,
  );

  group('cambiarContrasenaConCodigo', () {
    test('verifica, cambia la clave y no deja la sesión del código', () async {
      await cambiar();
      expect(servidor.clave, 'nueva-clave');
      expect(repo.currentSession, isNull);
      expect(servidor.peticiones, [
        'POST /verify',
        'PUT /user',
        'POST /logout',
      ]);
    });

    test('código malo: mensaje claro y sin sesión', () async {
      await expectLater(
        cambiar(codigo: '000000'),
        _falla('El código no es válido o ya venció. Revísalo o pide otro.'),
      );
      expect(repo.codigoVerificado, isFalse);
      expect(repo.recuperando, isFalse);
      expect(servidor.veces('PUT /user'), 0);
    });

    test(
      'si updateUser falla, reintenta con la sesión y sin gastar otro código',
      () async {
        servidor
          ..fallar(
            '/user',
            FakeGotrue.error(
              422,
              'same_password',
              'New password should be different from the old password.',
            ),
          )
          ..fallar('/user', http.ClientException('Failed host lookup'));
        await expectLater(
          cambiar(password: 'vieja-clave'),
          _falla('Elige una contraseña distinta de la anterior.'),
        );
        expect(repo.codigoVerificado, isTrue);
        await expectLater(
          cambiar(),
          _falla('Sin conexión. Inténtalo de nuevo cuando tengas señal.'),
        );
        expect(repo.codigoVerificado, isTrue);

        await cambiar();
        expect(servidor.clave, 'nueva-clave');
        expect(servidor.veces('POST /verify'), 1);
        expect(repo.currentSession, isNull);
      },
    );

    test('sesión vencida al cambiar: la descarta y pide otro código', () async {
      servidor.fallar(
        '/user',
        FakeGotrue.error(403, 'session_not_found', 'Session not found'),
      );
      await expectLater(
        cambiar(),
        _falla('La verificación venció. Pide un código nuevo.'),
      );
      expect(repo.codigoVerificado, isFalse);
      expect(repo.currentSession, isNull);
    });

    test('abandonar con la verificación en vuelo no deja sesión', () async {
      final pausa = Completer<void>();
      servidor.esperas['/verify'] = pausa.future;
      final intento = expectLater(cambiar(), throwsA(isA<AuthFailure>()));
      await repo.cancelarRecuperacion();
      pausa.complete();
      await intento;
      expect(repo.currentSession, isNull);
      expect(servidor.veces('PUT /user'), 0);
    });

    test('cancelar cierra la sesión aunque no haya red', () async {
      servidor
        ..fallar('/user', http.ClientException('sin red'))
        ..fallar('/logout', http.ClientException('sin red'));
      await expectLater(cambiar(), throwsA(isA<AuthFailure>()));
      await repo.cancelarRecuperacion();
      expect(repo.currentSession, isNull);
    });

    test('cancelar no toca una sesión iniciada con contraseña', () async {
      await repo.signIn(email: _correo, password: 'vieja-clave');
      await repo.cancelarRecuperacion();
      expect(repo.currentSession, isNotNull);
    });
  });

  group('AuthProfileNotifier', () {
    ProviderContainer contenedor() {
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('sesión de recuperación guardada (app cerrada a medias): la cierra '
        'y no entrega perfil', () async {
      await servidor.cliente.auth.setInitialSession(
        jsonEncode(FakeGotrue.sesionJson('otp')),
      );
      expect(repo.codigoVerificado, isTrue);

      final c = contenedor();
      expect(await c.read(authProfileProvider.future), isNull);
      expect(repo.currentSession, isNull);
      expect(servidor.veces('POST /logout'), 1);
      expect(servidor.veces('GET /perfiles'), 0);
    });

    test('control: sesión de contraseña guardada sí entrega perfil', () async {
      await servidor.cliente.auth.setInitialSession(
        jsonEncode(FakeGotrue.sesionJson('password')),
      );
      final perfil = await contenedor().read(authProfileProvider.future);
      expect(perfil?.nombre, 'Ana Ramírez');
      expect(repo.currentSession, isNotNull);
    });

    test('un token que no se puede leer cuenta como sesión normal', () async {
      final sesion = FakeGotrue.sesionJson('password')
        ..['access_token'] = 'token-opaco';
      await servidor.cliente.auth.setInitialSession(jsonEncode(sesion));
      expect(repo.codigoVerificado, isFalse);
    });

    test('con el cambio en curso no entrega perfil ni cierra la sesión '
        '(p. ej. al volver a la app)', () async {
      servidor.fallar('/user', http.ClientException('sin red'));
      final c = contenedor();
      await c.read(authProfileProvider.future);
      await expectLater(cambiar(), throwsA(isA<AuthFailure>()));

      c.invalidate(authProfileProvider);
      expect(await c.read(authProfileProvider.future), isNull);
      expect(repo.codigoVerificado, isTrue);
      expect(servidor.veces('POST /logout'), 0);
    });
  });

  group('resetPassword', () {
    test('la espera del servidor llega con sus segundos y marca que ya hay un '
        'código', () async {
      servidor.fallar(
        '/recover',
        FakeGotrue.error(
          429,
          'over_email_send_rate_limit',
          'For security purposes, you can only request this after 57 seconds.',
        ),
      );
      await expectLater(
        repo.resetPassword(_correo),
        throwsA(
          isA<AuthFailure>()
              .having(
                (f) => f.message,
                'message',
                'Espera 57 segundos antes de pedir otro correo.',
              )
              .having((f) => f.codigoReciente, 'codigoReciente', isTrue),
        ),
      );
    });

    test('límite de correos del proyecto: no hay código en camino', () async {
      servidor.fallar(
        '/recover',
        FakeGotrue.error(
          429,
          'over_email_send_rate_limit',
          'email rate limit exceeded',
        ),
      );
      await expectLater(
        repo.resetPassword(_correo),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.codigoReciente,
            'codigoReciente',
            isFalse,
          ),
        ),
      );
    });
  });

  group('mensajeErrorAuth', () {
    final casos = <(AuthException, String)>[
      (
        const AuthException(
          'Token has expired or is invalid',
          statusCode: '403',
          code: 'otp_expired',
        ),
        'El código no es válido o ya venció. Revísalo o pide otro.',
      ),
      (
        const AuthException(
          'Request rate limit reached',
          statusCode: '429',
          code: 'over_request_rate_limit',
        ),
        'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.',
      ),
      (
        const AuthException(
          'email rate limit exceeded',
          statusCode: '429',
          code: 'over_email_send_rate_limit',
        ),
        'Se alcanzó el límite de correos por ahora. Intenta de nuevo en unos '
            'minutos.',
      ),
      (
        AuthWeakPasswordException(
          message: 'Password should be at least 8 characters.',
          statusCode: '422',
          reasons: const ['length'],
        ),
        'La contraseña debe tener al menos 8 caracteres.',
      ),
      (
        AuthWeakPasswordException(
          message: 'Password should contain at least one character of each: x.',
          statusCode: '422',
          reasons: const ['characters'],
        ),
        'Combina mayúsculas, minúsculas, números y símbolos en la contraseña.',
      ),
      (
        AuthWeakPasswordException(
          message: 'Password is known to be weak and easy to guess.',
          statusCode: '422',
          reasons: const ['pwned'],
        ),
        'Esa contraseña es fácil de adivinar. Elige otra.',
      ),
      (
        const AuthException('Password cannot be longer than 72 characters'),
        'La contraseña puede tener máximo 72 caracteres.',
      ),
      (
        AuthSessionMissingException(),
        'La verificación venció. Pide un código nuevo.',
      ),
      (
        AuthRetryableFetchException(message: 'ClientException: email password'),
        'Sin conexión. Inténtalo de nuevo cuando tengas señal.',
      ),
      (
        AuthRetryableFetchException(
          message: 'Error sending recovery email',
          statusCode: '500',
        ),
        'No fue posible completar la solicitud. Intenta de nuevo.',
      ),
      (
        const AuthException(
          'Email address cannot be used as it is not authorized',
          statusCode: '400',
          code: 'email_address_not_authorized',
        ),
        'No fue posible completar la solicitud. Intenta de nuevo.',
      ),
    ];
    for (final (error, mensaje) in casos) {
      test('${error.code ?? error.runtimeType} -> $mensaje', () {
        expect(mensajeErrorAuth(error), mensaje);
      });
    }

    test('el 500 del registro con código sigue diciendo que no es válido', () {
      expect(
        mensajeErrorAuth(
          AuthRetryableFetchException(
            message: '{"msg":"Database error saving new user"}',
            statusCode: '500',
          ),
          conCodigo: true,
        ),
        startsWith('Ese código no es válido'),
      );
    });
  });
}
