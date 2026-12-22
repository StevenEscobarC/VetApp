import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vetapp/features/auth/data/repositories/supabase_auth_repository.dart';

import 'fake_auth.dart';

/// Sesión falsa (sin red, sin tokens reales) para el [FakeAuthRepository].
Session sesionFalsa() => Session(
  accessToken: 'token-falso',
  tokenType: 'bearer',
  user: const User(
    id: 'vet-1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

/// Repositorio de auth en memoria para ejercitar el [AuthProfileNotifier]
/// real (QA F6): la lectura del perfil devuelve [perfil] o lanza
/// [errorPerfil], y cuenta lecturas y cierres de sesión.
class FakeAuthRepository implements SupabaseAuthRepository {
  FakeAuthRepository({
    Session? sesion,
    this.perfil = vetProfile,
    this.errorPerfil,
  }) : sesion = sesion ?? sesionFalsa();

  Session? sesion;
  AuthProfile perfil;
  Object? errorPerfil;
  int lecturasPerfil = 0;
  int signOutLlamadas = 0;

  final eventos = StreamController<AuthState>.broadcast();

  @override
  Stream<AuthState> get authStateChanges => eventos.stream;

  @override
  Session? get currentSession => sesion;

  @override
  Future<AuthProfile> profileForCurrentUser() async {
    lecturasPerfil++;
    final e = errorPerfil;
    if (e != null) throw e;
    return perfil;
  }

  @override
  Future<void> signOut() async {
    signOutLlamadas++;
    sesion = null;
  }

  @override
  Future<AuthProfile> signIn({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> signUp({
    required String email,
    required String password,
    required String nombre,
    required String telefono,
    required String rol,
    String? clinicaNombre,
    String? ciudad,
    String? direccion,
    String? clinicaTelefono,
    String? codigoInvitacion,
  }) => throw UnimplementedError();

  @override
  Future<void> resetPassword(String email) => throw UnimplementedError();

  @override
  bool codigoVerificado = false;

  @override
  bool recuperando = false;

  @override
  Future<void> cambiarContrasenaConCodigo({
    required String email,
    required String codigo,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelarRecuperacion() async {}
}
