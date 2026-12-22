import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/lanzador_externo.dart';
import '../../../../core/utils/telefono_co.dart';
import '../../../../core/utils/whatsapp_uri.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/chips/app_filter_chip.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../../core/widgets/status/vet_avatar.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../inventory/data/repositories/supabase_inventario_repository.dart'
    show esErrorDeRed;
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../team/presentation/providers/team_providers.dart';
import '../../domain/cita_failure.dart';
import '../../domain/cita_solapes.dart';
import '../../domain/entities/solicitud_cita.dart';
import '../../domain/motivos_cita.dart';
import '../providers/citas_providers.dart';
import 'asignar_veterinario_sheet.dart';
import 'time_stepper.dart';

const textoSinConexionSolicitud =
    'Sin conexión. Inténtalo de nuevo cuando tengas señal.';

/// Agrega el punto final solo si falta: `hora12` ya termina en "m." y la
/// copia "…, {hora12}." no debe quedar con doble punto.
String conPuntoFinal(String s) => s.endsWith('.') ? s : '$s.';

/// Hoja "Aceptar solicitud" (UI-SPEC §10.3, D-09): el veterinario elige
/// fecha (por defecto la preferida), hora (9:00 a. m. para Mañana, 2:00 p. m.
/// para Tarde), estado y, en clínicas con varios veterinarios, quién atiende.
/// La solicitud pasa a cita real con `CitaActions.aceptarSolicitud`; si otro
/// colega ya la atendió la hoja se cierra con el aviso y la lista se
/// refresca. Al éxito ofrece "Avisar por WhatsApp" con un mensaje de usted.
Future<void> showAceptarSolicitudSheet(
  BuildContext context, {
  required SolicitudCita solicitud,
}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        _AceptarSolicitudSheet(solicitud: solicitud, messenger: messenger),
  );
}

class _AceptarSolicitudSheet extends ConsumerStatefulWidget {
  const _AceptarSolicitudSheet({
    required this.solicitud,
    required this.messenger,
  });

  final SolicitudCita solicitud;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_AceptarSolicitudSheet> createState() =>
      _AceptarSolicitudSheetState();
}

