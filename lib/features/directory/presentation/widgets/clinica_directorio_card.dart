import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../domain/clinica_directorio.dart';
import 'logo_clinica_directorio.dart';

const double _kAltoTarjeta = 80;
const double _kLogo = 48;

/// Tarjeta de una clínica en el directorio (UI-SPEC §2.2): logo o inicial,
/// nombre, ciudad y la calificación que calculó el servidor (REV-05; aquí
/// nada se promedia). Un solo nodo semántico de botón. Con texto grande
/// (> 1.3x) la calificación baja bajo la ciudad para no desbordar.
class ClinicaDirectorioCard extends StatelessWidget {
  const ClinicaDirectorioCard({
    super.key,
    required this.clinica,
    required this.onTap,
  });

  final ClinicaDirectorio clinica;
  final VoidCallback onTap;

  String get _etiqueta {
    final nota = clinica.calificacion;
    final calificacion = nota == null
        ? 'sin reseñas'
        : 'calificación ${formatearCalificacion(nota)} de 5, '
              '${conteoResenas(clinica.numResenas)}';
    return '${clinica.nombre}, ${clinica.ciudad}, $calificacion. '
        'Abre el detalle';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final tenue = ColoresTema.textoTenue(context);
    final textoGrande = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    final nombre = Text(
      clinica.nombre,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
    );
    final ciudad = Row(
      children: [
        ExcludeSemantics(
          child: Icon(Icons.location_on_outlined, size: 16, color: tenue),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            clinica.ciudad,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelLarge?.copyWith(color: tenue),
          ),
        ),
      ],
    );
    final calificacion = _BloqueCalificacion(clinica: clinica);

    return Semantics(
      container: true,
      button: true,
      label: _etiqueta,
      onTap: onTap,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _kAltoTarjeta),
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              LogoClinicaDirectorio(
                nombre: clinica.nombre,
                logoPath: clinica.logoPath,
                size: _kLogo,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    nombre,
                    const SizedBox(height: AppSpacing.xs),
                    ciudad,
                    if (textoGrande) ...[
                      const SizedBox(height: AppSpacing.xs),
                      calificacion,
                    ],
                  ],
                ),
              ),
              if (!textoGrande) ...[
                const SizedBox(width: AppSpacing.sm),
                calificacion,
              ],
              ExcludeSemantics(
                child: Icon(Icons.chevron_right, size: 20, color: tenue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BloqueCalificacion extends StatelessWidget {
  const _BloqueCalificacion({required this.clinica});

  final ClinicaDirectorio clinica;

  @override
  Widget build(BuildContext context) {
    final etiqueta = Theme.of(context).textTheme.labelLarge;
    final tenue = ColoresTema.textoTenue(context);
    final nota = clinica.calificacion;
    if (nota == null) {
      return Text('Sin reseñas', style: etiqueta?.copyWith(color: tenue));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          size: 16,
          color: ColoresTema.acentoFuerte(context),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          formatearCalificacion(nota),
          style: etiqueta?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          '(${formatearMiles(clinica.numResenas)})',
          style: etiqueta?.copyWith(color: tenue),
        ),
      ],
    );
  }
}
