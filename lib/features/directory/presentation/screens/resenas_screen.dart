import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/directorio_failure.dart';
import '../providers/directorio_providers.dart';
import '../widgets/resena_ajena_card.dart';
import '../widgets/resena_fila.dart';
import '../widgets/resumen_calificacion.dart';

/// Distancia al final de la lista a la que se pide la página siguiente.
const double _kUmbralCargarMas = 400;

/// Lista completa de reseñas de una clínica (`/cliente/clinica/:id/resenas`,
/// UI-SPEC §3.4): el resumen y mi reseña salen del detalle; las demás se
/// paginan de a 20 al acercarse al final. Mis filas (`esMia`) se omiten de
/// la lista paginada para que mi reseña nunca aparezca dos veces. Cada
/// bloque falla solo: un error de página se muestra en línea y conserva lo
/// ya cargado. Con [propia] la lee el veterinario de esa clínica: ve cómo
/// reportar y si los dueños pueden verlas, y nunca edita ni responde.
class ResenasScreen extends ConsumerWidget {
  const ResenasScreen({
    super.key,
    required this.clinicaId,
    this.propia = false,
  });

  final String clinicaId;
  final bool propia;

  void _quizasCargarMas(WidgetRef ref) {
    final actual = ref.read(resenasClinicaProvider(clinicaId)).value;
    if (actual == null ||
        !actual.hayMas ||
        actual.cargandoMas ||
        actual.errorMas != null) {
      return;
    }
    ref.read(resenasClinicaProvider(clinicaId).notifier).cargarMas();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detalle = ref.watch(clinicaDetalleProvider(clinicaId));
    final resenas = ref.watch(resenasClinicaProvider(clinicaId));

    final filas = <Widget>[];

    // Resumen y mi reseña: si el detalle falla, la lista sigue sola.
    final d = detalle.hasError ? null : detalle.value;
    if (propia) {
      final estilo = Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: ColoresTema.textoSecundario(context),
      );
      // Al veterinario el servidor le responde null si su clínica está oculta.
      if (detalle.hasValue && !detalle.hasError && d?.enDirectorio != true) {
        filas.add(
          AppCard(
            child: Text(
              'Tu clínica no aparece en el directorio. Por ahora los dueños '
              'no pueden ver las reseñas de tu clínica.',
              style: estilo,
            ),
          ),
        );
      }
      filas.add(
        Text(
          'Si una reseña es ofensiva, falsa o muestra datos personales, abre '
          'su menú y toca "Reportar reseña". Nuestro equipo la revisará.',
          style: estilo,
        ),
      );
    }
    if (d != null && !(propia && d.clinica.calificacion == null)) {
      filas.add(
        ResumenCalificacion(
          calificacion: d.clinica.calificacion,
          numResenas: d.totalResenas,
          puedeCalificar: d.puedeResenar,
        ),
      );
      final mia = propia ? null : d.miResena;
      if (mia != null) {
        filas.add(
          MiResenaCard(
            resena: mia,
            clinicaId: clinicaId,
            clinicaNombre: d.clinica.nombre,
            completa: true,
            puedeReemplazar: d.puedeResenar,
          ),
        );
      }
    } else if (detalle.isLoading) {
      filas.add(const _EsqueletoResumen());
    }

    resenas.when(
      loading: () =>
          filas.addAll(const [_EsqueletoResena(), _EsqueletoResena()]),
      error: (e, _) => filas.add(
        AppBloqueError(
          mensaje: e is DirectorioFailure
              ? e.message
              : 'No pudimos cargar las reseñas.',
          offline: e is DirectorioFailure && e.sinConexion,
          cargando: resenas.isLoading,
          onReintentar: () => ref.invalidate(resenasClinicaProvider(clinicaId)),
        ),
      ),
      data: (p) {
        for (final r in p.items.where((r) => !r.esMia)) {
          filas.add(
            ResenaAjenaCard(
              key: ValueKey('resena-${r.id}'),
              resena: r,
              completa: true,
            ),
          );
        }
        if (propia && p.items.isEmpty) {
          filas.add(
            Text(
              'No hay reseñas para mostrar. Aquí verás las de los dueños que '
              'atiendes, menos las de autores que bloqueaste.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          );
        }
        final errorMas = p.errorMas;
        if (p.cargandoMas) {
          filas.add(const _PieCargando());
        } else if (errorMas != null) {
          filas.add(
            _PieError(
              mensaje: errorMas.isEmpty
                  ? 'No pudimos cargar más reseñas.'
                  : errorMas,
              onReintentar: () => ref
                  .read(resenasClinicaProvider(clinicaId).notifier)
                  .cargarMas(),
            ),
          );
        }
      },
    );

    return Scaffold(
      appBar: AppTopBar(title: propia ? 'Reseñas de tu clínica' : 'Reseñas'),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical &&
              n.metrics.extentAfter < _kUmbralCargarMas) {
            _quizasCargarMas(ref);
          }
          return false;
        },
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          itemCount: filas.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (_, i) => filas[i],
        ),
      ),
    );
  }
}

/// `/mas/clinica/resenas`: las reseñas de la clínica de la cuenta.
class ResenasMiClinicaScreen extends ConsumerWidget {
  const ResenasMiClinicaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinicaId = ref.watch(authProfileProvider).value?.clinicaId;
    return clinicaId == null
        ? const Scaffold(appBar: AppTopBar(title: 'Reseñas de tu clínica'))
        : ResenasScreen(clinicaId: clinicaId, propia: true);
  }
}

/// Pie mientras llega otra página: spinner de 20.
class _PieCargando extends StatelessWidget {
  const _PieCargando();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.md),
    child: Center(
      child: SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );
}

/// Pie con el error de una página: aviso en línea y "Reintentar"; lo ya
/// cargado se queda.
class _PieError extends StatelessWidget {
  const _PieError({required this.mensaje, required this.onReintentar});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    final secundario = ColoresTema.textoSecundario(context);
    return Row(
      children: [
        ExcludeSemantics(
          child: Icon(Icons.error_outline, size: 20, color: secundario),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              mensaje,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: secundario),
            ),
          ),
        ),
        AppButton(
          label: 'Reintentar',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: onReintentar,
        ),
      ],
    );
  }
}

Widget _barra(BuildContext context, double ancho, {double alto = 16}) =>
    Container(
      height: alto,
      constraints: BoxConstraints(maxWidth: ancho),
      decoration: BoxDecoration(
        color: ColoresTema.superficieSuave(context),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );

class _EsqueletoResumen extends StatelessWidget {
  const _EsqueletoResumen();

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: AppCard(child: _barra(context, 160, alto: 28)));
}

/// Tarjeta de reseña estática mientras llega la primera página.
class _EsqueletoResena extends StatelessWidget {
  const _EsqueletoResena();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AppCard(
      key: const ValueKey('resena-esqueleto'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ColoresTema.superficieSuave(context),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _barra(context, 120),
                const SizedBox(height: AppSpacing.xs),
                _barra(context, 200),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
