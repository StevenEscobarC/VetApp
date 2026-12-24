import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../appointments/domain/entities/cita.dart';
import '../../../appointments/presentation/providers/citas_providers.dart';
import '../../../billing/presentation/cobros_rutas.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../offline/presentation/providers/offline_providers.dart';
import '../../domain/consulta_failure.dart';
import '../providers/consultas_providers.dart';

/// "Nueva consulta" (HIST-01) — create-only form, alcanzable únicamente
/// desde el botón "Nueva consulta" de la ficha (`/pacientes/:id`,
/// `/clientes/:id/mascotas/:mascotaId`): [mascotaId] siempre llega conocido,
/// nunca se re-pregunta, misma disciplina que `MascotaFormScreen`. Solo
/// Diagnóstico y Tratamiento son obligatorios (D-03) — anamnesis, examen
/// físico (incl. peso) y evolución viven detrás de "Agregar más detalles" y
/// nunca bloquean el guardado. Sin diálogo de confirmación al volver: es un
/// formulario de solo-creación, igual que todos los demás en esta app.
class ConsultaFormScreen extends ConsumerStatefulWidget {
  const ConsultaFormScreen({super.key, required this.mascotaId, this.citaId});

  final String mascotaId;

  /// Cuando llega (flujo Completar cita), la consulta queda ligada a la cita
  /// y la anamnesis se precarga con el motivo y las notas de la cita.
  final String? citaId;

  @override
  ConsumerState<ConsultaFormScreen> createState() => _ConsultaFormScreenState();
}

class _ConsultaFormScreenState extends ConsumerState<ConsultaFormScreen> {
  final _diagnosticoCtrl = TextEditingController();
  final _tratamientoCtrl = TextEditingController();
  final _anamnesisCtrl = TextEditingController();
  final _pesoCtrl = TextEditingController();
  final _temperaturaCtrl = TextEditingController();
  final _frecuenciaCardiacaCtrl = TextEditingController();
  final _frecuenciaRespiratoriaCtrl = TextEditingController();
  final _mucosasCtrl = TextEditingController();
  final _evolucionCtrl = TextEditingController();

  bool _detallesExpandidos = false;
  bool _precargada = false;
  bool _loading = false;
  String? _error;
  String? _pesoError;
  String? _temperaturaError;
  String? _frecuenciaCardiacaError;
  String? _frecuenciaRespiratoriaError;

  @override
  void initState() {
    super.initState();
    _diagnosticoCtrl.addListener(_onCamposCambiaron);
    _tratamientoCtrl.addListener(_onCamposCambiaron);
    final citaId = widget.citaId;
    if (citaId != null) {
      // Fuera de build(): cambiar un controller durante el build notifica a
      // sus listeners en plena fase de construcción.
      ref.listenManual<AsyncValue<Cita>>(citaProvider(citaId), (_, siguiente) {
        final cita = siguiente.asData?.value;
        if (cita != null) _precargar(cita);
      }, fireImmediately: true);
    }
  }

  /// Precarga la anamnesis con el motivo y las notas de la cita, una sola
  /// vez y solo si el veterinario no alcanzó a escribir algo antes de que la
  /// cita cargara (enlace directo o red lenta).
  void _precargar(Cita cita) {
    if (_precargada) return;
    _precargada = true;
    if (_anamnesisCtrl.text.trim().isEmpty) {
      final notas = (cita.notas ?? '').trim();
      _anamnesisCtrl.text = notas.isEmpty
          ? '${cita.motivo}.'
          : '${cita.motivo}. $notas';
    }
    if (mounted) setState(() => _detallesExpandidos = true);
  }

  @override
  void dispose() {
    _diagnosticoCtrl.dispose();
    _tratamientoCtrl.dispose();
    _anamnesisCtrl.dispose();
    _pesoCtrl.dispose();
    _temperaturaCtrl.dispose();
    _frecuenciaCardiacaCtrl.dispose();
    _frecuenciaRespiratoriaCtrl.dispose();
    _mucosasCtrl.dispose();
    _evolucionCtrl.dispose();
    super.dispose();
  }

  void _onCamposCambiaron() => setState(() {});

  bool get _puedeGuardar =>
      !_loading &&
      _diagnosticoCtrl.text.trim().isNotEmpty &&
      _tratamientoCtrl.text.trim().isNotEmpty;

