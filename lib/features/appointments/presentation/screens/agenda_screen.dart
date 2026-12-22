import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/chips/app_filter_chip.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../plan/presentation/widgets/control_escritura.dart';
import '../../../team/presentation/providers/team_providers.dart';
import '../../../vaccination/presentation/widgets/mascota_search_sheet.dart';

import '../../domain/cita_solapes.dart';
import '../../domain/entities/cita.dart';
import '../../domain/filtro_agenda.dart';
import '../../domain/whatsapp_recordatorio.dart';
import '../providers/citas_providers.dart';
import '../widgets/cita_acciones.dart';
import '../widgets/cita_card.dart';
import '../widgets/day_strip.dart';
import '../widgets/notificaciones_banner.dart';
import '../widgets/proxima_banner.dart';
import '../widgets/recordar_manana_sheet.dart';
import '../widgets/solicitudes_aviso.dart';

/// Agenda del veterinario (AGND-01): semana LUN-DOM con conteos por día,
/// lista del día por hora, banner de próxima cita y estados de carga /
/// vacío / error. Siempre abre en "hoy" de Bogotá (D-08).
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key, this.diaInicial});

  /// Día de Bogotá (`DateTime.utc(y, m, d)`) a seleccionar al abrir; `null`
  /// abre en hoy. Lo usa el formulario de cita al volver a la agenda.
  final DateTime? diaInicial;

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  late DateTime _lunes;
  late DateTime _dia;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final hoy = diaBogota(ref.read(clockProvider)());
    _dia = widget.diaInicial ?? hoy;
    _lunes = lunesDeSemana(_dia);
    // Refresca "en N min" y el banner mientras la pantalla está abierta.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(AgendaScreen old) {
    super.didUpdateWidget(old);
    final nuevo = widget.diaInicial;
    if (nuevo != null && nuevo != old.diaInicial) {
      _dia = nuevo;
      _lunes = lunesDeSemana(nuevo);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _cambiarSemana(int semanas) {
    setState(() {
      final offset = _dia.difference(_lunes).inDays;
      _lunes = DateTime.utc(
        _lunes.year,
        _lunes.month,
        _lunes.day + 7 * semanas,
      );
      _dia = DateTime.utc(_lunes.year, _lunes.month, _lunes.day + offset);
    });
  }

  void _irAHoy() {
    final hoy = diaBogota(ref.read(clockProvider)());
    setState(() {
      _dia = hoy;
      _lunes = lunesDeSemana(hoy);
    });
  }

  /// Relee la semana y las solicitudes. Termina con la primera respuesta: el
  /// `future` del provider esperaría todos los reintentos automáticos (unos
  /// 45 s sin señal) con el indicador girando.
  Future<void> _refrescar() async {
    final semana = agendaSemanaProvider(_lunes);
    final respuesta = Completer<void>();
    ref.invalidate(solicitudesProvider);
    ref.invalidate(semana);
    final escucha = ref.listenManual(semana, (_, s) {
      if (!respuesta.isCompleted && (!s.isLoading || s.retrying)) {
        respuesta.complete();
      }
    });
    await respuesta.future;
    escucha.close();
  }

  Future<void> _vacunar() async {
    if (!await asegurarEscritura(
      context,
      ref,
      plan: ref.read(miPlanProvider).value,
    )) {
      return;
    }
    if (!mounted) return;
    unawaited(showMascotaSearchSheet(context));
  }

  Future<void> _nuevaCita() => irSiPuedeEscribir(
    context,
    ref,
    Uri(
      path: '/agenda/nueva',
      queryParameters: {'fecha': _yyyyMmDd(_dia)},
    ).toString(),
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ahora = ref.read(clockProvider)();
    final hoy = diaBogota(ahora);
    final citasAsync = ref.watch(agendaSemanaProvider(_lunes));
    final puede = ref.watch(puedeEscribirProvider);

    final multiVet = ref.watch(esClinicaMultiVetProvider);
    final filtro = ref.watch(filtroAgendaProvider);
    final yoId =
        ref.watch(authProfileProvider.select((a) => a.value?.id)) ?? '';

    final todas = citasAsync.value;
    final citas = todas == null
        ? null
        : citasVisibles(todas, filtro: filtro, yoId: yoId, multiVet: multiVet);
    final conteos = citas == null ? null : _conteos(citas);
    final delDia = citas == null
        ? const <Cita>[]
        : citas.where((c) => mismoDia(diaBogota(c.fechaHora), _dia)).toList();
    // La banda "Próxima" siempre usa solo mis citas.
    final misDelDia = todas == null
        ? const <Cita>[]
        : todas
              .where(
                (c) =>
                    mismoDia(diaBogota(c.fechaHora), _dia) &&
                    (!multiVet || c.veterinarioId == yoId),
              )
              .toList();

    return Scaffold(
      appBar: AppTopBar(
        title: 'Agenda',
        actions: [
          ControlEscritura(
            puedeEscribir: puede,
            label: 'Vacunar',
            onTap: _vacunar,
            child: IconButton(
              icon: Icon(iconoEscritura(puede, Icons.vaccines_outlined)),
              tooltip: 'Vacunar',
              onPressed: _vacunar,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Fase 9 (D-09): solo ocupa espacio si hay solicitudes.
          const SolicitudesAviso(),
          const NotificacionesBanner(),
          _EncabezadoSemana(
            lunes: _lunes,
            mostrarHoy: !mismoDia(_dia, hoy),
            onAnterior: () => _cambiarSemana(-1),
            onSiguiente: () => _cambiarSemana(1),
            onHoy: _irAHoy,
          ),
          if (multiVet) const _FiltroVet(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -200) _cambiarSemana(1);
              if (v > 200) _cambiarSemana(-1);
            },
            child: DayStrip(
              lunes: _lunes,
              seleccionado: _dia,
              hoy: hoy,
              conteos: conteos,
              onSeleccionar: (d) => setState(() => _dia = d),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _ListaRefrescable(
            onRefresh: _refrescar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xxl + AppSpacing.md,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        encabezadoDia(_dia, hoy),
                        style: textTheme.headlineSmall,
                      ),
                    ),
                    if (citas != null)
                      Text(
                        conteoCitas(
                          delDia
                              .where((c) => c.estado != EstadoCita.cancelada)
                              .length,
                        ),
                        style: textTheme.labelLarge?.copyWith(
                          color: ColoresTema.textoSecundario(context),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ..._cuerpo(
                  citasAsync,
                  delDia,
                  misDelDia,
                  hoy,
                  ahora,
                  multiVet && filtro == FiltroAgenda.todas,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: ControlEscritura(
                puedeEscribir: puede,
                label: 'Nueva cita',
                onTap: _nuevaCita,
                child: AppButton(
                  label: 'Nueva cita',
                  icon: iconoEscritura(puede, Icons.add),
                  onPressed: _nuevaCita,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _cuerpo(
    AsyncValue<List<Cita>> citasAsync,
    List<Cita> delDia,
    List<Cita> misDelDia,
    DateTime hoy,
    DateTime ahora,
    bool verTodas,
  ) {
    // Un refresco fallido (sin señal) avisa sin borrar las citas ya cargadas.
    if (citasAsync.hasError && citasAsync.hasValue) {
      List<Widget> parte(AsyncValue<List<Cita>> estado) =>
          _cuerpo(estado, delDia, misDelDia, hoy, ahora, verTodas);
      return [
        ...parte(AsyncError(citasAsync.error!, citasAsync.stackTrace!)),
        const SizedBox(height: AppSpacing.md),
        ...parte(AsyncData(citasAsync.requireValue)),
      ];
    }
    return citasAsync.when(
      skipLoadingOnReload: true,
      loading: () => [
        for (var i = 0; i < 3; i++) ...[
          const _CitaSkeleton(),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
      error: (_, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No pudimos cargar la agenda. Intenta de nuevo.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Reintentar',
                variant: AppButtonVariant.outline,
                expand: false,
                onPressed: () => ref.invalidate(agendaSemanaProvider(_lunes)),
              ),
            ],
          ),
        ),
      ],
      data: (_) {
        final widgets = <Widget>[];
        if (mismoDia(_dia, hoy)) {
          final proxima = misDelDia
              .where((c) => !c.estado.esTerminal && c.fechaHora.isAfter(ahora))
              .firstOrNull;
          if (proxima != null) {
            widgets
              ..add(
                ProximaBanner(
                  cita: proxima,
                  ahora: ahora,
                  onTap: () => context.push('/agenda/${proxima.id}'),
                ),
              )
              ..add(const SizedBox(height: AppSpacing.md));
          }
        }
        final manana = DateTime.utc(hoy.year, hoy.month, hoy.day + 1);
        if (mismoDia(_dia, manana)) {
          final elegibles = delDia
              .where(
                (c) =>
                    c.estado == EstadoCita.pendiente ||
                    c.estado == EstadoCita.confirmada,
              )
              .toList();
          // Solo cuentan los que se pueden avisar por WhatsApp: un fijo nunca
          // se "envía", así que no debe dejar el botón activo para siempre.
          final porEnviar = elegibles
              .where(
                (c) =>
                    c.recordatorioEnviadoAt == null &&
                    estadoWhatsApp(c.clienteTelefono ?? '').habilitado,
              )
              .length;
          if (porEnviar > 0) {
            widgets
              ..add(
                AppButton(
                  label: 'Recordar a todos los de mañana ($porEnviar)',
                  variant: AppButtonVariant.outline,
                  icon: Icons.chat_outlined,
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => RecordarMananaSheet(citas: elegibles),
                  ),
                ),
              )
              ..add(const SizedBox(height: AppSpacing.md));
          } else if (elegibles.isNotEmpty) {
            widgets
              ..add(
                Row(
                  children: [
                    Icon(
                      Icons.done_all,
                      size: 16,
                      color: ColoresTema.textoExito(context),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Todos los recordatorios de mañana enviados',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: ColoresTema.textoTenue(context),
                      ),
                    ),
                  ],
                ),
              )
              ..add(const SizedBox(height: AppSpacing.md));
          }
        }
        if (delDia.isEmpty) {
          widgets.add(_Vacio(pasado: _dia.isBefore(hoy), todas: verTodas));
          return widgets;
        }
        widgets.addAll(_porHora(delDia));
        return widgets;
      },
    );
  }

  Map<DateTime, int> _conteos(List<Cita> citas) {
    final mapa = <DateTime, int>{};
    for (final c in citas) {
      if (c.estado == EstadoCita.cancelada) continue;
      final d = diaBogota(c.fechaHora);
      mapa[d] = (mapa[d] ?? 0) + 1;
    }
    return mapa;
  }

  static String _yyyyMmDd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Nombre(s) de la cita activa anterior con la que [c] se cruza (D-09). Si
  /// empiezan a la misma hora ninguna es anterior: se avisa en las dos.
  String? _cruceCon(Cita c, List<Cita> delDia) {
    if (!ocupaHorario(c.estado)) return null;
    for (final o in delDia) {
      if (o.id == c.id || !ocupaHorario(o.estado)) continue;
      // Solo se comparan citas del mismo veterinario asignado (D-09).
      if (o.veterinarioId != c.veterinarioId) continue;
      if (!o.fechaHora.isAfter(c.fechaHora) &&
          solapa(c.fechaHora, c.duracionMin, o.fechaHora, o.duracionMin)) {
        return o.nombresMascotasCorto;
      }
    }
    return null;
  }

  List<Widget> _porHora(List<Cita> delDia) {
    final grupos = <int, List<Cita>>{};
    for (final c in delDia) {
      grupos.putIfAbsent(aBogota(c.fechaHora).hour, () => []).add(c);
    }
    final horas = grupos.keys.toList()..sort();
    final textTheme = Theme.of(context).textTheme;
    return [
      for (final h in horas)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 64,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      hora12(aBogota(grupos[h]!.first.fechaHora)),
                      style: textTheme.labelLarge?.copyWith(
                        color: ColoresTema.textoSecundario(context),
                      ),
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: ColoresTema.borde(context),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    children: [
                      for (final c in grupos[h]!) ...[
                        CitaCard(cita: c, cruceCon: _cruceCon(c, delDia)),
                        if (c != grupos[h]!.last)
                          const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _EncabezadoSemana extends StatelessWidget {
  const _EncabezadoSemana({
    required this.lunes,
    required this.mostrarHoy,
    required this.onAnterior,
    required this.onSiguiente,
    required this.onHoy,
  });

  final DateTime lunes;
  final bool mostrarHoy;
  final VoidCallback onAnterior;
  final VoidCallback onSiguiente;
  final VoidCallback onHoy;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const caja = BoxConstraints.tightFor(width: 48, height: 48);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Semana anterior',
            constraints: caja,
            icon: const Icon(Icons.chevron_left),
            onPressed: onAnterior,
          ),
          Text(rangoSemanaTexto(lunes), style: textTheme.headlineSmall),
          IconButton(
            tooltip: 'Semana siguiente',
            constraints: caja,
            icon: const Icon(Icons.chevron_right),
            onPressed: onSiguiente,
          ),
          const Spacer(),
          if (mostrarHoy)
            AppButton(
              label: 'Hoy',
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: onHoy,
            ),
        ],
      ),
    );
  }
}

/// Fila "Mías | Todas" (solo clínicas con 2+ veterinarios activos).
class _FiltroVet extends ConsumerWidget {
  const _FiltroVet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtro = ref.watch(filtroAgendaProvider);
    final notifier = ref.read(filtroAgendaProvider.notifier);
    final mias = filtro == FiltroAgenda.mias;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Semantics(
        container: true,
        label: 'Mostrando: ${mias ? 'Mías' : 'Todas'}, seleccionado',
        child: Row(
          children: [
            Expanded(
              child: AppFilterChip(
                label: 'Mías',
                selected: mias,
                onTap: () => notifier.set(FiltroAgenda.mias),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppFilterChip(
                label: 'Todas',
                selected: !mias,
                onTap: () => notifier.set(FiltroAgenda.todas),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.pasado, this.todas = false});

  final bool pasado;
  final bool todas;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          Icon(
            Icons.event_outlined,
            size: 48,
            color: ColoresTema.textoTenue(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Sin citas este día', style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            todas
                ? 'La clínica no tiene citas este día.'
                : pasado
                ? 'No hubo citas este día.'
                : 'Toca “Nueva cita” para agendar la primera.',
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Zona de la lista del día que ocupa el alto restante y se recarga al
/// deslizar hacia abajo.
class _ListaRefrescable extends StatelessWidget {
  const _ListaRefrescable({required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: RefreshIndicator(
        color: scheme.primary,
        backgroundColor: scheme.surface,
        onRefresh: onRefresh,
        child: child,
      ),
    );
  }
}

class _CitaSkeleton extends StatelessWidget {
  const _CitaSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bloque(double w) => Container(
      width: w,
      height: 14,
      decoration: BoxDecoration(
        color: ColoresTema.superficieSuave(context),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bloque(120),
          const SizedBox(height: AppSpacing.sm),
          bloque(180),
          const SizedBox(height: AppSpacing.sm),
          bloque(100),
        ],
      ),
    );
  }
}
