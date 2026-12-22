import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../providers/citas_providers.dart';

const double _circulo = 40;

/// `1 solicitud de cita` / `{n} solicitudes de cita`.
String conteoSolicitudes(int n) => switch (n) {
  1 => '1 solicitud de cita',
  _ => '$n solicitudes de cita',
};

/// Aviso de solicitudes de cita en la Agenda (UI-SPEC §10.1, D-09) y en
/// Inicio: primer elemento del cuerpo, solo cuando hay solicitudes. Es una señal
/// secundaria, así que se oculta al cargar, ante error y con 0 (la pantalla
/// de solicitudes tiene su propio error). No depende del día ni del filtro
/// Mías/Todas, y en solo lectura sigue visible: leer nunca se bloquea.
class SolicitudesAviso extends ConsumerWidget {
  const SolicitudesAviso({
    super.key,
    this.margen = const EdgeInsets.only(
      left: AppSpacing.md,
      right: AppSpacing.md,
      bottom: AppSpacing.sm,
    ),
  });

  /// Espacio exterior; desaparece con el aviso para no dejar hueco.
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(solicitudesProvider);
    if (async.hasError || !async.hasValue) return const SizedBox.shrink();
    final n = async.value!.length;
    if (n == 0) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final texto = conteoSolicitudes(n);
    final semantica = n == 1
        ? '1 solicitud de cita pendiente de respuesta. Abre la lista'
        : '$n solicitudes de cita pendientes de respuesta. Abre la lista';
    return Padding(
      padding: margen,
      child: Semantics(
        button: true,
        label: semantica,
        excludeSemantics: true,
        child: AppCard(
          onTap: () => context.push('/agenda/solicitudes'),
          padding: const EdgeInsets.all(AppSpacing.md),
          // 40 px de círculo + padding md: siempre supera el alto mínimo
          // de 56 px del spec.
          child: Row(
            children: [
              Container(
                width: _circulo,
                height: _circulo,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inbox_outlined,
                  size: 20,
                  color: scheme.onPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  texto,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: ColoresTema.textoTenue(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