class _AceptarSolicitudSheetState
    extends ConsumerState<_AceptarSolicitudSheet> {
  late DateTime _dia;
  late int _minutos;
  final _fechaCtrl = TextEditingController();
  bool _confirmar = false;
  String? _veterinarioId;
  String? _veterinarioNombre;
  bool _guardando = false;
  String? _error;

  int get _duracion => duracionPorDefecto(widget.solicitud.motivo);

  @override
  void initState() {
    super.initState();
    final s = widget.solicitud;
    _dia = diaBogota(s.fechaPreferida);
    _minutos = s.franja == FranjaSolicitud.manana ? 9 * 60 : 14 * 60;
    _fechaCtrl.text = fechaLarga(_dia);
  }

  @override
  void dispose() {
    _fechaCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    if (_guardando) return;
    // No se agenda en días pasados; si la fecha preferida ya pasó, ese día
    // sigue siendo elegible (igual que el formulario de cita).
    final hoy = diaBogota(ref.read(clockProvider)());
    final desde = _dia.isBefore(hoy) ? _dia : hoy;
    final elegido = await showDatePicker(
      context: context,
      initialDate: DateTime(_dia.year, _dia.month, _dia.day),
      firstDate: DateTime(desde.year, desde.month, desde.day),
      lastDate: DateTime(2100),
    );
    if (elegido == null || !mounted) return;
    setState(() {
      _dia = DateTime.utc(elegido.year, elegido.month, elegido.day);
      _fechaCtrl.text = fechaLarga(_dia);
    });
  }

  Future<void> _elegirVeterinario(String yoId, String actualId) async {
    final elegido = await elegirVeterinario(
      context,
      activos: ref.read(miembrosActivosProvider),
      seleccionadoId: actualId,
      yoId: yoId,
      indices: ref.read(indicesColorVetProvider),
    );
    if (elegido == null || !mounted) return;
    setState(() {
      _veterinarioId = elegido.id;
      _veterinarioNombre = elegido.nombre;
    });
  }

  /// Aviso de cruce con la agenda del veterinario elegido; `null` mientras la
  /// semana carga, ante error o sin cruces.
  String? _ayudaCruce(String? vetId) {
    final semana = ref.watch(agendaSemanaProvider(lunesDeSemana(_dia)));
    final citas = semana.asData?.value;
    if (citas == null) return null;
    final inicio = deBogota(_dia.year, _dia.month, _dia.day, 0, _minutos);
    final cruces = solapesCon(
      inicio: inicio,
      duracionMin: _duracion,
      citas: citas.where((c) => mismoDia(diaBogota(c.fechaHora), _dia)),
      veterinarioId: vetId,
    );
    if (cruces.isEmpty) return null;
    if (cruces.length == 1) {
      final c = cruces.first;
      return 'Se cruza con ${c.nombresMascotasCorto} a las '
          '${hora12(aBogota(c.fechaHora))}';
    }
    return 'Se cruza con ${cruces.length} citas';
  }

  Future<void> _aceptar(String vetId) async {
    if (_guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final s = widget.solicitud;
    final messenger = widget.messenger;
    final lanzador = ref.read(lanzadorExternoProvider);
    final clinica = (ref.read(authProfileProvider).value?.clinicaNombre ?? '')
        .trim();
    final instante = deBogota(_dia.year, _dia.month, _dia.day, 0, _minutos);
    final fecha = fechaLarga(_dia);
    final hora = hora12(aBogota(instante));
    try {
      await ref
          .read(citaActionsProvider)
          .aceptarSolicitud(
            id: s.id,
            fechaHoraUtc: instante,
            veterinarioId: vetId,
            confirmar: _confirmar,
            duracionMin: _duracion,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      final numero = numeroWhatsApp(s.clienteTelefono);
      final mensaje =
          conPuntoFinal(
            'Hola, ${s.clienteNombre}. Su cita para ${s.nombresMascotas} '
            'quedó para el $fecha a las $hora',
          ) +
          (clinica.isEmpty ? '' : ' ${conPuntoFinal(clinica)}');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(conPuntoFinal('Cita agendada: $fecha, $hora')),
            action: numero == null
                ? null
                : SnackBarAction(
                    label: 'Avisar por WhatsApp',
                    onPressed: () =>
                        lanzador.abrir(uriWhatsApp(numero, mensaje)),
                  ),
          ),
        );
    } on CitaFailure catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      if (await manejarLimitePlan(context, ref, e)) return;
      if (!mounted) return;
      if (e.yaAtendida) {
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = esErrorDeRed(e)
            ? textoSinConexionSolicitud
            : 'No pudimos aceptar la solicitud. Inténtalo de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = widget.solicitud;
    final secundario = ColoresTema.textoSecundario(context);
    final tenue = ColoresTema.textoTenue(context);
    final hoy = diaBogota(ref.watch(clockProvider)());
    final yo = ref.watch(authProfileProvider).value;
    final yoId = yo?.id ?? s.veterinarioId;
    final multiVet = ref.watch(esClinicaMultiVetProvider);
    final activos = ref.watch(miembrosActivosProvider);
    final vetId = _veterinarioId ?? yoId;
    final vetNombre =
        _veterinarioNombre ??
        activos.where((m) => m.id == vetId).firstOrNull?.nombre ??
        yo?.nombre ??
        '';
    final franja = s.franja == FranjaSolicitud.manana ? 'mañana' : 'tarde';
    final diaPreferido = diaBogota(s.fechaPreferida);
    final etiqueta = t.labelLarge;

    return PopScope(
      canPop: !_guardando,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                container: true,
                child: Text('Aceptar solicitud', style: t.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${s.nombresMascotas} · ${s.clienteNombre} · prefiere '
                '${encabezadoDia(diaPreferido, hoy)} en la $franja',
                style: t.bodyLarge?.copyWith(color: secundario),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Fecha',
                controller: _fechaCtrl,
                readOnly: true,
                onTap: _elegirFecha,
                prefixIcon: Icons.event_outlined,
                enabled: !_guardando,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Hora', style: etiqueta),
              const SizedBox(height: AppSpacing.sm),
              TimeStepper(
                minutos: _minutos,
                habilitado: !_guardando,
                ayuda: _ayudaCruce(vetId),
                fin:
                    'Termina a las ${TimeStepper.formato(_minutos + _duracion)}',
                onCambio: (v) => setState(() => _minutos = v),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Estado', style: etiqueta),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppFilterChip(
                    label: 'Pendiente',
                    selected: !_confirmar,
                    onTap: () => setState(() => _confirmar = false),
                  ),
                  AppFilterChip(
                    label: 'Confirmada',
                    selected: _confirmar,
                    onTap: () => setState(() => _confirmar = true),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Elige Confirmada si ya hablaste con el dueño.',
                style: t.labelLarge?.copyWith(color: tenue),
              ),
              if (multiVet) ...[
                const SizedBox(height: AppSpacing.lg),
                Text('Veterinario', style: etiqueta),
                const SizedBox(height: AppSpacing.sm),
                Semantics(
                  button: true,
                  label: 'Veterinario: Dr(a). $vetNombre, cambiar',
                  excludeSemantics: true,
                  child: AppCard(
                    onTap: _guardando
                        ? null
                        : () => _elegirVeterinario(yoId, vetId),
                    child: Row(
                      children: [
                        VetAvatar(
                          nombre: vetNombre,
                          indice:
                              ref.watch(indicesColorVetProvider)[vetId] ?? 0,
                          size: 40,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text('Dr(a). $vetNombre', style: t.bodyLarge),
                        ),
                        if (vetId == yoId) ...[
                          Text(
                            '(Tú)',
                            style: t.labelLarge?.copyWith(color: tenue),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        const Icon(Icons.keyboard_arrow_down),
                      ],
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                ErrorEnLinea(mensaje: _error!),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Aceptar y agendar',
                isLoading: _guardando,
                onPressed: () => _aceptar(vetId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Error en línea de las hojas de solicitud (UI-SPEC §5.3): ícono
/// `error_outline` y el texto en textoSecundario del tema, legible en claro
/// y en oscuro. El rojo queda reservado para `AppButton.destructive`
/// (excepción E-4/I-01).
class ErrorEnLinea extends StatelessWidget {
  const ErrorEnLinea({super.key, required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final color = ColoresTema.textoSecundario(context);
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.error_outline, size: 20, color: color),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              mensaje,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
