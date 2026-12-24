import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/utils/telefono_co.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../billing/presentation/cobros_rutas.dart';
import '../../../billing/presentation/widgets/cobrar_boton.dart';
import '../../../patients/domain/entities/mascota.dart';
import '../../../patients/presentation/providers/mascotas_providers.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../plan/presentation/widgets/control_escritura.dart';
import '../../domain/cliente_failure.dart';
import '../../domain/entities/cliente.dart';
import '../providers/clientes_providers.dart';
import '../providers/refrescar_fichas.dart';
import '../widgets/vinculacion_sheet.dart';

/// Ficha de cliente (CLI-02: ver/editar; CLI-04: sus mascotas; CLI-05: lado
/// veterinario de la vinculación de cuenta). Los campos siempre están
/// editables (sin un botón "Editar" separado — menos toques, per D-01) y
/// "Guardar cambios" es el único CTA con acento de la pantalla.
class ClienteDetailScreen extends ConsumerStatefulWidget {
  const ClienteDetailScreen({super.key, required this.clienteId});

  final String clienteId;

  @override
  ConsumerState<ClienteDetailScreen> createState() =>
      _ClienteDetailScreenState();
}

class _ClienteDetailScreenState extends ConsumerState<ClienteDetailScreen> {
  final _nombreCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  bool _telefonoTocado = false;
  final _correoCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();

  /// Cédula (D-24): solo dígitos mientras tiene el foco; sin foco se muestra
  /// con puntos de miles.
  final _cedulaCtrl = TextEditingController();
  final _cedulaFocus = FocusNode();

