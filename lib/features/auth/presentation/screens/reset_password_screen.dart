import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../data/repositories/supabase_auth_repository.dart';
import '../../domain/auth_failure.dart';
import '../../domain/reglas_contrasena.dart';
import '../providers/auth_providers.dart';
import 'auth_scaffold.dart';

enum _Paso { correo, codigo, listo }

/// Largo del código de Supabase Auth: configurable en el panel de 6 a 10.
const _minCodigo = 6;
const _maxCodigo = 10;

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _email = TextEditingController();
  final _codigo = TextEditingController();
  final _password = TextEditingController();
  final _repetir = TextEditingController();

  /// Guardado desde el inicio porque [dispose] ya no puede usar `ref`.
  late final SupabaseAuthRepository _repo;

  _Paso _paso = _Paso.correo;
  bool _verificado = false;
  bool _loading = false;
  bool _reenviando = false;
  String? _error;
  String? _success;

  bool get _ocupado => _loading || _reenviando;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(authRepositoryProvider);
  }

  @override
  void dispose() {
    // Salir a medias no puede dejar abierta la sesión del código.
    unawaited(_repo.cancelarRecuperacion());
    _email.dispose();
    _codigo.dispose();
    _password.dispose();
    _repetir.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Ingresa tu correo.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    String? error;
    try {
      await _repo.resetPassword(_email.text);
    } on AuthFailure catch (e) {
      // La espera por cuenta solo la da un correo que existe y al que se le
      // acaba de mandar un código: se sigue igual, sin delatar la cuenta.
      if (!e.codigoReciente) error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = error;
      if (error == null) _paso = _Paso.codigo;
    });
  }

  Future<void> _reenviar() async {
    setState(() {
      _reenviando = true;
      _error = null;
      _success = null;
    });
    String? error;
    try {
      await _repo.resetPassword(_email.text);
    } on AuthFailure catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _reenviando = false;
      _error = error;
      if (error == null) {
        _codigo.clear();
        _success = 'Listo. Usa el código del correo más reciente.';
      }
    });
  }

  String? _errorDeFormulario() {
    if (!_verificado && _codigo.text.length < _minCodigo) {
      return 'Escribe el código completo del correo.';
    }
    if (!contrasenaValida(_password.text)) {
      return 'La contraseña debe tener al menos $kMinContrasena caracteres.';
    }
    if (_password.text != _repetir.text) return 'Las contraseñas no coinciden.';
    return null;
  }

  Future<void> _guardar() async {
    final invalido = _errorDeFormulario();
    setState(() {
      _error = invalido;
      _success = null;
      _loading = invalido == null;
    });
    if (invalido != null) return;
    try {
      await _repo.cambiarContrasenaConCodigo(
        email: _email.text,
        codigo: _codigo.text,
        password: _password.text,
      );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
        _verificado = _repo.codigoVerificado;
      });
      return;
    }
    if (!mounted) return;
    try {
      // Con sesión de contraseña el router lleva a la pantalla de su rol.
      await _repo.signIn(email: _email.text, password: _password.text);
    } on AuthFailure {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _paso = _Paso.listo;
      });
    }
  }

  void _otroCorreo() {
    unawaited(_repo.cancelarRecuperacion());
    _codigo.clear();
    _password.clear();
    _repetir.clear();
    setState(() {
      _paso = _Paso.correo;
      _verificado = false;
      _error = null;
      _success = null;
    });
  }

  @override
  Widget build(BuildContext context) => switch (_paso) {
    _Paso.correo => _pasoCorreo(),
    _Paso.codigo => _pasoCodigo(context),
    _Paso.listo => AuthScaffold(
      title: 'Contraseña cambiada',
      subtitle: 'Ya puedes iniciar sesión con tu contraseña nueva.',
      children: [
        AppButton(
          label: 'Iniciar sesión',
          onPressed: () => context.go('/login'),
        ),
      ],
    ),
  };

  Widget _pasoCorreo() => AuthScaffold(
    title: 'Recuperar contraseña',
    subtitle: 'Te enviaremos un código a tu correo.',
    error: _error,
    children: [
      AppTextField(
        key: const ValueKey('correo'),
        label: 'Correo electrónico',
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
      ),
      const SizedBox(height: AppSpacing.md),
      AppButton(
        label: 'Enviar código',
        onPressed: _enviar,
        isLoading: _loading,
      ),
    ],
  );

  Widget _pasoCodigo(BuildContext context) => AuthScaffold(
    title: 'Crea tu contraseña nueva',
    subtitle: _verificado
        ? 'Tu código ya quedó verificado. Elige una contraseña nueva.'
        : 'Si hay una cuenta con ${_email.text.trim()}, te llegará un código. '
              'Revisa también el correo no deseado.',
    success: _success,
    children: [
      if (!_verificado) ...[
        AppTextField(
          key: const ValueKey('codigo'),
          label: 'Código del correo',
          controller: _codigo,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_maxCodigo),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      AppTextField(
        key: const ValueKey('nueva'),
        label: 'Contraseña nueva',
        controller: _password,
        obscureText: true,
        hintText: 'Mínimo $kMinContrasena caracteres',
        autofillHints: const [AutofillHints.newPassword],
      ),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        key: const ValueKey('repetir'),
        label: 'Repite la contraseña',
        controller: _repetir,
        obscureText: true,
        autofillHints: const [AutofillHints.newPassword],
      ),
      const SizedBox(height: AppSpacing.lg),
      // Junto al botón y no arriba: con el teclado o letra grande, el inicio
      // de la pantalla queda fuera de la vista.
      if (_error != null) ...[
        Semantics(
          liveRegion: true,
          child: Text(
            _error!,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      AppButton(
        label: 'Guardar contraseña',
        onPressed: _ocupado ? null : _guardar,
        isLoading: _loading,
      ),
      const SizedBox(height: AppSpacing.sm),
      if (!_verificado)
        AppButton(
          label: 'Reenviar código',
          variant: AppButtonVariant.text,
          onPressed: _ocupado ? null : _reenviar,
          isLoading: _reenviando,
        ),
      AppButton(
        label: 'Usar otro correo',
        variant: AppButtonVariant.text,
        onPressed: _ocupado ? null : _otroCorreo,
      ),
    ],
  );
}
