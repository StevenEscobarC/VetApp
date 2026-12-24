import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../domain/mis_mascotas.dart';

/// Alto mínimo de la tarjeta (UI-SPEC §Spacing, excepciones).
const double _kAltoMinimo = 72;

/// Lado del círculo con la huella.
const double _kCirculo = 40;

/// Mascota del dueño en "Mis mascotas" (UI-SPEC §8.2): abre su carné de
/// vacunas en solo lectura. Sin editar, sin historia y sin menú (D-11).
class MascotaClienteCard extends StatelessWidget {
  const MascotaClienteCard({super.key, required this.mascota});

  final MascotaCliente mascota;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final especie = mascota.especieEtiqueta;
    final fallecidaEn = mascota.fallecidaEn;
    final edad = fallecidaEn == null
        ? formatearEdad(mascota.edadEnAnios)
        : 'Falleció el ${formatearFecha(fallecidaEn)}';
    final meta = edad.isEmpty ? especie : '$especie · $edad';
    final semantica = edad.isEmpty
        ? '${mascota.nombre}, $especie. Abre el carné de vacunas'
        : '${mascota.nombre}, $especie, $edad. Abre el carné de vacunas';
    final colorEnlace =
        theme.textButtonTheme.style?.foregroundColor?.resolve(
          const <WidgetState>{},
        ) ??
        theme.colorScheme.primary;
    void abrir() => context.push('/cliente/mascotas/${mascota.id}/carne');

    return Semantics(
      container: true,
      button: true,
      label: semantica,
      onTap: abrir,
      excludeSemantics: true,
      child: AppCard(
        onTap: abrir,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _kAltoMinimo - 2 * AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: _kCirculo,
                height: _kCirculo,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ColoresTema.superficieSuave(context),
                ),
                child: Icon(
                  Icons.pets_outlined,
                  size: 20,
                  color: ColoresTema.acentoFuerte(context),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mascota.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      meta,
                      style: textTheme.labelLarge?.copyWith(
                        color: ColoresTema.textoSecundario(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Ver carné',
                style: textTheme.labelLarge?.copyWith(color: colorEnlace),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.chevron_right, size: 20, color: colorEnlace),
            ],
          ),
        ),
      ),
    );
  }
}
