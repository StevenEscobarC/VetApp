import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/lanzador_externo.dart';
import '../../../../core/utils/telefono_co.dart';
import '../../../../core/utils/whatsapp_uri.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../data/repositories/supabase_directorio_repository.dart';
import '../../domain/clinica_directorio.dart';
import '../../domain/directorio_failure.dart';
import '../providers/directorio_providers.dart';
import '../widgets/contactar_clinica_sheet.dart';
import '../widgets/contacto_fila.dart';
import '../widgets/logo_clinica_directorio.dart';
import '../widgets/resena_ajena_card.dart';
import '../widgets/resena_fila.dart';
import '../widgets/resumen_calificacion.dart';

/// Detalle de una clínica del directorio (`/cliente/clinica/:id`, DIR-05,
/// UI-SPEC §3): encabezado, calificación del servidor (REV-05), contacto,
/// reseñas (la mía primero, luego hasta 3 ajenas) y la barra fija "Agendar
/// cita", que según `vinculado` (D-08) va al formulario de solicitud o abre
/// la hoja de contacto. Una clínica oculta o inexistente se ve igual
/// ("ya no está en el directorio"), así no se puede enumerar; solo un dueño
/// vinculado recibe la oculta, sin calificación ni reseñas.
class ClinicaDetalleScreen extends ConsumerWidget {
  const ClinicaDetalleScreen({super.key, required this.clinicaId});

  final String clinicaId;

  Future<void> _refrescar(WidgetRef ref) async {
    try {
      ref.invalidate(clinicaDetalleProvider(clinicaId));
      ref.invalidate(resenasRecientesProvider(clinicaId));
      await ref.read(clinicaDetalleProvider(clinicaId).future);
    } catch (_) {
      // El error se muestra en el bloque del detalle.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final estado = ref.watch(clinicaDetalleProvider(clinicaId));
    final detalle = estado.hasError ? null : estado.value;

    Widget lista(List<Widget> hijos) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: hijos,
    );

    final cuerpo = estado.when(
      loading: () => lista(const [_Esqueleto()]),
      error: (e, _) => lista([
        AppBloqueError(
          mensaje: e is DirectorioFailure ? e.message : kErrorDetalle,
          offline: e is DirectorioFailure && e.sinConexion,
          cargando: estado.isLoading,
          onReintentar: () => ref.invalidate(clinicaDetalleProvider(clinicaId)),
        ),
      ]),
      data: (d) => d == null
          ? lista(const [_NoEncontrada()])
          : lista(_contenido(context, ref, d)),
    );

    return Scaffold(
      appBar: const AppTopBar(title: 'Veterinaria'),
      bottomNavigationBar: detalle == null
          ? null
          : _BarraAgendar(
              onPressed: () {
                if (detalle.vinculado) {
                  context.push('/cliente/clinica/$clinicaId/solicitar');
                } else {
                  showContactarClinicaSheet(
                    context,
                    clinicaNombre: detalle.clinica.nombre,
                    telefono: detalle.clinica.telefono,
                  );
                }
              },
            ),
      body: RefreshIndicator(
        color: colorScheme.primary,
        backgroundColor: colorScheme.surface,
        onRefresh: () => _refrescar(ref),
        child: cuerpo,
      ),
    );
  }

