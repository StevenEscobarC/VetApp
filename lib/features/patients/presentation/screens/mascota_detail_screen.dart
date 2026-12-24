import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/captura_foto.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../clients/presentation/providers/refrescar_fichas.dart';
import '../../../clinical_history/data/services/historia_clinica_pdf_service.dart';
import '../../../clinical_history/domain/consulta_failure.dart';
import '../../../clinical_history/presentation/providers/consultas_providers.dart';
import '../../../clinical_history/presentation/providers/historia_clinica_pdf_providers.dart';
import '../../../clinical_history/presentation/widgets/historia_clinica_timeline.dart';
import '../../../vaccination/presentation/widgets/carne_resumen_section.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../plan/presentation/widgets/control_escritura.dart';
import '../../domain/entities/mascota.dart';
import '../../domain/entities/peso_registro.dart';
import '../../domain/mascota_failure.dart';
import '../providers/mascota_foto_providers.dart';
import '../providers/mascotas_providers.dart';
import '../widgets/mascota_foto_avatar.dart';

/// Ficha de mascota (PAT-02 ver, PAT-03 cambiar foto, PAT-05 historial de
/// peso, HIST-01 historia clínica, HIST-03 exportar a PDF). Alcanzable
/// desde `PacientesListScreen` (`/pacientes/:id`) y desde la ficha de un
/// cliente (`/clientes/:id/mascotas/:mascotaId`) — [rutaBase] guarda la
/// ubicación donde se abrió esta ficha (`state.uri.path` en la ruta que la
/// construyó) para que las rutas hijas (`editar`, `consultas/nueva`)
/// puedan empujar `'$rutaBase/...'` sin importar desde cuál lista se
/// llegó. La sección "Historia clínica" es el único CTA de acento de esta
/// pantalla ("Editar" quedó demotado a `outline`, UI-SPEC Fase 3) — Plan
/// 03-04 inserta la línea de tiempo entre el encabezado y el botón "Nueva
/// consulta"; Plan 03-05 agrega la acción "Exportar PDF" en la barra
/// superior (D-04: siempre exporta TODA la historia, nunca deshabilitada;
/// D-05: solo share sheet nativo, sin previsualización ni diálogo).
class MascotaDetailScreen extends ConsumerStatefulWidget {
  const MascotaDetailScreen({
    super.key,
    required this.mascotaId,
    required this.rutaBase,
  });

  final String mascotaId;
  final String rutaBase;

  @override
  ConsumerState<MascotaDetailScreen> createState() =>
      _MascotaDetailScreenState();
}

class _MascotaDetailScreenState extends ConsumerState<MascotaDetailScreen> {
  bool _subiendoFoto = false;
  bool _exportando = false;

