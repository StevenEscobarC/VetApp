import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/chips/app_filter_chip.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../../core/widgets/status/app_bloque_error.dart';
import '../../../client_portal/data/repositories/supabase_portal_cliente_repository.dart'
    show kErrorMisMascotas;
import '../../../client_portal/domain/mis_mascotas.dart';
import '../../../client_portal/domain/portal_failure.dart';
import '../../../client_portal/presentation/providers/portal_cliente_providers.dart';
import '../../data/repositories/supabase_directorio_repository.dart'
    show kErrorDetalle;
import '../../domain/clinica_directorio.dart';
import '../../domain/directorio_failure.dart';
import '../providers/directorio_providers.dart';
import '../widgets/contactar_clinica_sheet.dart';

/// Días hacia adelante que se pueden pedir (RESEARCH A4).
const int _kDiasVentana = 60;

/// Hora de Bogotá con la que se envía el día elegido: cualquier momento
/// dentro del día sirve, el repositorio manda solo `yyyy-mm-dd`.
const int _kHoraDelDia = 12;

/// Lado del círculo del estado sin mascotas (precedente Fase 7/8).
const double _kCirculo = 64;

/// Tamaño del icono en las líneas de validación (UI-SPEC §6).
const double _kIconoError = 16;

/// Tamaño del icono del error del servidor (como en `ResenaSheet`).
const double _kIconoErrorServidor = 20;

/// "Solicitar cita" (`/cliente/clinica/:id/solicitar`, D-08, UI-SPEC §6):
/// el dueño vinculado pide mascota, día preferido y franja; la clínica
/// confirma la hora. Solo ofrece sus mascotas en ESTA clínica y días de hoy
/// a hoy + 60 (T-09-34); el servidor vuelve a validar todo.
class SolicitudCitaScreen extends ConsumerStatefulWidget {
  const SolicitudCitaScreen({super.key, required this.clinicaId});

  final String clinicaId;

  @override
  ConsumerState<SolicitudCitaScreen> createState() =>
      _SolicitudCitaScreenState();
}

class _SolicitudCitaScreenState extends ConsumerState<SolicitudCitaScreen> {
  final _motivo = TextEditingController();
  final _fecha = TextEditingController();
  final _claveMascota = GlobalKey();
  final _claveFecha = GlobalKey();
  final _claveFranja = GlobalKey();

  String? _mascotaId;

  /// Día de Bogotá elegido como `DateTime.utc(y, m, d)`.
  DateTime? _dia;

  /// 'manana' o 'tarde'.
  String? _franja;
  bool _validar = false;
  bool _guardando = false;
  String? _errorServidor;

  @override
  void dispose() {
    _motivo.dispose();
    _fecha.dispose();
    super.dispose();
  }

  String? _mascotaEfectiva(List<MascotaCliente> mascotas) {
    if (mascotas.any((m) => m.id == _mascotaId)) return _mascotaId;
    return mascotas.length == 1 ? mascotas.first.id : null;
  }

