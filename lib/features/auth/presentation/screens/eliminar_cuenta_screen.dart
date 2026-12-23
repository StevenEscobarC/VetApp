import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../domain/cierre_cuenta.dart';
import '../eliminar_cuenta_textos.dart';
import '../providers/cierre_cuenta_providers.dart';
import '../widgets/campo_contrasena.dart';

/// Eliminar la cuenta propia: dice qué se borra y qué se conserva según el
/// caso que calcula el servidor, y pide la contraseña. Sirve para el dueño,
/// el veterinario y el veterinario retirado. Al terminar, el router lleva a
/// `/cuenta-eliminada`.
class EliminarCuentaScreen extends ConsumerStatefulWidget {
  const EliminarCuentaScreen({super.key});

  @override
  ConsumerState<EliminarCuentaScreen> createState() =>
      _EliminarCuentaScreenState();
}

class _EliminarCuentaScreenState extends ConsumerState<EliminarCuentaScreen> {
  final _password = TextEditingController();
  bool _entiendo = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _ejecutar(Future<void> Function(CierreCuenta) accion) async {
    setState(() => _error = null);
    try {
      await accion(ref.read(cierreCuentaProvider.notifier));
    } on CierreFailure catch (e) {
      if (!mounted) return;
      // El equipo cambió desde que se leyó el resumen: se explica de nuevo.
      final cambio =
          e.motivo == MotivoCierre.adminUnico ||
          e.motivo == MotivoCierre.cierraClinica;
      if (cambio) ref.invalidate(resumenCuentaProvider);
      setState(() {
        _error = e.message;
        if (cambio) _entiendo = false;
        if (e.motivo == MotivoCierre.contrasenaReciente) _password.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fase = ref.watch(cierreCuentaProvider).fase;
    final enviando = fase == FaseCierre.enviando;
    final resumen = ref.watch(resumenCuentaProvider);
    ref.listen(resumenCuentaProvider, (_, siguiente) {
      if (siguiente.value?.caso == CasoCierre.cerrada) {
        unawaited(
          ref
              .read(cierreCuentaProvider.notifier)
              .terminar(const ResultadoCierre(accesoPendiente: true)),
        );
      }
    });

    return PopScope(
      canPop: !enviando,
      child: Scaffold(
        appBar: const AppTopBar(title: 'Eliminar cuenta'),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: fase == FaseCierre.incierta
                  ? _incierta()
                  : _contenido(resumen, enviando),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _incierta() => [
    const _Titulo('No sabemos si se eliminó'),
    const SizedBox(height: AppSpacing.sm),
    _Aviso(
      _error ??
          'Se perdió la conexión antes de confirmar. Compruébalo cuando tengas '
              'señal.',
    ),
    const SizedBox(height: AppSpacing.md),
    AppButton(
      label: 'Comprobar',
      onPressed: () => _ejecutar((c) => c.comprobar()),
    ),
  ];

  List<Widget> _contenido(AsyncValue<ResumenCuenta> estado, bool enviando) {
    final r = estado.value;
    if (r == null && estado.hasError) {
      final e = estado.error;
      // No usa AppBloqueError: pone mensaje y botón en una fila, que desborda
      // a 320 px con el texto al doble.
      return [
        _Aviso(
          e is CierreFailure
              ? e.message
              : 'No pudimos cargar los datos de tu cuenta. Intenta de nuevo.',
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: 'Reintentar',
          variant: AppButtonVariant.outline,
          isLoading: estado.isLoading,
          onPressed: () => ref.invalidate(resumenCuentaProvider),
        ),
      ];
    }
    if (r == null || r.caso == CasoCierre.cerrada) {
      return const [
        SizedBox(height: AppSpacing.xxl),
        Center(child: CircularProgressIndicator(semanticsLabel: 'Cargando')),
      ];
    }

    final bloques = [
      for (final b in bloquesCierre(r)) ...[
        AppCard(child: _Bloque(b)),
        const SizedBox(height: AppSpacing.md),
      ],
    ];
    if (r.caso == CasoCierre.adminUnico) {
      return [
        ...bloques,
        AppButton(
          label: 'Ir a Equipo',
          onPressed: () => context.go('/mas/equipo'),
        ),
      ];
    }

    final cierraClinica = r.caso == CasoCierre.cierraClinica;
    final listo =
        _password.text.isNotEmpty &&
        (!cierraClinica || _entiendo) &&
        !estado.isLoading;
    return [
      _Titulo(
        cierraClinica
            ? 'Vas a eliminar tu cuenta y cerrar la clínica'
            : 'Vas a eliminar tu cuenta',
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'Esto no se puede deshacer.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: AppSpacing.md),
      ...bloques,
      if (cierraClinica) ...[
        CheckboxListTile(
          value: _entiendo,
          onChanged: enviando
              ? null
              : (v) => setState(() => _entiendo = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text(
            confirmacionCierre(r),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      Text(
        'Para confirmar, escribe tu contraseña.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: AppSpacing.sm),
      CampoContrasena(
        controller: _password,
        enabled: !enviando,
        onChanged: (_) => setState(() => _error = null),
      ),
      const SizedBox(height: AppSpacing.md),
      if (_error != null) ...[
        _Aviso(_error!),
        const SizedBox(height: AppSpacing.md),
      ],
      AppButton(
        label: 'Eliminar mi cuenta',
        variant: AppButtonVariant.destructive,
        isLoading: enviando,
        onPressed: listo
            ? () => _ejecutar(
                (c) => c.eliminar(resumen: r, password: _password.text),
              )
            : null,
      ),
    ];
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(texto, style: Theme.of(context).textTheme.headlineSmall),
  );
}

/// Error junto al botón: con el teclado abierto, el inicio no se ve.
class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      texto,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: Theme.of(context).colorScheme.error,
      ),
    ),
  );
}

class _Bloque extends StatelessWidget {
  const _Bloque(this.bloque);

  final BloqueCierre bloque;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(bloque.titulo, style: textTheme.titleLarge),
        ),
        for (final punto in bloque.puntos)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Text(
                    '•',
                    style: textTheme.bodyLarge?.copyWith(
                      color: ColoresTema.textoSecundario(context),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(punto, style: textTheme.bodyLarge)),
              ],
            ),
          ),
      ],
    );
  }
}
