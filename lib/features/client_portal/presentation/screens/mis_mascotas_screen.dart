import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../data/repositories/supabase_portal_cliente_repository.dart';
import '../../domain/portal_failure.dart';
import '../providers/portal_cliente_providers.dart';
import '../widgets/grupo_clinica.dart';

/// Pestaña "Mis mascotas" del dueño (`/cliente/mascotas`, D-11): una
/// [GrupoClinica] por clínica vinculada (A-Z), con las mascotas que el
/// veterinario registró y sus próximas citas o solicitudes. Solo lectura: el
/// dueño nunca lee el plan de la clínica (RESEARCH Pitfall 7).
class MisMascotasScreen extends ConsumerWidget {
  const MisMascotasScreen({super.key});

  Future<void> _refrescar(WidgetRef ref) async {
    ref.invalidate(misMascotasProvider);
    // El error sale en su bloque: el indicador siempre se detiene.
    try {
      await ref.read(misMascotasProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final async = ref.watch(misMascotasProvider);
    final grupos = async.value;

    final List<Widget> hijos;
    if (grupos == null && async.hasError) {
      final error = async.error;
      final failure = error is PortalFailure
          ? error
          : const PortalFailure(kErrorMisMascotas);
      hijos = [
        AppBloqueError(
          mensaje: failure.message,
          offline: failure.sinConexion,
          cargando: async.isLoading,
          onReintentar: () => ref.invalidate(misMascotasProvider),
        ),
      ];
    } else if (grupos == null) {
      hijos = const [_EsqueletoGrupo()];
    } else if (grupos.isEmpty) {
      hijos = const [_SinVinculo()];
    } else {
      final ordenados = [...grupos]
        ..sort(
          (a, b) => normalizarBusqueda(
            a.clinica.nombre,
          ).compareTo(normalizarBusqueda(b.clinica.nombre)),
        );
      final hoy = diaBogota(ref.watch(clockProvider)());
      hijos = [
        for (var i = 0; i < ordenados.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.lg),
          GrupoClinica(grupo: ordenados[i], hoy: hoy),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Vincular otra veterinaria',
          icon: Icons.link,
          variant: AppButtonVariant.outline,
          onPressed: () => context.push('/cliente/vincular'),
        ),
      ];
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Mis mascotas'),
      body: RefreshIndicator(
        color: colorScheme.primary,
        backgroundColor: colorScheme.surface,
        onRefresh: () => _refrescar(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          children: hijos,
        ),
      ),
    );
  }
}

/// Sin clínica vinculada (UI-SPEC §8.3).
class _SinVinculo extends StatelessWidget {
  const _SinVinculo();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          Container(
            width: _kCirculoVacio,
            height: _kCirculoVacio,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ColoresTema.superficieSuave(context),
            ),
            child: Icon(
              Icons.pets_outlined,
              size: AppSpacing.xl,
              color: ColoresTema.acentoFuerte(context),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Aún no ves tus mascotas aquí',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Pídele a tu veterinario el código de vinculación de 6 dígitos y '
            'escríbelo aquí.',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(
              color: ColoresTema.textoSecundario(context),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Vincular con mi veterinario',
            icon: Icons.link,
            onPressed: () => context.push('/cliente/vincular'),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Buscar veterinarias',
            variant: AppButtonVariant.text,
            onPressed: () => context.go('/cliente'),
          ),
        ],
      ),
    );
  }
}

/// Lado del círculo del estado vacío (precedente Fase 7/8).
const double _kCirculoVacio = 64;

/// Círculo de la mascota en el esqueleto (igual que la tarjeta).
const double _kCirculoMascota = 40;

/// Barra del nombre de la clínica en el esqueleto.
const Size _kBarraGrupo = Size(160, 20);

/// Un grupo en carga: barra del nombre y 2 tarjetas de mascota.
class _EsqueletoGrupo extends StatelessWidget {
  const _EsqueletoGrupo();

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.superficieSuave(context);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: const Key('esqueleto-grupo'),
            width: _kBarraGrupo.width,
            height: _kBarraGrupo.height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const _EsqueletoMascota(),
          const SizedBox(height: AppSpacing.sm),
          const _EsqueletoMascota(),
        ],
      ),
    );
  }
}

class _EsqueletoMascota extends StatelessWidget {
  const _EsqueletoMascota();

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.superficieSuave(context);
    Widget barra(double ancho) => Container(
      width: ancho,
      height: AppSpacing.md,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );
    return AppCard(
      key: const Key('esqueleto-mascota'),
      child: Row(
        children: [
          Container(
            width: _kCirculoMascota,
            height: _kCirculoMascota,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: AppSpacing.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              barra(_kBarraGrupo.width - AppSpacing.xl),
              const SizedBox(height: AppSpacing.xs),
              barra(_kBarraGrupo.width - AppSpacing.xxl - AppSpacing.md),
            ],
          ),
        ],
      ),
    );
  }
}
