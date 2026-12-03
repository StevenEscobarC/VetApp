import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/chips/app_filter_chip.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../domain/clinica_directorio.dart';
import '../../domain/directorio_failure.dart';
import '../../domain/filtro_directorio.dart';
import '../providers/directorio_providers.dart';
import '../widgets/clinica_directorio_card.dart';

const String _kErrorGenerico = 'No pudimos cargar las veterinarias.';
const int _kEsqueletos = 5;

/// Pestaña "Veterinarias" del cliente (raíz de `/cliente`, DIR-01..03):
/// búsqueda instantánea por nombre o ciudad y chips de ciudad sobre la lista
/// del servidor, que nunca se reordena aquí (D-06). Cubre los estados de
/// D-07: carga, error, sin conexión, sin resultados y directorio vacío.
class DirectorioScreen extends ConsumerStatefulWidget {
  const DirectorioScreen({super.key});

  @override
  ConsumerState<DirectorioScreen> createState() => _DirectorioScreenState();
}

class _DirectorioScreenState extends ConsumerState<DirectorioScreen> {
  final _busqueda = TextEditingController();

  /// Clave normalizada del chip elegido; `null` = "Todas".
  String? _ciudad;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    try {
      ref.invalidate(directorioProvider);
      await ref.read(directorioProvider.future);
    } catch (_) {
      // El error se muestra en el bloque de la lista.
    }
  }

  void _limpiar() {
    _busqueda.clear();
    setState(() => _ciudad = null);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final estado = ref.watch(directorioProvider);
    final cargandoInicial =
        estado.isLoading && !estado.hasValue && !estado.hasError;

    final slivers = estado.when(
      loading: () => [const _ListaEsqueleto()],
      error: (e, _) => [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          sliver: SliverToBoxAdapter(
            child: AppBloqueError(
              mensaje: e is DirectorioFailure ? e.message : _kErrorGenerico,
              offline: e is DirectorioFailure && e.sinConexion,
              cargando: estado.isLoading,
              onReintentar: () => ref.invalidate(directorioProvider),
            ),
          ),
        ),
      ],
      data: _contenido,
    );

    return Scaffold(
      appBar: const AppTopBar(title: 'Veterinarias'),
      body: RefreshIndicator(
        color: colorScheme.primary,
        backgroundColor: colorScheme.surface,
        onRefresh: _refrescar,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: AppTextField(
                  controller: _busqueda,
                  label: 'Buscar veterinarias',
                  hideLabel: true,
                  hintText: 'Buscar por nombre o ciudad',
                  prefixIcon: Icons.search,
                  textInputAction: TextInputAction.search,
                  enabled: !cargandoInicial,
                  onChanged: (_) => setState(() {}),
                  onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
                ),
              ),
            ),
            ...slivers,
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
          ],
        ),
      ),
    );
  }

  List<Widget> _contenido(List<ClinicaDirectorio> lista) {
    if (lista.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: _Vacio(icono: Icons.storefront_outlined, mensaje: _kVacio),
        ),
      ];
    }

    final ciudades = ciudadesDistintas(lista);
    final ciudad = ciudades.any((c) => c.clave == _ciudad) ? _ciudad : null;
    final filtradas = filtrarDirectorio(
      lista,
      consulta: _busqueda.text,
      ciudad: ciudad,
    );
    final n = filtradas.length;
    final textTheme = Theme.of(context).textTheme;

    return [
      if (ciudades.length >= 2)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  AppFilterChip(
                    label: 'Todas',
                    selected: ciudad == null,
                    onTap: () => setState(() => _ciudad = null),
                  ),
                  for (final c in ciudades) ...[
                    const SizedBox(width: AppSpacing.sm),
                    AppFilterChip(
                      label: c.etiqueta,
                      selected: ciudad == c.clave,
                      onTap: () => setState(
                        () => _ciudad = ciudad == c.clave ? null : c.clave,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      if (n == 0)
        SliverToBoxAdapter(
          child: _Vacio(
            icono: Icons.search_off,
            mensaje: _kSinResultados,
            onLimpiar: _limpiar,
          ),
        )
      else ...[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          sliver: SliverToBoxAdapter(
            child: Semantics(
              liveRegion: true,
              child: Text(
                n == 1 ? '1 veterinaria' : '${formatearMiles(n)} veterinarias',
                style: textTheme.labelLarge?.copyWith(
                  color: ColoresTema.textoTenue(context),
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          sliver: SliverList.separated(
            itemCount: n,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              final c = filtradas[i];
              return ClinicaDirectorioCard(
                key: ValueKey('clinica-${c.id}'),
                clinica: c,
                onTap: () => context.push('/cliente/clinica/${c.id}'),
              );
            },
          ),
        ),
      ],
    ];
  }
}

const String _kVacio = 'Aún no hay veterinarias en el directorio.';
const String _kSinResultados =
    'No encontramos veterinarias con ese nombre o ciudad.';

/// Estado vacío o sin resultados (UI-SPEC §2.3): círculo de 64 con ícono de
/// 32, mensaje centrado y, si hay [onLimpiar], "Limpiar búsqueda".
class _Vacio extends StatelessWidget {
  const _Vacio({required this.icono, required this.mensaje, this.onLimpiar});

  final IconData icono;
  final String mensaje;
  final VoidCallback? onLimpiar;

  @override
  Widget build(BuildContext context) {
    final secundario = ColoresTema.textoSecundario(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xl,
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ColoresTema.superficieSuave(context),
              ),
              child: Icon(icono, size: 32, color: secundario),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: secundario),
          ),
          if (onLimpiar != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Limpiar búsqueda',
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: onLimpiar,
            ),
          ],
        ],
      ),
    );
  }
}

/// Carga inicial: 5 tarjetas estáticas (sin brillo animado, movimiento
/// reducido) fuera de la semántica.
class _ListaEsqueleto extends StatelessWidget {
  const _ListaEsqueleto();

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.superficieSuave(context);
    Widget barra(double ancho) => Container(
      height: 16,
      constraints: BoxConstraints(maxWidth: ancho),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      sliver: SliverList.separated(
        itemCount: _kEsqueletos,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (_, _) => ExcludeSemantics(
          child: ConstrainedBox(
            key: const ValueKey('directorio-esqueleto'),
            constraints: const BoxConstraints(minHeight: 80),
            child: AppCard(
              child: Row(
                children: [
                  Container(
                    width: AppSpacing.xxl,
                    height: AppSpacing.xxl,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        barra(160),
                        const SizedBox(height: AppSpacing.xs),
                        barra(96),
                      ],
                    ),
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