  /// Exporta TODA la historia clínica del paciente a PDF y la entrega al
  /// share sheet nativo del sistema operativo (HIST-03, D-04, D-05) — sin
  /// pantalla de previsualización ni diálogo de confirmación. Nunca
  /// deshabilitada, ni siquiera sin consultas (D-04: un historial vacío
  /// también se exporta). Mientras `_exportando` es `true` el ícono se
  /// reemplaza por un spinner, así que un segundo toque no es posible.
  Future<void> _exportarPdf() async {
    if (_exportando) return;
    setState(() => _exportando = true);
    try {
      final mascota = await ref.read(mascotaProvider(widget.mascotaId).future);
      final consultas = await ref.read(
        consultasProvider(widget.mascotaId).future,
      );
      final bytes = await ref
          .read(historiaClinicaPdfServiceProvider)
          .generar(mascota: mascota, consultas: consultas);
      await ref.read(compartirPdfProvider)(
        bytes: bytes,
        filename: HistoriaClinicaPdfService.nombreArchivo(mascota.nombre),
      );
    } on ConsultaFailure {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No pudimos generar el PDF. Intenta de nuevo.'),
          ),
        );
      }
    } on MascotaFailure {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No pudimos generar el PDF. Intenta de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  /// Reemplaza la foto (D-05, camera-first): sube la nueva, actualiza
  /// `foto_path`, y solo entonces intenta borrar la anterior en su propio
  /// try/catch que ignora fallos (T-02-32) — perder el objeto viejo nunca
  /// es una pérdida de datos, así que nunca bloquea ni reporta error al
  /// vet. Sin diálogo de confirmación: reemplazar no es destructivo
  /// (UI-SPEC).
  Future<void> _cambiarFoto(Mascota mascota, FuenteFoto fuente) async {
    // Solo lectura: la hoja explicativa en vez de la captura (D-12).
    if (!await asegurarEscritura(
      context,
      ref,
      plan: ref.read(miPlanProvider).value,
    )) {
      return;
    }
    if (!mounted) return;
    final capturador = ref.read(capturadorFotoProvider);
    final bytes = await capturador(context, fuente);
    if (bytes == null || !mounted) return;

    final refrescar = ref.read(refrescarFichasProvider);
    setState(() => _subiendoFoto = true);
    try {
      final path = await ref
          .read(mascotaFotoDatasourceProvider)
          .upload(
            clinicaId: mascota.clinicaId,
            mascotaId: widget.mascotaId,
            bytes: bytes,
          );
      await ref
          .read(mascotaRepositoryProvider)
          .actualizarFotoPath(widget.mascotaId, path);

      final fotoAnterior = mascota.fotoPath;
      if (fotoAnterior != null) {
        try {
          await ref.read(mascotaFotoDatasourceProvider).eliminar(fotoAnterior);
        } catch (_) {
          // Best-effort (T-02-32): el objeto anterior puede quedar
          // huérfano, pero nunca bloquea el flujo ni se le reporta al vet.
        }
      }

      refrescar.trasEditarMascota(mascota);
    } on MascotaFailure catch (e) {
      if (mounted && await manejarLimitePlan(context, ref, e)) return;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No pudimos subir la foto. Intenta de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _subiendoFoto = false);
    }
  }

  Future<void> _abrirRegistrarPeso() async {
    if (!await asegurarEscritura(
      context,
      ref,
      plan: ref.read(miPlanProvider).value,
    )) {
      return;
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RegistrarPesoSheet(mascotaId: widget.mascotaId),
    );
  }

  /// Marca (con fecha y confirmación) o quita la marca de fallecida.
  Future<void> _cambiarFallecida(Mascota mascota) async {
    if (!await asegurarEscritura(
      context,
      ref,
      plan: ref.read(miPlanProvider).value,
    )) {
      return;
    }
    if (!mounted) return;
    DateTime? fecha;
    if (!mascota.fallecida) {
      final hoy = aBogota(ref.read(clockProvider)());
      final ultimo = DateTime(hoy.year, hoy.month, hoy.day);
      fecha = await showDatePicker(
        context: context,
        initialDate: ultimo,
        firstDate: mascota.fechaNacimiento ?? DateTime(2000),
        lastDate: ultimo,
        helpText: 'Fecha de fallecimiento',
      );
      if (fecha == null || !mounted) return;
    }
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          fecha == null
              ? '¿Quitar la marca de fallecida?'
              : '¿Marcar a ${mascota.nombre} como fallecida?',
        ),
        content: Text(
          fecha == null
              ? 'Volverá a recibir avisos de vacunas y podrás agendarle citas.'
              : 'Fecha: ${formatearFecha(fecha)}. No tendrá más avisos de '
                    'vacunas ni citas nuevas. Su historia se conserva. Si '
                    'tiene citas pendientes, cancélalas en la agenda.',
        ),
        actions: [
          AppButton(
            label: 'Volver',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            label: fecha == null ? 'Quitar marca' : 'Marcar',
            expand: false,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    final refrescar = ref.read(refrescarFichasProvider);
    try {
      await ref
          .read(mascotaRepositoryProvider)
          .marcarFallecida(widget.mascotaId, fecha);
      refrescar.trasEditarMascota(mascota);
    } on MascotaFailure catch (e) {
      if (!mounted || await manejarLimitePlan(context, ref, e)) return;
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mascotaAsync = ref.watch(mascotaProvider(widget.mascotaId));
    return Scaffold(
      appBar: AppTopBar(
        title: 'Paciente',
        actions: [
          if (_exportando)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'Exportar historia clínica a PDF',
              onPressed: mascotaAsync.hasValue ? _exportarPdf : null,
            ),
        ],
      ),
      body: mascotaAsync.when(
        data: (mascota) => _buildBody(context, mascota),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Text('No pudimos cargar la mascota. Intenta de nuevo.'),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, Mascota mascota) {
    final textTheme = Theme.of(context).textTheme;
    final fechaNacimiento = mascota.fechaNacimiento;
    final raza = mascota.raza;
    final rutaBase = widget.rutaBase;
    // Solo lectura (servidor): los controles de escritura conservan lugar,
    // variante y tamaño; solo cambian el ícono por el candado y la semántica.
    // Lo de lectura (historia, PDF, carné, compartir) no se toca (D-02).
    final puedeEscribir = ref.watch(puedeEscribirProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: MascotaFotoAvatar(
              fotoPath: mascota.fotoPath,
              size: 96,
              isUploading: _subiendoFoto,
              onTomarFoto: () => _cambiarFoto(mascota, FuenteFoto.camara),
              onElegirGaleria: () => _cambiarFoto(mascota, FuenteFoto.galeria),
              bloqueado: !puedeEscribir,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Text(
              mascota.nombre,
              style: textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          if (!mascota.fallecida)
            CarneBadge(mascotaId: widget.mascotaId, rutaBase: rutaBase),
          const SizedBox(height: AppSpacing.lg),
          _controlEscritura(
            puedeEscribir: puedeEscribir,
            label: 'Editar',
            icono: Icons.edit_outlined,
            variante: AppButtonVariant.outline,
            accion: () async {
              if (!await asegurarEscritura(
                context,
                ref,
                plan: ref.read(miPlanProvider).value,
              )) {
                return;
              }
              if (!context.mounted) return;
              unawaited(context.push('$rutaBase/editar'));
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          _FichaRow(label: 'Especie', valor: mascota.especie.etiqueta),
          _FichaRow(
            label: 'Raza',
            valor: (raza == null || raza.isEmpty) ? 'Sin registrar' : raza,
          ),
          _FichaRow(
            label: 'Fecha de nacimiento',
            valor: fechaNacimiento == null
                ? 'Sin registrar'
                : '${formatearFecha(fechaNacimiento)} · '
                      '${formatearEdad(mascota.edadEnAnios)}',
          ),
          if (mascota.fallecidaEn case final f?)
            _FichaRow(label: 'Falleció', valor: formatearFecha(f)),
          _FichaRow(
            label: 'Dueño',
            valor: mascota.duenoNombre ?? 'Sin registrar',
            onTapValor: mascota.duenoNombre == null
                ? null
                : () => context.push('/clientes/${mascota.duenoId}'),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Historial de peso', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          _HistorialPeso(mascotaId: widget.mascotaId),
          const SizedBox(height: AppSpacing.sm),
          _controlEscritura(
            puedeEscribir: puedeEscribir,
            label: 'Registrar peso',
            icono: Icons.add,
            variante: AppButtonVariant.text,
            expand: false,
            accion: _abrirRegistrarPeso,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Historia clínica', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          HistoriaClinicaTimeline(mascotaId: widget.mascotaId),
          const SizedBox(height: AppSpacing.md),
          _controlEscritura(
            puedeEscribir: puedeEscribir,
            label: 'Nueva consulta',
            icono: Icons.add,
            accion: () async {
              if (!await asegurarEscritura(
                context,
                ref,
                plan: ref.read(miPlanProvider).value,
              )) {
                return;
              }
              if (!context.mounted) return;
              unawaited(context.push('$rutaBase/consultas/nueva'));
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          CarneResumenSection(mascotaId: widget.mascotaId, rutaBase: rutaBase),
          const SizedBox(height: AppSpacing.sm),
          if (!mascota.fallecida)
            // `go` (no push): el destino vive en la rama Agenda del shell y,
            // al guardar, el formulario regresa a la AgendaScreen (D-07).
            _controlEscritura(
              puedeEscribir: puedeEscribir,
              label: 'Agendar cita',
              icono: Icons.event_outlined,
              variante: AppButtonVariant.outline,
              accion: () async {
                if (!await asegurarEscritura(
                  context,
                  ref,
                  plan: ref.read(miPlanProvider).value,
                )) {
                  return;
                }
                if (!context.mounted) return;
                context.go(
                  Uri(
                    path: '/agenda/nueva',
                    queryParameters: {
                      'clienteId': mascota.duenoId,
                      'mascotaId': mascota.id,
                    },
                  ).toString(),
                );
              },
            ),
          const SizedBox(height: AppSpacing.sm),
          _controlEscritura(
            puedeEscribir: puedeEscribir,
            label: mascota.fallecida
                ? 'Quitar marca de fallecida'
                : 'Marcar como fallecida',
            icono: mascota.fallecida ? Icons.undo : Icons.event_busy_outlined,
            variante: AppButtonVariant.text,
            accion: () => _cambiarFallecida(mascota),
          ),
        ],
      ),
    );
  }

  /// Botón de escritura de la ficha: mismo widget, variante y tamaño de
  /// siempre; en solo lectura solo cambia el ícono por el candado y la
  /// semántica anuncia "bloqueado, solo lectura" (UI-SPEC §6, sin atenuar).
  /// El toque siempre llama a [accion], que pre-verifica con
  /// `asegurarEscritura` y abre la hoja explicativa en vez de la acción.
  Widget _controlEscritura({
    required bool puedeEscribir,
    required String label,
    required IconData icono,
    required Future<void> Function() accion,
    AppButtonVariant variante = AppButtonVariant.primary,
    bool expand = true,
  }) {
    return ControlEscritura(
      puedeEscribir: puedeEscribir,
      label: label,
      onTap: accion,
      child: AppButton(
        label: label,
        icon: iconoEscritura(puedeEscribir, icono),
        variant: variante,
        expand: expand,
        onPressed: accion,
      ),
    );
  }
}

/// Fila de ficha de solo lectura: etiqueta a la izquierda, valor a la
/// derecha. Si [onTapValor] no es null, el valor se muestra con estilo de
/// enlace (color de acento) y es tocable — usado por la fila "Dueño".
class _FichaRow extends StatelessWidget {
  const _FichaRow({required this.label, required this.valor, this.onTapValor});

  final String label;
  final String valor;
  final VoidCallback? onTapValor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final valorWidget = Text(
      valor,
      style: onTapValor == null
          ? textTheme.bodyLarge
          : textTheme.bodyLarge?.copyWith(
              // Mismos tonos que textButtonTheme.
              color: ColoresTema.textoDinero(context),
              fontWeight: FontWeight.w600,
            ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: onTapValor == null
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: ColoresTema.textoSecundario(context),
              ),
            ),
          ),
          Expanded(
            child: onTapValor == null
                ? valorWidget
                : InkWell(
                    onTap: onTapValor,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.touchTarget,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        heightFactor: 1,
                        child: valorWidget,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Historial de peso (PAT-05): ordena de forma defensiva por
/// `registradoEn` descendente — nunca confía ciegamente en el orden que
/// entrega la fuente de datos. Filas simples separadas por [Divider], sin
/// ningún ícono/acción de editar o borrar (append-only).
class _HistorialPeso extends ConsumerWidget {
  const _HistorialPeso({required this.mascotaId});

  final String mascotaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pesosAsync = ref.watch(pesosProvider(mascotaId));
    final textTheme = Theme.of(context).textTheme;

    return pesosAsync.when(
      data: (pesos) {
        if (pesos.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Aún no hay pesos registrados', style: textTheme.bodyLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Usa “Registrar peso” para agregar el primero.',
                style: textTheme.bodyMedium?.copyWith(
                  color: ColoresTema.textoSecundario(context),
                ),
              ),
            ],
          );
        }

        final ordenados = List<PesoRegistro>.of(pesos)
          ..sort((a, b) => b.registradoEn.compareTo(a.registradoEn));

        return Column(
          children: [
            for (var i = 0; i < ordenados.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatearPeso(ordenados[i].pesoKg),
                      style: textTheme.bodyLarge,
                    ),
                    Text(
                      formatearFecha(ordenados[i].registradoEn),
                      style: textTheme.bodyMedium?.copyWith(
                        color: ColoresTema.textoSecundario(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Text(
        'No pudimos cargar el historial de peso. Intenta de nuevo.',
      ),
    );
  }
}

/// Hoja "Registrar peso" (PAT-05): un solo campo numérico — nunca edita ni
/// borra un registro existente (T-02-PESO). `parsearPeso` valida antes de
/// llamar al repositorio.
class _RegistrarPesoSheet extends ConsumerStatefulWidget {
  const _RegistrarPesoSheet({required this.mascotaId});

  final String mascotaId;

  @override
  ConsumerState<_RegistrarPesoSheet> createState() =>
      _RegistrarPesoSheetState();
}

class _RegistrarPesoSheetState extends ConsumerState<_RegistrarPesoSheet> {
  final _pesoCtrl = TextEditingController();
  String? _error;
  bool _guardando = false;

  @override
  void dispose() {
    _pesoCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    final peso = parsearPeso(_pesoCtrl.text);
    if (peso.error != null || peso.valor == null) {
      setState(() => _error = peso.error ?? 'Ingresa un peso válido en kg');
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      await ref
          .read(mascotaRepositoryProvider)
          .registrarPeso(widget.mascotaId, peso.valor!);
      ref.invalidate(pesosProvider(widget.mascotaId));
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Peso registrado')));
    } on MascotaFailure catch (e) {
      // Respaldo del servidor (LP004 con bandera vencida): la hoja explica y
      // el peso escrito queda en el campo.
      if (mounted && await manejarLimitePlan(context, ref, e)) return;
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Registrar peso',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Peso (kg)',
              controller: _pesoCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              errorText: _error,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Guardar',
              onPressed: _guardar,
              isLoading: _guardando,
            ),
          ],
        ),
      ),
    );
  }
}
