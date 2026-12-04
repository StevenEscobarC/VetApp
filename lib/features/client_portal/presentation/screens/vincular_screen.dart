import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../domain/vinculacion_failure.dart';
import '../providers/portal_cliente_providers.dart';

/// Largo exacto del código de vinculación (D-10).
const int _kLargoCodigo = 6;

/// Lado del círculo decorativo (precedente Fase 7/8).
const double _kCirculo = 64;

/// "Vincular con mi veterinario" (`/cliente/vincular`, DIR-06, UI-SPEC §7).
/// Nunca envía solo al llegar al 6.º dígito: cada intento fallido cuenta
/// para el límite de 5 por hora del servidor (T-09-02). Una sola llamada
/// por toque explícito; el texto de cada error ya viene del repositorio.
class VincularScreen extends ConsumerStatefulWidget {
  const VincularScreen({super.key});

  @override
  ConsumerState<VincularScreen> createState() => _VincularScreenState();
}

class _VincularScreenState extends ConsumerState<VincularScreen> {
  final _codigo = TextEditingController();
  final _foco = FocusNode();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _codigo.dispose();
    _foco.dispose();
    super.dispose();
  }

  bool get _completo => _codigo.text.length == _kLargoCodigo;

  void _cambio(String _) {
    setState(() => _error = null);
  }

  Future<void> _vincular() async {
    if (_guardando || !_completo) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final r = await ref.read(portalActionsProvider).vincular(_codigo.text);
      if (!mounted) return;
      context.pop();
      router.go('/cliente/mascotas');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Listo. Ya puedes ver tus mascotas de ${r.clinicaNombre}.',
            ),
          ),
        );
    } on VinculacionFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = e.message;
      });
      _foco.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const AppTopBar(title: 'Vincular con mi veterinario'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Center(
            child: ExcludeSemantics(
              child: Container(
                width: _kCirculo,
                height: _kCirculo,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ColoresTema.superficieSuave(context),
                ),
                child: Icon(
                  Icons.link,
                  size: AppSpacing.xl,
                  color: ColoresTema.textoTenue(context),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Pídele a tu veterinario el código de 6 dígitos que aparece en '
            'tu ficha de cliente. Vence en 24 horas.',
            textAlign: TextAlign.center,
            style: t.bodyLarge?.copyWith(
              color: ColoresTema.textoSecundario(context),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'Código de 6 dígitos',
            controller: _codigo,
            focusNode: _foco,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            autofocus: true,
            inputFormatters: const [_SoloDigitos(_kLargoCodigo)],
            autofillHints: const [AutofillHints.oneTimeCode],
            style: t.displaySmall,
            textInputAction: TextInputAction.done,
            onChanged: _cambio,
            onFieldSubmitted: (_) => _vincular(),
            errorText: _error,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Vincular',
            icon: Icons.link,
            isLoading: _guardando,
            onPressed: _completo ? _vincular : null,
          ),
        ],
      ),
    );
  }
}

/// Deja solo dígitos y corta en [largo]: "123 456" o "123-456" pegados
/// quedan "123456" antes del límite (UI-SPEC §7.1).
class _SoloDigitos extends TextInputFormatter {
  const _SoloDigitos(this.largo);

  final int largo;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digitos = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitos.length > largo) digitos = digitos.substring(0, largo);
    if (digitos == newValue.text) return newValue;
    return TextEditingValue(
      text: digitos,
      selection: TextSelection.collapsed(offset: digitos.length),
    );
  }
}