  /// Última versión guardada (o recién cargada), usada como base para medir
  /// si algo cambió y para conservar los campos no editables (perfilesId,
  /// código de vinculación) al construir el payload de `actualizar`.
  Cliente? _original;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _nombreCtrl,
      _telefonoCtrl,
      _correoCtrl,
      _direccionCtrl,
      _notasCtrl,
      _cedulaCtrl,
    ]) {
      controller.addListener(_onCamposCambiaron);
    }
    _cedulaFocus.addListener(_onFocoCedula);
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _telefonoCtrl.dispose();
    _correoCtrl.dispose();
    _direccionCtrl.dispose();
    _notasCtrl.dispose();
    _cedulaCtrl.dispose();
    _cedulaFocus.dispose();
    super.dispose();
  }

  void _onCamposCambiaron() => setState(() {});

  /// Con foco: solo dígitos para editar. Sin foco: con puntos si es válida.
  void _onFocoCedula() {
    final cedula = normalizarCedula(_cedulaCtrl.text);
    if (_cedulaFocus.hasFocus) {
      _cedulaCtrl.text = _cedulaCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    } else if (cedula.valor != null) {
      _cedulaCtrl.text = formatearCedula(cedula.valor!);
    }
    setState(() {});
  }

  String _cedulaParaMostrar(String? cedula) {
    if (cedula == null) return '';
    return _cedulaFocus.hasFocus ? cedula : formatearCedula(cedula);
  }

  String? get _errorCedula =>
      _cedulaFocus.hasFocus ? null : normalizarCedula(_cedulaCtrl.text).error;

  bool get _avisoTelefono =>
      _telefonoTocado && requiereAvisoTelefono(_telefonoCtrl.text);

  bool get _errorTelefono =>
      _telefonoTocado && telefonoSinDigitos(_telefonoCtrl.text);

  void _llenarControladores(Cliente cliente) {
    _nombreCtrl.text = cliente.nombre;
    _telefonoCtrl.text = cliente.telefono;
    _correoCtrl.text = cliente.email ?? '';
    _direccionCtrl.text = cliente.direccion ?? '';
    _notasCtrl.text = cliente.notas ?? '';
    _cedulaCtrl.text = _cedulaParaMostrar(cliente.cedula);
  }

  bool get _esDirty {
    final original = _original;
    if (original == null) return false;
    return _nombreCtrl.text != original.nombre ||
        _telefonoCtrl.text != original.telefono ||
        _correoCtrl.text != (original.email ?? '') ||
        _direccionCtrl.text != (original.direccion ?? '') ||
        _notasCtrl.text != (original.notas ?? '') ||
        _cedulaCambio(original);
  }

  bool _cedulaCambio(Cliente original) {
    final cedula = normalizarCedula(_cedulaCtrl.text);
    return cedula.error != null || cedula.valor != original.cedula;
  }

  bool get _correoValido {
    final correo = _correoCtrl.text.trim();
    return correo.isEmpty || correo.contains('@');
  }

  bool get _puedeGuardar =>
      _esDirty &&
      _nombreCtrl.text.trim().isNotEmpty &&
      telefonoGuardable(_telefonoCtrl.text) &&
      _correoValido &&
      normalizarCedula(_cedulaCtrl.text).error == null;

  Future<void> _guardar() async {
    final original = _original;
    if (original == null) return;
    if (!await asegurarEscritura(
      context,
      ref,
      plan: ref.read(miPlanProvider).value,
    )) {
      return;
    }
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final actualizado = Cliente(
      id: original.id,
      clinicaId: original.clinicaId,
      nombre: _nombreCtrl.text.trim(),
      telefono: normalizarTelefono(_telefonoCtrl.text).guardado,
      email: _correoCtrl.text.trim().isEmpty ? null : _correoCtrl.text.trim(),
      direccion: _direccionCtrl.text.trim().isEmpty
          ? null
          : _direccionCtrl.text.trim(),
      notas: _notasCtrl.text.trim().isEmpty ? null : _notasCtrl.text.trim(),
      cedula: normalizarCedula(_cedulaCtrl.text).valor,
      perfilesId: original.perfilesId,
      codigoVinculacion: original.codigoVinculacion,
      codigoExpiraEn: original.codigoExpiraEn,
      numeroMascotas: original.numeroMascotas,
    );

    final refrescar = ref.read(refrescarFichasProvider);
    try {
      final resultado = await ref
          .read(clienteRepositoryProvider)
          .actualizar(actualizado);
      refrescar.trasEditarCliente(original.id);
      if (!mounted) return;
      setState(() {
        _original = resultado;
        // Refleja el valor normalizado para que el formulario no quede
        // "sucio" tras guardar.
        _telefonoCtrl.text = resultado.telefono;
        _cedulaCtrl.text = _cedulaParaMostrar(resultado.cedula);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Cambios guardados')));
    } on ClienteFailure catch (e) {
      if (mounted && await manejarLimitePlan(context, ref, e)) return;
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clienteAsync = ref.watch(clienteProvider(widget.clienteId));
    final mascotasAsync = ref.watch(
      mascotasDeClienteProvider(widget.clienteId),
    );
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: const AppTopBar(title: 'Cliente'),
      body: clienteAsync.when(
        data: (cliente) {
          if (_original == null) {
            _original = cliente;
            _llenarControladores(cliente);
          }
          return _buildBody(context, textTheme, cliente, mascotasAsync);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Text('No pudimos cargar el cliente. Intenta de nuevo.'),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    TextTheme textTheme,
    Cliente cliente,
    AsyncValue<List<Mascota>> mascotasAsync,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(cliente.nombre, style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(label: 'Nombre *', controller: _nombreCtrl),
          const SizedBox(height: AppSpacing.md),
          Focus(
            onFocusChange: (tiene) {
              if (!tiene && !_telefonoTocado) {
                setState(() => _telefonoTocado = true);
              }
            },
            child: AppTextField(
              label: 'Teléfono *',
              controller: _telefonoCtrl,
              keyboardType: TextInputType.phone,
              helperText: _avisoTelefono || _errorTelefono
                  ? null
                  : 'Ej. 300 123 4567',
              errorText: _errorTelefono ? kErrorTelefonoSinDigitos : null,
            ),
          ),
          if (_avisoTelefono) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              kAvisoTelefono,
              style: textTheme.labelLarge?.copyWith(
                color: ColoresTema.textoAviso(context),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Correo',
            controller: _correoCtrl,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(label: 'Dirección', controller: _direccionCtrl),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Cédula (opcional)',
            controller: _cedulaCtrl,
            focusNode: _cedulaFocus,
            keyboardType: TextInputType.number,
            // Los puntos solo se ponen por código al perder el foco; lo que
            // se escribe o pega se reduce a dígitos antes del límite de 12.
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 12,
            helperText: 'Sale en las cuentas de cobro de este cliente.',
            errorText: _errorCedula,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(label: 'Notas', controller: _notasCtrl, maxLines: 3),
          const SizedBox(height: AppSpacing.md),
          if (_error != null) ...[
            Text(
              _error!,
              style: textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          _botonGuardar(context),
          const SizedBox(height: AppSpacing.xl),
          Text('Mascotas', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          _buildMascotas(mascotasAsync, textTheme),
          const SizedBox(height: AppSpacing.sm),
          _botonNuevaMascota(context),
          const SizedBox(height: AppSpacing.sm),
          // `go` (no push): el destino vive en la rama Agenda del shell (D-07).
          _botonAgendarCita(context),
          const SizedBox(height: AppSpacing.sm),
          // Venta de mostrador: cliente sin mascota (D-05). `push`: el
          // formulario es una ruta de nivel superior fuera del shell (G5).
          CobrarBoton(
            ruta: rutaNuevoCobro(clienteId: widget.clienteId),
            label: 'Nueva cuenta de cobro',
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildVinculacionRow(context, cliente),
        ],
      ),
    );
  }

  /// "Guardar cambios": único CTA con acento. En solo lectura conserva lugar,
  /// variante y tamaño; cambia el ícono por el candado, queda siempre
  /// tocable (no hay botones muertos) y al tocarlo abre la hoja de solo
  /// lectura sin llamar a `actualizar` (D-12).
  Widget _botonGuardar(BuildContext context) {
    final puedeEscribir = ref.watch(puedeEscribirProvider);

    Future<void> explicar() =>
        asegurarEscritura(context, ref, plan: ref.read(miPlanProvider).value);

    final boton = AppButton(
      label: 'Guardar cambios',
      icon: puedeEscribir ? null : iconoEscritura(puedeEscribir, Icons.save),
      onPressed: puedeEscribir ? (_puedeGuardar ? _guardar : null) : explicar,
      isLoading: _loading,
    );
    return ControlEscritura(
      puedeEscribir: puedeEscribir,
      label: 'Guardar cambios',
      onTap: explicar,
      child: boton,
    );
  }

  /// "Agendar cita": en solo lectura conserva lugar, variante y tamaño con
  /// candado y abre la hoja del plan en vez de ir al formulario (D-12).
  Widget _botonAgendarCita(BuildContext context) {
    final puedeEscribir = ref.watch(puedeEscribirProvider);

    Future<void> abrir() async {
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
          queryParameters: {'clienteId': widget.clienteId},
        ).toString(),
      );
    }

    return ControlEscritura(
      puedeEscribir: puedeEscribir,
      label: 'Agendar cita',
      onTap: abrir,
      child: AppButton(
        label: 'Agendar cita',
        icon: iconoEscritura(puedeEscribir, Icons.event_outlined),
        variant: AppButtonVariant.outline,
        onPressed: abrir,
      ),
    );
  }

  /// "Nueva mascota": pre-verifica el plan (50 pacientes en Gratis, solo
  /// lectura) antes de abrir el formulario. En solo lectura conserva lugar,
  /// variante y tamaño; solo cambia el ícono y la semántica (D-12).
  Widget _botonNuevaMascota(BuildContext context) {
    final puedeEscribir = ref.watch(puedeEscribirProvider);

    Future<void> abrir() async {
      final ok = await asegurarNuevoPaciente(
        context,
        ref,
        plan: ref.read(miPlanProvider).value,
      );
      if (!ok || !context.mounted) return;
      context.push('/clientes/${widget.clienteId}/nueva-mascota');
    }

    final boton = AppButton(
      label: 'Nueva mascota',
      icon: iconoEscritura(puedeEscribir, Icons.add),
      variant: AppButtonVariant.outline,
      onPressed: abrir,
    );
    if (puedeEscribir) return boton;
    return Semantics(
      button: true,
      label: semanticaEscritura(puedeEscribir, 'Nueva mascota'),
      onTap: abrir,
      excludeSemantics: true,
      child: boton,
    );
  }

  Widget _buildMascotas(
    AsyncValue<List<Mascota>> mascotasAsync,
    TextTheme textTheme,
  ) {
    return mascotasAsync.when(
      data: (mascotas) {
        if (mascotas.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Este cliente no tiene mascotas registradas',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Usa “Nueva mascota” para agregar la primera.',
                style: textTheme.bodyMedium?.copyWith(
                  color: ColoresTema.textoSecundario(context),
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            for (final mascota in mascotas) ...[
              AppCard(
                onTap: () => context.push(
                  '/clientes/${widget.clienteId}/mascotas/${mascota.id}',
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pets),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(mascota.nombre, style: textTheme.bodyLarge),
                    ),
                    Text(
                      mascota.fallecida
                          ? '${mascota.especie.etiqueta} · Falleció'
                          : mascota.especie.etiqueta,
                      style: textTheme.bodyMedium?.copyWith(
                        color: ColoresTema.textoSecundario(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) =>
          const Text('No pudimos cargar la lista. Intenta de nuevo.'),
    );
  }

  Widget _buildVinculacionRow(BuildContext context, Cliente cliente) {
    if (cliente.tieneVinculacion) {
      return AppCard(
        child: Row(
          children: [
            const Icon(Icons.verified_user_outlined),
            const SizedBox(width: AppSpacing.sm),
            const Text('Cuenta vinculada'),
          ],
        ),
      );
    }

    return AppCard(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => VinculacionSheet(
          clienteId: cliente.id,
          clienteNombre: cliente.nombre,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.link),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(child: Text('Vincular cuenta')),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
