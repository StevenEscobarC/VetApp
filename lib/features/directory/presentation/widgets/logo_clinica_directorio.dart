import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/status/app_inicial.dart';
import '../../../clinic/presentation/providers/clinica_providers.dart';

/// Logo de una clínica en el directorio y su detalle (D-04). A diferencia de
/// `ClinicaLogo` (que no pinta nada sin logo o ante un error), aquí siempre
/// hay algo: sin [logoPath], mientras carga o si la URL firmada o la imagen
/// fallan, se muestra [AppInicial] (nunca un ícono de imagen rota). Vive en
/// `directory/` para no tocar `clinic/`. El logo es un cuadrado redondeado
/// y la inicial un círculo (UI-SPEC §2.2). Solo pide URL firmada para la
/// ruta que devolvió la RPC del directorio (el servidor ya filtró por plan).
class LogoClinicaDirectorio extends ConsumerWidget {
  const LogoClinicaDirectorio({
    super.key,
    required this.nombre,
    this.logoPath,
    this.size = 48,
  });

  final String nombre;
  final String? logoPath;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inicial = AppInicial(texto: nombre, size: size);
    final path = logoPath;
    if (path == null || path.isEmpty) return inicial;

    return ref
        .watch(clinicaLogoUrlProvider(path))
        .when(
          data: (url) => ExcludeSemantics(
            child: SizedBox.square(
              dimension: size,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: CachedNetworkImage(
                  imageUrl: url,
                  cacheKey: path,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => inicial,
                  errorWidget: (_, _, _) => inicial,
                ),
              ),
            ),
          ),
          loading: () => inicial,
          error: (_, _) => inicial,
        );
  }
}
