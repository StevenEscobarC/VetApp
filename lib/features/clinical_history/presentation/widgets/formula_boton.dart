import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/buttons/app_button.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../clinic/domain/clinica.dart';
import '../../../clinic/presentation/providers/clinica_providers.dart';
import '../../../patients/domain/mascota_failure.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../data/services/formula_pdf_service.dart';
import '../../domain/consulta_failure.dart';
import '../../domain/entities/consulta.dart';
import '../providers/historia_clinica_pdf_providers.dart';

/// "Compartir fórmula": solo para quien atendió la consulta, porque la hoja
/// sale con su nombre y su matrícula. Para los demás no ocupa espacio.
class FormulaBoton extends ConsumerStatefulWidget {
  const FormulaBoton({super.key, required this.consulta});

  final Consulta consulta;

  @override
  ConsumerState<FormulaBoton> createState() => _FormulaBotonState();
}

class _FormulaBotonState extends ConsumerState<FormulaBoton> {
  bool _generando = false;

  Future<void> _compartir() async {
    final perfil = ref.read(authProfileProvider).value;
    if (_generando || perfil == null) return;
    final messenger = ScaffoldMessenger.of(context);
    void avisar(String texto) =>
        messenger.showSnackBar(SnackBar(content: Text(texto)));
    setState(() => _generando = true);
    try {
      final mascota = await ref.read(
        mascotaProvider(widget.consulta.mascotaId).future,
      );
      // Sin los datos de la clínica la fórmula sirve igual: va sin membrete.
      Clinica? clinica;
      try {
        clinica = await ref.read(miClinicaProvider.future);
      } catch (_) {}
      final bytes = await ref
          .read(formulaPdfServiceProvider)
          .generar(
            mascota: mascota,
            consulta: widget.consulta,
            clinica: clinica,
            veterinario: perfil.nombre,
            matricula: perfil.matricula,
          );
      await ref.read(compartirPdfProvider)(
        bytes: bytes,
        filename: FormulaPdfService.nombreArchivo(mascota.nombre),
      );
    } on ConsultaFailure catch (e) {
      avisar(e.message);
    } on MascotaFailure catch (e) {
      avisar(e.message);
    } finally {
      if (mounted) setState(() => _generando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(authProfileProvider).value?.id;
    if (yo == null || yo != widget.consulta.veterinarioId) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: AppButton(
        label: 'Compartir fórmula',
        icon: Icons.description_outlined,
        variant: AppButtonVariant.text,
        expand: false,
        isLoading: _generando,
        onPressed: _compartir,
      ),
    );
  }
}