  List<Widget> _contenido(
    BuildContext context,
    WidgetRef ref,
    DetalleClinica d,
  ) {
    final c = d.clinica;
    final t = Theme.of(context).textTheme;
    final tenue = ColoresTema.textoTenue(context);

    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LogoClinicaDirectorio(
            nombre: c.nombre,
            logoPath: c.logoPath,
            size: 64,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  container: true,
                  child: Text(
                    c.nombre,
                    style: t.displaySmall,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (c.ciudad.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: tenue,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          c.ciudad,
                          style: t.labelLarge?.copyWith(color: tenue),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      if (d.enDirectorio) ...[
        ResumenCalificacion(
          calificacion: c.calificacion,
          numResenas: d.totalResenas,
          puedeCalificar: d.puedeResenar,
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
      Semantics(
        header: true,
        container: true,
        child: Text('Contacto', style: t.headlineSmall),
      ),
      const SizedBox(height: AppSpacing.sm),
      _Contacto(clinica: c),
      if (d.enDirectorio) ..._resenas(context, d),
    ];
  }

  List<Widget> _resenas(BuildContext context, DetalleClinica d) {
    final c = d.clinica;
    final t = Theme.of(context).textTheme;
    final mia = d.miResena;
    return [
      const SizedBox(height: AppSpacing.lg),
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              container: true,
              child: Text('Reseñas', style: t.headlineSmall),
            ),
          ),
          if (d.totalResenas > 3)
            AppButton(
              label: 'Ver más',
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: () =>
                  context.push('/cliente/clinica/$clinicaId/resenas'),
              contenido: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Ver más'),
                  ExcludeSemantics(child: Icon(Icons.chevron_right, size: 20)),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      if (mia != null)
        MiResenaCard(
          resena: mia,
          clinicaId: clinicaId,
          clinicaNombre: c.nombre,
          puedeReemplazar: d.puedeResenar,
        )
      else if (d.puedeResenar)
        BotonCalificar(clinicaId: clinicaId, clinicaNombre: c.nombre)
      else
        Text(
          kFaltaPrimeraVisita,
          style: t.bodyLarge?.copyWith(
            color: ColoresTema.textoSecundario(context),
          ),
        ),
      _ResenasRecientes(clinicaId: clinicaId),
    ];
  }
}

/// Hasta 3 reseñas ajenas bajo "Tu reseña" / "Calificar" (UI-SPEC §3.4).
/// Lee [resenasRecientesProvider], no el detalle: si falla, solo este bloque
/// muestra el error y el resto de la pantalla sigue en uso.
class _ResenasRecientes extends ConsumerWidget {
  const _ResenasRecientes({required this.clinicaId});

  final String clinicaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(resenasRecientesProvider(clinicaId));
    return estado.when(
      loading: () => const _EsqueletoResenas(),
      error: (e, _) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: AppBloqueError(
          // Sin señal muestra el texto offline; si no, el texto fijo.
          mensaje: e is DirectorioFailure && e.sinConexion
              ? e.message
              : 'No pudimos cargar las reseñas.',
          offline: e is DirectorioFailure && e.sinConexion,
          cargando: estado.isLoading,
          onReintentar: () =>
              ref.invalidate(resenasRecientesProvider(clinicaId)),
        ),
      ),
      data: (recientes) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in recientes) ...[
            const SizedBox(height: AppSpacing.sm),
            ResenaAjenaCard(resena: r),
          ],
        ],
      ),
    );
  }
}

/// Carga de las reseñas recientes (UI-SPEC §3.4): 2 tarjetas estáticas con
/// las mismas piezas que [_Esqueleto], fuera de la semántica.
class _EsqueletoResenas extends StatelessWidget {
  const _EsqueletoResenas();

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
    final tarjeta = AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                barra(120),
                const SizedBox(height: AppSpacing.xs),
                barra(80),
                const SizedBox(height: AppSpacing.xs),
                barra(220),
              ],
            ),
          ),
        ],
      ),
    );
    return ExcludeSemantics(
      child: Column(
        key: const ValueKey('resenas-esqueleto'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.sm),
          tarjeta,
          const SizedBox(height: AppSpacing.sm),
          tarjeta,
        ],
      ),
    );
  }
}

/// Tarjeta "Contacto" (UI-SPEC §3.3): filas en orden fijo, omitidas si su
/// dato está vacío. El mensaje de WhatsApp es el mismo de la hoja de
/// contacto ([mensajeContactoClinica]).
class _Contacto extends ConsumerWidget {
  const _Contacto({required this.clinica});

