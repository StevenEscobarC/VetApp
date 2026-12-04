import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../../team/presentation/providers/team_providers.dart';
import '../../domain/cita_failure.dart';
import '../../domain/entities/solicitud_cita.dart';
import '../providers/citas_providers.dart';
import '../widgets/aceptar_solicitud_sheet.dart' show textoSinConexionSolicitud;
import '../widgets/solicitud_card.dart';

const double _circuloVacio = 64;

/// Solicitudes de cita de toda la clínica (`/agenda/solicitudes`, UI-SPEC
/// §10.2, D-09). Ordenadas por día preferido y luego por recibida, con un
/// separador [encabezadoDia] por día. Se actualiza deslizando hacia abajo;
/// aceptar o rechazar refresca la lista desde `CitaActions`.
class SolicitudesScreen extends ConsumerWidget {
  const SolicitudesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(solicitudesProvider);
    final lista = async.value;
    final hoy = diaBogota(ref.watch(clockProvider)());
    final scheme = Theme.of(context).colorScheme;
    // El equipo se carga desde la lista: así la hoja de aceptar abre con el
    // selector de veterinario ya resuelto (sin parpadeo).
    ref.watch(esClinicaMultiVetProvider);

    final List<Widget> cuerpo;
    if (lista == null && async.hasError) {
      final error = async.error!;
      final offline = esErrorDeRed(error);
      cuerpo = [
        AppBloqueError(
          mensaje: offline
              ? textoSinConexionSolicitud
              : error is CitaFailure
              ? error.message
              : 'No pudimos cargar las solicitudes.',
          offline: offline,
          cargando: async.isLoading,
          onReintentar: () => ref.invalidate(solicitudesProvider),
        ),
      ];
    } else if (lista == null) {
      cuerpo = const [
        _TarjetaEsqueleto(),
        SizedBox(height: AppSpacing.sm),
        _TarjetaEsqueleto(),
      ];
    } else if (lista.isEmpty) {
      cuerpo = const [_SinSolicitudes()];
    } else {
      cuerpo = _conSeparadores(context, lista, hoy);
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Solicitudes de cita'),
      body: RefreshIndicator(
        color: scheme.primary,
        backgroundColor: scheme.surface,
        onRefresh: () async {
          try {
            ref.invalidate(solicitudesProvider);
            await ref.read(solicitudesProvider.future);
          } catch (_) {
            // El error se muestra en el bloque de la lista.
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: cuerpo,
        ),
      ),
    );
  }

  static List<Widget> _conSeparadores(
    BuildContext context,
    List<SolicitudCita> lista,
    DateTime hoy,
  ) {
    final ordenadas = [...lista]
      ..sort((a, b) {
        final d = diaBogota(
          a.fechaPreferida,
        ).compareTo(diaBogota(b.fechaPreferida));
        return d != 0 ? d : a.recibidaEn.compareTo(b.recibidaEn);
      });
    final estilo = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: ColoresTema.textoTenue(context));
    final hijos = <Widget>[];
    DateTime? diaActual;
    for (final s in ordenadas) {
      final dia = diaBogota(s.fechaPreferida);
      if (dia != diaActual) {
        if (diaActual != null) hijos.add(const SizedBox(height: AppSpacing.md));
        hijos
          ..add(
            Semantics(
              header: true,
              child: Text(encabezadoDia(dia, hoy), style: estilo),
            ),
          )
          ..add(const SizedBox(height: AppSpacing.sm));
        diaActual = dia;
      } else {
        hijos.add(const SizedBox(height: AppSpacing.sm));
      }
      hijos.add(SolicitudCard(key: ValueKey(s.id), solicitud: s));
    }
    return hijos;
  }
}

class _SinSolicitudes extends StatelessWidget {
  const _SinSolicitudes();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          Container(
            width: _circuloVacio,
            height: _circuloVacio,
            decoration: BoxDecoration(
              color: ColoresTema.superficieSuave(context),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.inbox_outlined,
              size: AppSpacing.xl,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No tienes solicitudes pendientes.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: ColoresTema.textoSecundario(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaEsqueleto extends StatelessWidget {
  const _TarjetaEsqueleto();

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.superficieSuave(context);
    Widget barra(double ancho) => Container(
      height: AppSpacing.md,
      constraints: BoxConstraints(maxWidth: ancho),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );
    return ExcludeSemantics(
      child: AppCard(
        key: const ValueKey('solicitud-esqueleto'),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            barra(220),
            const SizedBox(height: AppSpacing.sm),
            barra(120),
            const SizedBox(height: AppSpacing.sm),
            barra(180),
            const SizedBox(height: AppSpacing.md),
            Container(
              height: AppSpacing.xxl,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
