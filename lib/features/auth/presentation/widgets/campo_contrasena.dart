import 'package:flutter/material.dart';

import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';

/// Contraseña que la persona ya tiene, con un botón para verla mientras la
/// escribe.
class CampoContrasena extends StatefulWidget {
  const CampoContrasena({
    super.key,
    required this.controller,
    this.enabled = true,
    this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  State<CampoContrasena> createState() => _CampoContrasenaState();
}

class _CampoContrasenaState extends State<CampoContrasena> {
  bool _oculta = true;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppTextField(
        label: 'Contraseña',
        controller: widget.controller,
        obscureText: _oculta,
        keyboardType: TextInputType.visiblePassword,
        autofillHints: const [AutofillHints.password],
        enabled: widget.enabled,
        onChanged: widget.onChanged,
      ),
      AppButton(
        label: _oculta ? 'Mostrar contraseña' : 'Ocultar contraseña',
        icon: _oculta
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined,
        variant: AppButtonVariant.text,
        expand: false,
        onPressed: () => setState(() => _oculta = !_oculta),
      ),
    ],
  );
}