  Future<void> _submit() async {
    if (_loading) return;
    final peso = parsearPeso(_pesoCtrl.text);
    final temperatura = parsearNumeroPositivo(
      _temperaturaCtrl.text,
      maximo: 999.9,
    );
    final frecuenciaCardiaca = parsearNumeroPositivo(
      _frecuenciaCardiacaCtrl.text,
      entero: true,
    );
    final frecuenciaRespiratoria = parsearNumeroPositivo(
      _frecuenciaRespiratoriaCtrl.text,
      entero: true,
    );

    if (peso.error != null ||
        temperatura.error != null ||
        frecuenciaCardiaca.error != null ||
        frecuenciaRespiratoria.error != null) {
      setState(() {
        _pesoError = peso.error == null ? null : kErrorNumericoInvalido;
        _temperaturaError = temperatura.error == null
            ? null
            : kErrorNumericoInvalido;
        _frecuenciaCardiacaError = frecuenciaCardiaca.error == null
            ? null
            : kErrorNumericoInvalido;
        _frecuenciaRespiratoriaError = frecuenciaRespiratoria.error == null
            ? null
            : kErrorNumericoInvalido;
        _detallesExpandidos = true;
      });
      return;
    }

    setState(() {
      _pesoError = null;
      _temperaturaError = null;
      _frecuenciaCardiacaError = null;
      _frecuenciaRespiratoriaError = null;
      _loading = true;
      _error = null;
    });

    try {
      final consultaId = await ref.read(registrarConsultaProvider)(
        mascotaId: widget.mascotaId,
        diagnostico: _diagnosticoCtrl.text,
        tratamiento: _tratamientoCtrl.text,
        anamnesis: _anamnesisCtrl.text,
        evolucion: _evolucionCtrl.text,
        pesoKg: peso.valor,
        temperaturaC: temperatura.valor,
        frecuenciaCardiaca: frecuenciaCardiaca.valor?.toInt(),
        frecuenciaRespiratoria: frecuenciaRespiratoria.valor?.toInt(),
        mucosas: _mucosasCtrl.text,
        citaId: widget.citaId,
      );
      if (!mounted) return;
      // Messenger y router capturados antes del pop: la acción "Cobrar"
      // vive más que esta pantalla (D-05). En solo lectura o sin dueño
      // conocido no hay nada que cobrar desde aquí.
      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      final duenoId = ref
          .read(mascotaProvider(widget.mascotaId))
          .value
          ?.duenoId;
      final porSubir = (ref.read(pendientesProvider).value ?? const []).any(
        (r) => r.id == consultaId,
      );
      // Un cobro necesita que la consulta ya exista en el servidor.
      final puedeCobrar =
          !porSubir && ref.read(puedeEscribirProvider) && duenoId != null;
      final mascotaId = widget.mascotaId;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            porSubir
                ? 'Consulta guardada en este celular. Se sube cuando '
                      'tengas la app abierta y con señal.'
                : 'Consulta guardada',
          ),
          duration: const Duration(seconds: 6),
          action: puedeCobrar
              ? SnackBarAction(
                  label: 'Cobrar',
                  onPressed: () => router.push(
                    rutaNuevoCobro(
                      clienteId: duenoId,
                      mascotaId: mascotaId,
                      consultaId: consultaId,
                    ),
                  ),
                )
              : null,
        ),
      );
      context.pop();
    } on ConsultaFailure catch (e) {
      // Respaldo del servidor (LP004 con bandera vencida): hoja explicativa,
      // el formulario y lo escrito quedan intactos.
      if (mounted && await manejarLimitePlan(context, ref, e)) return;
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final citaId = widget.citaId;
    final cita = citaId == null ? null : ref.watch(citaProvider(citaId)).value;
    // Mantiene vivos el dueño y el plan para la acción "Cobrar" del snackbar.
    ref.watch(mascotaProvider(widget.mascotaId));
    ref.watch(puedeEscribirProvider);
    return Scaffold(
      appBar: const AppTopBar(title: 'Nueva consulta'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cita != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: ColoresTema.superficieSuave(context),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                ),
                child: Text(
                  'Cita del ${diaCorto(aBogota(cita.fechaHora))} · '
                  '${hora12(aBogota(cita.fechaHora))}',
                  style: textTheme.labelLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              label: 'Diagnóstico *',
              controller: _diagnosticoCtrl,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Tratamiento *',
              controller: _tratamientoCtrl,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
            ),
            const SizedBox(height: AppSpacing.md),
            InkWell(
              onTap: () =>
                  setState(() => _detallesExpandidos = !_detallesExpandidos),
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.touchTarget,
                ),
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Agregar más detalles',
                      style: textTheme.labelLarge?.copyWith(
                        color: ColoresTema.textoTenue(context),
                      ),
                    ),
                    Icon(
                      _detallesExpandidos
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: ColoresTema.textoTenue(context),
                    ),
                  ],
                ),
              ),
            ),
            if (_detallesExpandidos) ...[
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Anamnesis',
                controller: _anamnesisCtrl,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Examen físico', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Peso (kg)',
                controller: _pesoCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                errorText: _pesoError,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Temperatura (°C)',
                controller: _temperaturaCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                errorText: _temperaturaError,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Frecuencia cardíaca (lpm)',
                controller: _frecuenciaCardiacaCtrl,
                keyboardType: TextInputType.number,
                errorText: _frecuenciaCardiacaError,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: 'Frecuencia respiratoria (rpm)',
                controller: _frecuenciaRespiratoriaCtrl,
                keyboardType: TextInputType.number,
                errorText: _frecuenciaRespiratoriaError,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(label: 'Mucosas', controller: _mucosasCtrl),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Evolución',
                controller: _evolucionCtrl,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            if (_error != null) ...[
              Text(
                _error!,
                style: textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            AppButton(
              label: 'Guardar consulta',
              onPressed: _puedeGuardar ? _submit : null,
              isLoading: _loading,
            ),
          ],
        ),
      ),
    );
  }
}
