import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../billing/presentation/cobros_rutas.dart';
import '../../../billing/presentation/widgets/cobrar_boton.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../plan/presentation/widgets/control_escritura.dart';
import '../../../vaccination/domain/fecha_bd.dart';
import '../../../vaccination/presentation/providers/dosis_cita_providers.dart';
import '../../../vaccination/presentation/vacunacion_routes.dart';
import '../../../vaccination/presentation/widgets/dosis_registrada_snackbar.dart';
import '../../../vaccination/presentation/providers/registrar_dosis_providers.dart';
import '../../domain/entities/cita.dart';
import '../providers/citas_providers.dart';
import '../widgets/cita_acciones.dart';
import '../widgets/cita_con_aviso.dart';

/// "Completar cita" (D-17, D-18): lista cada mascota de la cita con
/// "Registrar consulta" u "Omitir". Completar NO es una transacción con las
/// consultas (cada una ya quedó guardada y es solo-append): "Finalizar cita"
/// únicamente cambia el estado de la cita, y salir sin finalizar deja la cita
/// como estaba.
class CompletarCitaScreen extends ConsumerStatefulWidget {
  const CompletarCitaScreen({super.key, required this.citaId});

  final String citaId;

  @override
  ConsumerState<CompletarCitaScreen> createState() =>
      _CompletarCitaScreenState();
}

enum _Boton { finalizar, sinConsulta, cobrar }

class _CompletarCitaScreenState extends ConsumerState<CompletarCitaScreen> {
  final Set<String> _omitidas = {};
  _Boton? _finalizando;

  /// Formulario de cuenta de cobro ligado a la cita (D-05). La mascota solo
  /// se prellena si la cita tiene una; con varias el veterinario la elige.
  static String _rutaCobro(Cita cita) => rutaNuevoCobro(
    clienteId: cita.clienteId,
    citaId: cita.id,
    mascotaId: cita.mascotas.length == 1 ? cita.mascotas.first.id : null,
  );

  /// "Finalizar y cobrar": el candado aplica solo al cobro (D-19); la
  /// finalización es la misma de "Finalizar cita".
  Future<void> _finalizarYCobrar(Cita cita) async {
    if (_finalizando != null) return;
    final ok = await asegurarEscritura(
      context,
      ref,
      plan: ref.read(miPlanProvider).value,
    );
    if (!ok || !mounted) return;
    await _finalizar(cita, _Boton.cobrar, cobrar: true);
  }

