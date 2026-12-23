import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../../../core/widgets/status/app_inicial.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/repositories/supabase_portal_cliente_repository.dart';
import '../../domain/mis_mascotas.dart';
import '../../domain/portal_failure.dart';
import '../providers/portal_cliente_providers.dart';

/// Pestaña "Cuenta" del dueño (`/cliente/cuenta`, UI-SPEC §9): su perfil,
/// las veterinarias vinculadas ([clinicasVinculadasProvider]), el acceso a
/// vincular otra y el cierre de sesión. El correo propio solo se muestra
/// aquí, a su dueño. No lee ningún provider del lado del veterinario.
class CuentaScreen extends ConsumerWidget {
  const CuentaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final perfil = ref.watch(authProfileProvider).value;
    final vinculadas = ref.watch(clinicasVinculadasProvider);

    return Scaffold(
      appBar: const AppTopBar(title: 'Cuenta'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppCard(
            child: Row(
              children: [
                AppInicial(texto: perfil?.nombre ?? '', size: _kInicial),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        perfil?.nombre ?? '',
                        style: textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if ((perfil?.email ?? '').isNotEmpty)
                        Text(
                          perfil!.email,
                          style: textTheme.labelLarge?.copyWith(
                            color: ColoresTema.textoSecundario(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            header: true,
            container: true,
            child: Text(
              'Veterinarias vinculadas',
              style: textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Vinculadas(estado: vinculadas),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Vincular con mi veterinario',
            icon: Icons.link,
            variant: AppButtonVariant.outline,
            onPressed: () => context.push('/cliente/vincular'),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Autores bloqueados',
            variant: AppButtonVariant.text,
            onPressed: () => context.push('/cliente/bloqueados'),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Cerrar sesión',
            icon: Icons.logout,
            variant: AppButtonVariant.text,
            onPressed: () => ref.read(authProfileProvider.notifier).signOut(),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Eliminar cuenta',
            variant: AppButtonVariant.destructive,
            onPressed: () => context.push('/cliente/cuenta/eliminar'),
          ),
        ],
      ),
    );
  }
}

/// Lado del círculo de la inicial del perfil (UI-SPEC §9).
const double _kInicial = 56;

/// Alto mínimo de cada fila de clínica vinculada.
const double _kAltoFila = 56;

class _Vinculadas extends ConsumerWidget {
  const _Vinculadas({required this.estado});

  final AsyncValue<List<ClinicaVinculada>> estado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinicas = estado.value;
    if (clinicas == null && estado.hasError) {
      final error = estado.error;
      final failure = error is PortalFailure
          ? error
          : const PortalFailure(kErrorMisMascotas);
      return AppBloqueError(
        mensaje: failure.message,
        offline: failure.sinConexion,
        cargando: estado.isLoading,
        onReintentar: () => ref.invalidate(misMascotasProvider),
      );
    }
    if (clinicas == null) {
      return const AppCard(child: SizedBox(height: _kAltoFila));
    }
    if (clinicas.isEmpty) {
      return AppCard(
        child: Text(
          'Aún no tienes veterinarias vinculadas.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: ColoresTema.textoSecundario(context),
          ),
        ),
      );
    }

    final divisor = Divider(
      height: 1,
      thickness: 1,
      color: ColoresTema.borde(context),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < clinicas.length; i++) ...[
            if (i > 0) divisor,
            _FilaClinica(clinica: clinicas[i]),
          ],
        ],
      ),
    );
  }
}

class _FilaClinica extends StatelessWidget {
  const _FilaClinica({required this.clinica});

  final ClinicaVinculada clinica;

  @override
  Widget build(BuildContext context) {
    final fila = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _kAltoFila),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Text(
                clinica.nombre,
                style: Theme.of(context).textTheme.bodyLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (clinica.aceptaSolicitudes)
              ExcludeSemantics(
                child: Icon(
                  Icons.chevron_right,
                  color: ColoresTema.textoTenue(context),
                ),
              ),
          ],
        ),
      ),
    );
    if (!clinica.aceptaSolicitudes) return fila;
    // Un solo botón para lectores de pantalla (SW-06, brand W-05).
    return Semantics(
      button: true,
      container: true,
      child: InkWell(
        onTap: () => context.push('/cliente/clinica/${clinica.id}'),
        child: fila,
      ),
    );
  }
}
