import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/captura_foto.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../../../core/widgets/inputs/app_text_field.dart';
import '../../../patients/presentation/providers/mascota_foto_providers.dart';
import '../../../plan/presentation/limite_plan_gate.dart';
import '../../../plan/presentation/providers/plan_providers.dart';
import '../../../plan/presentation/widgets/limite_plan_sheet.dart';
import '../../domain/clinica.dart';
import '../../domain/clinica_failure.dart';
import '../providers/clinica_providers.dart';
import '../providers/datos_clinica_providers.dart';
import '../widgets/clinica_logo.dart';

const _textoSoloAdmin =
    'Solo los administradores pueden cambiar los datos de la clínica.';

/// Más > Datos de la clínica (D-27): el administrador edita nombre, ciudad,
/// dirección, teléfono y logo; los demás veterinarios lo ven en solo lectura.
class DatosClinicaScreen extends ConsumerWidget {
  const DatosClinicaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinica = ref.watch(miClinicaProvider);
    final puedeEditar = ref.watch(puedeEditarClinicaProvider);
    return Scaffold(
      appBar: const AppTopBar(title: 'Datos de la clínica'),
      // El perfil se relee al volver a la app (4.1), p. ej. tras la galería o
      // la cámara, y eso recarga miClinicaProvider. Mostrar el esqueleto en
      // esa recarga desmontaría el formulario y perdería la vista previa del
      // logo y lo editado (G6): se conservan los datos previos.
      body: clinica.when(
        skipLoadingOnReload: true,
        skipError: true,
        loading: () => const _Esqueleto(),
        error: (_, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No pudimos cargar los datos de la clínica. Intenta de nuevo.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Reintentar',
                variant: AppButtonVariant.outline,
                onPressed: () => ref.invalidate(miClinicaProvider),
              ),
            ],
          ),
        ),
        data: (c) {
          if (c == null) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                'No pudimos cargar los datos de la clínica. Intenta de nuevo.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            );
          }
          return puedeEditar
              ? _Formulario(clinica: c)
              : _SoloLectura(clinica: c);
        },
      ),
    );
  }
}

class _Esqueleto extends StatelessWidget {
  const _Esqueleto();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.md),
    child: Column(
      children: [
        _Bloque(height: 96),
        SizedBox(height: AppSpacing.sm),
        _Bloque(height: 56),
        SizedBox(height: AppSpacing.sm),
        _Bloque(height: 56),
      ],
    ),
  );
}

class _SoloLectura extends StatelessWidget {
  const _SoloLectura({required this.clinica});

  final Clinica clinica;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget fila(String etiqueta, String valor) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: textTheme.labelLarge?.copyWith(
              color: ColoresTema.textoSecundario(context),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(valor.trim().isEmpty ? '—' : valor, style: textTheme.bodyLarge),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (clinica.logoPath != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: ClinicaLogo(logoPath: clinica.logoPath, size: 96),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        fila('Nombre de la clínica', clinica.nombre),
        fila('Ciudad', clinica.ciudad),
        fila('Dirección', clinica.direccion),
        fila('Teléfono', clinica.telefono),
        if (clinica.horario != null)
          fila('Horario de atención', clinica.horario!),
        if (clinica.comoPagar != null) fila('Cómo pagar', clinica.comoPagar!),
        const _TituloDirectorio(),
        const SizedBox(height: AppSpacing.sm),
        // Deshabilitado (onChanged null) pero con su valor: solo el
        // administrador lo cambia y el servidor rechaza a los demás (42501).
        _FilaDirectorio(valor: clinica.visibleEnDirectorio, onChanged: null),
        const SizedBox(height: AppSpacing.md),
        const _BotonResenas(),
        const SizedBox(height: AppSpacing.md),
        Text(
          _textoSoloAdmin,
          style: textTheme.labelLarge?.copyWith(
            color: ColoresTema.textoTenue(context),
          ),
        ),
      ],
    );
  }
}

class _Formulario extends ConsumerStatefulWidget {
  const _Formulario({required this.clinica});

  final Clinica clinica;