  Future<void> _finalizar(
    Cita cita,
    _Boton boton, {
    bool cobrar = false,
  }) async {
    if (_finalizando != null || !_completable(cita)) return;
    if (cita.estado == EstadoCita.completada) {
      if (cobrar) {
        context.push(_rutaCobro(cita));
      } else {
        context.pop();
      }
      return;
    }
    setState(() => _finalizando = boton);
    final destino = '/agenda?dia=${fechaABd(diaBogota(cita.fechaHora))}';
    final ok = await cambiarEstadoConDeshacer(
      context,
      ref,
      cita: cita,
      nuevo: EstadoCita.completada,
      mensaje: 'Cita completada',
      mensajeError: 'No pudimos completar la cita. Intenta de nuevo.',
    );
    if (!mounted) return;
    setState(() => _finalizando = null);
    if (!ok) return;
    if (cobrar) {
      context.push(_rutaCobro(cita));
    } else {
      context.go(destino);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(citaProvider(widget.citaId));
    return Scaffold(
      appBar: const AppTopBar(title: 'Completar cita'),
      body: async.when(
        skipError: !citaYaNoExiste(async.error),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No pudimos cargar la cita. Intenta de nuevo.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Reintentar',
                  variant: AppButtonVariant.outline,
                  expand: false,
                  onPressed: () => ref.invalidate(citaProvider(widget.citaId)),
                ),
              ],
            ),
          ),
        ),
        data: (cita) => CitaConAviso(
          lectura: async,
          onReintentar: () => ref.invalidate(citaProvider(widget.citaId)),
          child: _contenido(cita),
        ),
      ),
    );
  }

  /// Una cita cancelada o marcada "no asistió" no se puede completar (la
  /// pantalla puede abrirse desde una tarjeta vieja o un enlace directo).
  static bool _completable(Cita cita) =>
      cita.estado != EstadoCita.cancelada &&
      cita.estado != EstadoCita.noAsistio;

  /// Oferta "Registrar dosis aplicada" (D-05b) solo para citas de
  /// Vacunación/Desparasitación; null para el resto de motivos.
  Widget? _dosisBloque(Cita cita, MascotaDeCita m) {
    final esVacunacion = cita.motivo == 'Vacunación';
    if (!esVacunacion && cita.motivo != 'Desparasitación') return null;
    final registradas = ref
        .watch(dosisDeCitaProvider(cita.id))
        .maybeWhen(
          data: (d) => [
            for (final x in d)
              if (x.mascotaId == m.id) x.biologicoNombre,
          ],
          orElse: () => const <String>[],
        );
    final textTheme = Theme.of(context).textTheme;
    if (registradas.isNotEmpty) {
      return Row(
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 18,
            color: ColoresTema.textoExito(context),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Dosis registrada: ${registradas.join(', ')}',
              style: textTheme.labelLarge?.copyWith(
                color: ColoresTema.textoExito(context),
              ),
            ),
          ),
        ],
      );
    }
    return Semantics(
      label: 'Registrar dosis aplicada, ${m.nombre}',
      excludeSemantics: true,
      button: true,
      child: AppCard(
        onTap: () async {
          final r = await context.push<DosisRegistrada>(
            rutaRegistrarDosis(
              mascotaId: m.id,
              citaId: cita.id,
              categoria: esVacunacion ? 'vacunacion' : 'desparasitacion',
            ),
          );
          // RegistrarDosis ya refresca dosisDeCitaProvider (invalidarVacunas).
          if (r != null && mounted) mostrarDosisRegistrada(context, r);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.touchTarget),
          child: Row(
            children: [
              Icon(
                Icons.vaccines_outlined,
                size: 20,
                color: ColoresTema.textoDinero(context),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Registrar dosis aplicada',
                      style: textTheme.titleMedium,
                    ),
                    Text(
                      m.nombre,
                      style: textTheme.labelLarge?.copyWith(
                        color: ColoresTema.textoSecundario(context),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: ColoresTema.textoTenue(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _finalizarYCobrarBoton(Cita cita, bool hayPendientes) {
    const label = 'Finalizar y cobrar';
    final puede = ref.watch(puedeEscribirProvider);
    final deshabilitado = hayPendientes || _finalizando != null;
    void tocar() {
      if (!deshabilitado) _finalizarYCobrar(cita);
    }

    return ControlEscritura(
      puedeEscribir: puede,
      label: label,
      onTap: tocar,
      child: AppButton(
        label: label,
        variant: AppButtonVariant.outline,
        icon: iconoEscritura(puede, Icons.receipt_long_outlined),
        isLoading: _finalizando == _Boton.cobrar,
        onPressed: deshabilitado ? null : tocar,
      ),
    );
  }

  Widget _contenido(Cita cita) {
    final textTheme = Theme.of(context).textTheme;
    if (!_completable(cita)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Esta cita ya no se puede completar.',
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                cita.estado == EstadoCita.cancelada
                    ? 'Está cancelada.'
                    : 'Está marcada como "no asistió".',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: ColoresTema.textoTenue(context),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final registradas = cita.mascotasConConsulta;
    bool resuelta(MascotaDeCita m) =>
        registradas.contains(m.id) || _omitidas.contains(m.id);
    final hayPendientes = cita.mascotas.any((m) => !resuelta(m));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Registrar la consulta?', style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Puedes registrarla ahora o completar la cita sin consulta.',
            style: textTheme.bodyMedium?.copyWith(
              color: ColoresTema.textoTenue(context),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final m in cita.mascotas)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _MascotaCard(
                mascota: m,
                registrada: registradas.contains(m.id),
                omitida: _omitidas.contains(m.id),
                onRegistrar: () => context.push(
                  '/agenda/${cita.id}/completar/consulta/${m.id}',
                ),
                onOmitir: () => setState(() => _omitidas.add(m.id)),
                dosis: _dosisBloque(cita, m),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (hayPendientes) ...[
            AppButton(
              label: 'Completar sin consulta',
              variant: AppButtonVariant.text,
              isLoading: _finalizando == _Boton.sinConsulta,
              onPressed: _finalizando != null
                  ? null
                  : () {
                      setState(() {
                        for (final m in cita.mascotas) {
                          if (!registradas.contains(m.id)) {
                            _omitidas.add(m.id);
                          }
                        }
                      });
                      _finalizar(cita, _Boton.sinConsulta);
                    },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: 'Finalizar cita',
            isLoading: _finalizando == _Boton.finalizar,
            onPressed: hayPendientes || _finalizando != null
                ? null
                : () => _finalizar(cita, _Boton.finalizar),
          ),
          const SizedBox(height: AppSpacing.sm),
          CobroVinculadoFila(
            citaId: cita.id,
            siNoHay: _finalizarYCobrarBoton(cita, hayPendientes),
          ),
        ],
      ),
    );
  }
}

class _MascotaCard extends StatelessWidget {
  const _MascotaCard({
    required this.mascota,
    required this.registrada,
    required this.omitida,
    required this.onRegistrar,
    required this.onOmitir,
    this.dosis,
  });

  final MascotaDeCita mascota;
  final bool registrada;
  final bool omitida;
  final VoidCallback onRegistrar;
  final VoidCallback onOmitir;
  final Widget? dosis;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final estado = registrada
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 18,
                color: ColoresTema.textoExito(context),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Consulta registrada',
                style: textTheme.labelLarge?.copyWith(
                  color: ColoresTema.textoExito(context),
                ),
              ),
            ],
          )
        : Text(
            omitida ? 'Omitida' : 'Pendiente',
            style: textTheme.labelLarge?.copyWith(
              color: ColoresTema.textoTenue(context),
            ),
          );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: ColoresTema.superficieSuave(context),
                child: Icon(
                  mascota.especie == 'gato' ? Icons.pets : Icons.pets_outlined,
                  size: 18,
                  color: ColoresTema.textoDinero(context),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(mascota.nombre, style: textTheme.bodyLarge)),
              estado,
            ],
          ),
          if (dosis != null) ...[const SizedBox(height: AppSpacing.sm), dosis!],
          if (!registrada) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: AppButton(
                    label: 'Registrar consulta',
                    variant: AppButtonVariant.outline,
                    expand: false,
                    onPressed: onRegistrar,
                  ),
                ),
                if (!omitida)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: AppButton(
                      label: 'Omitir',
                      variant: AppButtonVariant.text,
                      expand: false,
                      onPressed: onOmitir,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