  final ClinicaDirectorio clinica;

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref,
    Uri uri,
    String errorTexto,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref.read(lanzadorExternoProvider).abrir(uri);
    if (!ok) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorTexto)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = clinica;
    final telefono = c.telefono.trim();
    final llamada = enlaceLlamada(telefono);
    final whatsapp = numeroWhatsApp(telefono);
    final horario = c.horario;

    final filas = <Widget>[
      if (telefono.isNotEmpty)
        llamada == null
            ? ContactoFila(icono: Icons.call_outlined, texto: telefono)
            : ContactoFila(
                icono: Icons.call_outlined,
                texto: telefono,
                accion: 'Llamar',
                etiqueta: 'Llamar a ${c.nombre}, $telefono',
                onTap: () => _abrir(
                  context,
                  ref,
                  llamada,
                  'No pudimos abrir el teléfono. Inténtalo de nuevo.',
                ),
              ),
      if (whatsapp != null)
        ContactoFila(
          icono: Icons.chat_outlined,
          texto: 'Escribir por WhatsApp',
          etiqueta: 'Escribir por WhatsApp a ${c.nombre}',
          onTap: () => _abrir(
            context,
            ref,
            uriWhatsApp(whatsapp, mensajeContactoClinica(c.nombre)),
            'No pudimos abrir WhatsApp. Inténtalo de nuevo.',
          ),
        ),
      if (c.direccion.trim().isNotEmpty)
        ContactoFila(icono: Icons.location_on_outlined, texto: c.direccion),
      if (horario != null && horario.trim().isNotEmpty)
        ContactoFila(
          icono: Icons.schedule_outlined,
          texto: horario,
          maxLines: 6,
        ),
    ];

    if (filas.isEmpty) {
      return AppCard(
        child: Text(
          'Esta veterinaria no ha publicado datos de contacto.',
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
          for (var i = 0; i < filas.length; i++) ...[
            if (i > 0) divisor,
            filas[i],
          ],
        ],
      ),
    );
  }
}

/// Barra fija "Agendar cita" (UI-SPEC §3.5): fondo del scaffold, borde
/// superior de 1px y área segura. Solo existe con el detalle cargado.
class _BarraAgendar extends StatelessWidget {
  const _BarraAgendar({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: ColoresTema.borde(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: 'Agendar cita',
            icon: Icons.event_outlined,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}

/// Clínica oculta o inexistente (UI-SPEC §3.6): mismo aviso en ambos casos.
class _NoEncontrada extends StatelessWidget {
  const _NoEncontrada();

  @override
  Widget build(BuildContext context) {
    final secundario = ColoresTema.textoSecundario(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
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
              child: Icon(
                Icons.storefront_outlined,
                size: 32,
                color: secundario,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Esta veterinaria ya no está en el directorio.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: secundario),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Volver al directorio',
            variant: AppButtonVariant.outline,
            expand: false,
            onPressed: () => context.go('/cliente'),
          ),
        ],
      ),
    );
  }
}

/// Carga inicial (UI-SPEC §3.6): encabezado, resumen y contacto estáticos
/// (sin brillo, movimiento reducido), fuera de la semántica.
class _Esqueleto extends StatelessWidget {
  const _Esqueleto();

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.superficieSuave(context);
    Widget barra(double ancho, {double alto = 16}) => Container(
      height: alto,
      constraints: BoxConstraints(maxWidth: ancho),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );
    return ExcludeSemantics(
      child: Column(
        key: const ValueKey('detalle-esqueleto'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    barra(200, alto: 28),
                    const SizedBox(height: AppSpacing.xs),
                    barra(96),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(child: barra(160, alto: 28)),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                barra(220),
                const SizedBox(height: AppSpacing.sm),
                barra(180),
                const SizedBox(height: AppSpacing.sm),
                barra(140),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