  @override
  ConsumerState<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends ConsumerState<_Formulario> {
  late final TextEditingController _nombre;
  late final TextEditingController _ciudad;
  late final TextEditingController _direccion;
  late final TextEditingController _telefono;
  late final TextEditingController _nit;
  late final TextEditingController _horario;
  late final TextEditingController _comoPagar;
  late Clinica _actual;
  late bool _visible;
  Uint8List? _preview;
  bool _quitar = false;
  bool _guardando = false;
  String? _errorNombre;
  String? _errorNit;
  String? _error;

  @override
  void initState() {
    super.initState();
    _actual = widget.clinica;
    _nombre = TextEditingController(text: _actual.nombre);
    _ciudad = TextEditingController(text: _actual.ciudad);
    _direccion = TextEditingController(text: _actual.direccion);
    _telefono = TextEditingController(text: _actual.telefono);
    _nit = TextEditingController(text: _nitParaMostrar(_actual.nit));
    _horario = TextEditingController(text: _actual.horario ?? '');
    _comoPagar = TextEditingController(text: _actual.comoPagar ?? '');
    _visible = _actual.visibleEnDirectorio;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _ciudad.dispose();
    _direccion.dispose();
    _telefono.dispose();
    _nit.dispose();
    _horario.dispose();
    _comoPagar.dispose();
    super.dispose();
  }

  static String _nitParaMostrar(String? nit) =>
      nit == null ? '' : formatearNit(nit);

  Future<void> _elegir(FuenteFoto fuente) async {
    final p = ref.read(miPlanProvider).value;
    final ok = await asegurarFuncionPro(context, ref, FuncionPro.logo, plan: p);
    if (!ok || !mounted) return;
    final bytes = await ref.read(capturadorFotoProvider)(context, fuente);
    if (bytes == null || !mounted) return;
    try {
      final recortado = await ref.read(recortadorCuadradoProvider)(bytes);
      if (!mounted) return;
      setState(() {
        _preview = recortado;
        _quitar = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = 'No pudimos procesar la imagen. Prueba con otra.',
      );
    }
  }

  Future<void> _guardar() async {
    if (_nombre.text.trim().isEmpty) {
      setState(() => _errorNombre = 'Escribe el nombre de la clínica.');
      return;
    }
    final nit = normalizarNit(_nit.text);
    if (nit.error != null) {
      setState(() => _errorNit = nit.error);
      return;
    }
    setState(() {
      _errorNombre = null;
      _errorNit = null;
      _error = null;
      _guardando = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final nueva = await ref
          .read(guardarDatosClinicaProvider)
          .call(
            actual: _actual,
            nombre: _nombre.text,
            ciudad: _ciudad.text,
            direccion: _direccion.text,
            telefono: _telefono.text,
            nuevoLogo: _preview,
            quitarLogo: _quitar,
            nit: nit.valor,
            visibleEnDirectorio: _visible,
            horario: _horario.text,
            comoPagar: _comoPagar.text,
          );
      messenger.showSnackBar(
        const SnackBar(content: Text('Datos de la clínica guardados')),
      );
      if (!mounted) return;
      setState(() {
        _actual = nueva;
        _nit.text = _nitParaMostrar(nueva.nit);
        _horario.text = nueva.horario ?? '';
        _comoPagar.text = nueva.comoPagar ?? '';
        _visible = nueva.visibleEnDirectorio;
        _preview = null;
        _quitar = false;
        _guardando = false;
      });
    } on ClinicaFailure catch (e) {
      if (mounted &&
          await manejarLimitePlan(context, ref, e, funcion: FuncionPro.logo)) {
        if (mounted) setState(() => _guardando = false);
        return;
      }
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _guardando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hayLogo = _preview != null || (!_quitar && _actual.logoPath != null);
    final logoPermitido =
        ref.watch(miPlanProvider).value?.logoPermitido ?? true;
    final logoGuardadoOculto =
        !logoPermitido &&
        _preview == null &&
        !_quitar &&
        _actual.logoPath != null;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Semantics(
          label: 'Logo de la clínica',
          container: true,
          child: Align(
            alignment: Alignment.centerLeft,
            child: hayLogo
                ? ClinicaLogo(
                    localBytes: _preview,
                    logoPath: _preview == null ? _actual.logoPath : null,
                    size: 96,
                  )
                : _AgregarLogo(
                    onTap: _guardando
                        ? null
                        : () => _elegir(FuenteFoto.galeria),
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Aparece en el carné de vacunación que compartes con los dueños.',
          style: textTheme.labelLarge?.copyWith(
            color: ColoresTema.textoTenue(context),
          ),
        ),
        if (!logoPermitido) ...[
          const SizedBox(height: AppSpacing.xs),
          const _PistaPlan(texto: 'El logo se muestra en Pro y Clínica.'),
        ],
        if (logoGuardadoOculto) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Guardado. Se mostrará cuando actives Pro o Clínica.',
            style: textTheme.labelLarge?.copyWith(
              color: ColoresTema.textoTenue(context),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            AppButton(
              label: 'Tomar foto',
              icon: Icons.photo_camera_outlined,
              variant: AppButtonVariant.outline,
              expand: false,
              onPressed: _guardando ? null : () => _elegir(FuenteFoto.camara),
            ),
            AppButton(
              label: 'Elegir de galería',
              variant: AppButtonVariant.text,
              expand: false,
              onPressed: _guardando ? null : () => _elegir(FuenteFoto.galeria),
            ),
            if (hayLogo)
              AppButton(
                label: 'Quitar logo',
                variant: AppButtonVariant.text,
                expand: false,
                onPressed: _guardando
                    ? null
                    : () => setState(() {
                        _preview = null;
                        _quitar = true;
                      }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Nombre de la clínica',
          controller: _nombre,
          errorText: _errorNombre,
          maxLength: 120,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Ciudad',
          controller: _ciudad,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Dirección',
          controller: _direccion,
          maxLength: 160,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Teléfono',
          controller: _telefono,
          keyboardType: TextInputType.phone,
          maxLength: 30,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Horario de atención (opcional)',
          controller: _horario,
          hintText: 'Lun a vie 8 a. m. – 6 p. m. · Sáb 9 a. m. – 1 p. m.',
          helperText:
              'Se muestra en el directorio. Si lo dejas vacío, no aparece.',
          maxLength: 200,
          maxLines: 3,
          mostrarContador: true,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'NIT o cédula (opcional)',
          controller: _nit,
          // Teclado de teléfono para que el guion quede a la mano.
          keyboardType: TextInputType.phone,
          maxLength: 15,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
            const _UnSoloGuion(),
          ],
          helperText: 'Aparece en tus cotizaciones y cuentas de cobro.',
          errorText: _errorNit,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          label: 'Cómo pagar (opcional)',
          controller: _comoPagar,
          hintText:
              'Llave Bre-B, Nequi o cuenta de ahorros y a nombre de quién',
          helperText:
              'Aparece en tus cuentas de cobro pendientes y en el mensaje de '
              'WhatsApp.',
          maxLength: 300,
          maxLines: 4,
          mostrarContador: true,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: AppSpacing.lg),
        const _TituloDirectorio(),
        const SizedBox(height: AppSpacing.sm),
        _FilaDirectorio(
          valor: _visible,
          // Parte del formulario: se guarda con "Guardar cambios".
          onChanged: _guardando ? null : (v) => setState(() => _visible = v),
        ),
        const SizedBox(height: AppSpacing.md),
        const _BotonResenas(),
        const SizedBox(height: AppSpacing.lg),
        if (_error != null) ...[
          Text(
            _error!,
            style: textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        AppButton(
          label: 'Guardar cambios',
          isLoading: _guardando,
          onPressed: _guardar,
        ),
      ],
    );
  }
}

class _TituloDirectorio extends StatelessWidget {
  const _TituloDirectorio();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text('Directorio', style: Theme.of(context).textTheme.headlineSmall),
  );
}

/// Para todo el equipo, también en solo lectura.
class _BotonResenas extends StatelessWidget {
  const _BotonResenas();

  @override
  Widget build(BuildContext context) => AppButton(
    label: 'Reseñas de tu clínica',
    variant: AppButtonVariant.outline,
    onPressed: () => context.push('/mas/clinica/resenas'),
  );
}

/// Fila "Mostrar mi clínica en el directorio" (D-05). `Switch` tematizado:
/// exención SW-01 justificada, mismo precedente que "A domicilio" en
/// cita_form_screen.dart. Con [onChanged] null queda deshabilitado (solo
/// lectura) y sigue mostrando [valor].
class _FilaDirectorio extends StatelessWidget {
  const _FilaDirectorio({required this.valor, required this.onChanged});

  final bool valor;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tenue = ColoresTema.textoTenue(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mostrar mi clínica en el directorio',
                        style: textTheme.bodyLarge,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Los dueños de mascotas podrán encontrarla, ver tus '
                        'datos de contacto y calificarla.',
                        style: textTheme.labelLarge?.copyWith(color: tenue),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Switch(value: valor, onChanged: onChanged),
              ],
            ),
          ),
        ),
        if (!valor) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tu clínica no aparece en el directorio. Tus clientes vinculados '
            'siguen viendo sus mascotas.',
            style: textTheme.labelLarge?.copyWith(color: tenue),
          ),
        ],
      ],
    );
  }
}

/// Rechaza el cambio si deja más de un guion (el del dígito de verificación).
class _UnSoloGuion extends TextInputFormatter {
  const _UnSoloGuion();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => '-'.allMatches(newValue.text).length > 1 ? oldValue : newValue;
}

/// Fila de pista del plan: candado + texto discreto.
class _PistaPlan extends StatelessWidget {
  const _PistaPlan({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        Icons.lock_outline,
        size: 16,
        color: ColoresTema.textoTenue(context),
      ),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: Text(
          texto,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: ColoresTema.textoTenue(context),
          ),
        ),
      ),
    ],
  );
}

class _AgregarLogo extends StatelessWidget {
  const _AgregarLogo({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 96,
    child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_photo_alternate_outlined),
          const SizedBox(height: AppSpacing.xs),
          Text('Agregar logo', style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    ),
  );
}

class _Bloque extends StatelessWidget {
  const _Bloque({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: BoxDecoration(
      color: ColoresTema.superficieSuave(context),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
    ),
  );
}
