import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../providers/offline_providers.dart';

const rutaSinConexion = '/mas/sin-conexion';

String textoPorSubir(int n) =>
    n == 1 ? '1 registro por subir' : '$n registros por subir';

/// Franja sobre la barra inferior: dice cuándo se están viendo datos guardados
/// y si falta subir algo. No ocupa espacio cuando no hay nada que decir.
class AvisoConexion extends ConsumerWidget {
  const AvisoConexion({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conexion = ref.watch(conexionProvider);
    final cola = ref.watch(pendientesProvider);
    final pendientes = cola.value ?? const [];
    final rechazados = pendientes.where((r) => r.rechazado).length;
    final esperan = pendientes.length - rechazados;
    final datosDe = conexion.datosDe;

    // Corto: con letra grande no debe comerse la pantalla. El detalle está en
    // "Trabajo sin conexión".
    final partes = [
      if (conexion.sinSenal)
        datosDe == null
            ? 'Sin conexión'
            : 'Sin conexión, datos del ${fechaHoraCorta(aBogota(datosDe))}',
      if (cola.hasError) 'No pudimos leer lo que falta por subir',
      if (rechazados > 0) '$rechazados sin poder subir',
      if (esperan > 0) textoPorSubir(esperan),
    ];
    if (partes.isEmpty) return const SizedBox.shrink();

    return Semantics(
      liveRegion: true,
      button: true,
      onTapHint: 'ver el detalle',
      child: Material(
        color: ColoresTema.superficieSuave(context),
        child: InkWell(
          onTap: () => context.go(rutaSinConexion),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.touchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Icon(
                    rechazados > 0 || cola.hasError
                        ? Icons.error_outline
                        : conexion.sinSenal
                        ? Icons.cloud_off_outlined
                        : Icons.cloud_upload_outlined,
                    size: 20,
                    color: ColoresTema.iconoAviso(context),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      partes.join(' · '),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: ColoresTema.textoAviso(context),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: ColoresTema.iconoAviso(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