  Future<void> _elegirFecha() async {
    final hoy = diaBogota(ref.read(clockProvider)());
    final desde = DateTime(hoy.year, hoy.month, hoy.day);
    final inicial = _dia == null
        ? desde
        : DateTime(_dia!.year, _dia!.month, _dia!.day);
    final elegido = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: desde,
      lastDate: DateTime(hoy.year, hoy.month, hoy.day + _kDiasVentana),
    );
    if (elegido == null || !mounted) return;
    setState(() {
      _dia = DateTime.utc(elegido.year, elegido.month, elegido.day);
      _fecha.text = fechaLarga(_dia!);
    });
  }

  Future<void> _enviar(String clinicaNombre, String? mascotaId) async {
    if (_guardando) return;
    setState(() {
      _validar = true;
      _errorServidor = null;
    });
    final primero = mascotaId == null
        ? _claveMascota
        : _dia == null
        ? _claveFecha
        : _franja == null
        ? _claveFranja
        : null;
    if (primero != null) {
      final ctx = primero.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx);
      return;
    }
    final dia = _dia!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _guardando = true);
    try {
      await ref
          .read(portalActionsProvider)
          .solicitar(
            mascotaId: mascotaId!,
            fecha: deBogota(dia.year, dia.month, dia.day, _kHoraDelDia),
            franja: _franja!,
            motivo: blancoANull(_motivo.text),
          );
      if (!mounted) return;
      context.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Solicitud enviada. $clinicaNombre te confirmará la hora.',
            ),
          ),
        );
    } on PortalFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorServidor = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final detalleAsync = ref.watch(clinicaDetalleProvider(widget.clinicaId));
    final gruposAsync = ref.watch(misMascotasProvider);
    final detalle = detalleAsync.value;
    final grupos = gruposAsync.value;

    final Widget cuerpo;
    if (detalle == null && detalleAsync.hasError) {
      final e = detalleAsync.error;
      final f = e is DirectorioFailure
          ? e
          : const DirectorioFailure(kErrorDetalle);
      cuerpo = _Bloque(
        child: AppBloqueError(
          mensaje: f.message,
          offline: f.sinConexion,
          cargando: detalleAsync.isLoading,
          onReintentar: () =>
              ref.invalidate(clinicaDetalleProvider(widget.clinicaId)),
        ),
      );
    } else if (grupos == null && gruposAsync.hasError) {
      final e = gruposAsync.error;
      final f = e is PortalFailure ? e : const PortalFailure(kErrorMisMascotas);
      cuerpo = _Bloque(
        child: AppBloqueError(
          mensaje: f.message,
          offline: f.sinConexion,
          cargando: gruposAsync.isLoading,
          onReintentar: () => ref.invalidate(misMascotasProvider),
        ),
      );
    } else if ((detalleAsync.isLoading && detalle == null) || grupos == null) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (detalle == null) {
      cuerpo = const _Bloque(child: _FueraDelDirectorio());
    } else {
      final mascotas = [
        for (final g in grupos)
          if (g.clinica.id == widget.clinicaId)
            ...g.mascotas.where((m) => m.fallecidaEn == null),
      ];
      cuerpo = mascotas.isEmpty
          ? _Bloque(child: _SinMascotas(clinica: detalle.clinica))
          : _formulario(context, detalle.clinica, mascotas);
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Solicitar cita'),
      body: cuerpo,
    );
  }

  Widget _formulario(
    BuildContext context,
    ClinicaDirectorio clinica,
    List<MascotaCliente> mascotas,
  ) {
    final t = Theme.of(context).textTheme;
    final mascotaId = _mascotaEfectiva(mascotas);

    Widget titulo(String texto) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(texto, style: t.labelLarge),
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          '${clinica.nombre} te confirmará la hora.',
          style: t.bodyLarge?.copyWith(
            color: ColoresTema.textoSecundario(context),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        KeyedSubtree(key: _claveMascota, child: titulo('Mascota')),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final m in mascotas)
              AppFilterChip(
                label: m.nombre,
                selected: mascotaId == m.id,
                onTap: _guardando
                    ? () {}
                    : () => setState(() => _mascotaId = m.id),
              ),
          ],
        ),
        if (_validar && mascotaId == null)
          const _LineaError('Elige la mascota.'),
        const SizedBox(height: AppSpacing.lg),
        KeyedSubtree(
          key: _claveFecha,
          child: AppTextField(
            label: 'Fecha preferida',
            controller: _fecha,
            readOnly: true,
            onTap: _guardando ? null : _elegirFecha,
            prefixIcon: Icons.event_outlined,
            hintText: 'Elige una fecha',
            errorText: _validar && _dia == null ? 'Elige una fecha.' : null,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        KeyedSubtree(key: _claveFranja, child: titulo('Franja')),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (valor, etiqueta) in const [
              ('manana', 'Mañana'),
              ('tarde', 'Tarde'),
            ])
              AppFilterChip(
                label: etiqueta,
                selected: _franja == valor,
                onTap: _guardando
                    ? () {}
                    : () => setState(() => _franja = valor),
              ),
          ],
        ),
        if (_validar && _franja == null)
          const _LineaError('Elige mañana o tarde.'),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Motivo (opcional)',
          controller: _motivo,
          hintText: 'Ej.: vacunas, control, está decaído',
          maxLines: 3,
          maxLength: 200,
          mostrarContador: true,
          textCapitalization: TextCapitalization.sentences,
          enabled: !_guardando,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_errorServidor != null) ...[
          _ErrorServidor(_errorServidor!),
          const SizedBox(height: AppSpacing.md),
        ],
        AppButton(
          label: 'Enviar solicitud',
          isLoading: _guardando,
          onPressed: () => _enviar(clinica.nombre, mascotaId),
        ),
      ],
    );
  }
}

/// Estado de bloque completo con el padding de la pantalla.
class _Bloque extends StatelessWidget {
  const _Bloque({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [child]);
}

/// Línea de validación bajo un grupo de chips (UI-SPEC §6).
class _LineaError extends StatelessWidget {
  const _LineaError(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final secundario = ColoresTema.textoSecundario(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.error_outline,
                size: _kIconoError,
                color: secundario,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                texto,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: secundario),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Error del servidor sobre el botón (como `ResenaSheet`, UI-SPEC §5.3).
class _ErrorServidor extends StatelessWidget {
  const _ErrorServidor(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final secundario = ColoresTema.textoSecundario(context);
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.error_outline,
              size: _kIconoErrorServidor,
              color: secundario,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              texto,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: secundario),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vinculado, pero sin mascotas a su nombre en esta clínica.
class _SinMascotas extends StatelessWidget {
  const _SinMascotas({required this.clinica});

  final ClinicaDirectorio clinica;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        const SizedBox(height: AppSpacing.xl),
        ExcludeSemantics(
          child: Container(
            width: _kCirculo,
            height: _kCirculo,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ColoresTema.superficieSuave(context),
            ),
            child: Icon(
              Icons.pets_outlined,
              size: AppSpacing.xl,
              color: ColoresTema.acentoFuerte(context),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Tu veterinario aún no tiene mascotas registradas a tu nombre en '
          'esta clínica.',
          textAlign: TextAlign.center,
          style: t.bodyLarge?.copyWith(
            color: ColoresTema.textoSecundario(context),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Contactar a la veterinaria',
          icon: Icons.chat_outlined,
          variant: AppButtonVariant.outline,
          onPressed: () => showContactarClinicaSheet(
            context,
            clinicaNombre: clinica.nombre,
            telefono: clinica.telefono,
          ),
        ),
      ],
    );
  }
}

class _FueraDelDirectorio extends StatelessWidget {
  const _FueraDelDirectorio();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl),
    child: Text(
      'Esta veterinaria ya no está en el directorio.',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: ColoresTema.textoSecundario(context),
      ),
    ),
  );
}
