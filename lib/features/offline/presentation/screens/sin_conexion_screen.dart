import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/colores_tema.dart';
import '../../../../core/utils/formato_hora.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../../core/widgets/app_bar/app_top_bar.dart';
import '../../../../core/widgets/buttons/app_button.dart';
import '../../../../core/widgets/cards/app_card.dart';
import '../../domain/registro_pendiente.dart';
import '../providers/descarga_providers.dart';
import '../providers/offline_providers.dart';

/// Más > Trabajo sin conexión: guardar la clínica en el celular antes de salir
/// y ver qué falta por subir.
class SinConexionScreen extends ConsumerStatefulWidget {
  const SinConexionScreen({super.key});

  @override
  ConsumerState<SinConexionScreen> createState() => _SinConexionScreenState();
}

class _SinConexionScreenState extends ConsumerState<SinConexionScreen> {
  bool _subiendo = false;

  Future<void> _conAviso(Future<void> Function() accion) async {
    if (_subiendo) return;
    setState(() => _subiendo = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await accion();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No pudimos completar la acción. Intenta de nuevo.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  /// [accion] sube algo; si después aún queda algo esperando, lo dice.
  Future<void> _subir(Future<void> Function() accion) => _conAviso(() async {
    final messenger = ScaffoldMessenger.of(context);
    await accion();
    final quedan = (ref.read(pendientesProvider).value ?? const [])
        .where((r) => !r.rechazado)
        .length;
    if (quedan > 0) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Todavía no pudimos subirlo. Sigue guardado aquí y lo volvemos a '
            'intentar.',
          ),
        ),
      );
    }
  });

  Future<void> _descartar(RegistroPendiente r) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('¿Descartar este registro?'),
        content: Text(
          '${r.titulo} solo está en este celular. Si lo descartas, se pierde '
          'y no se puede recuperar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conservar'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (si != true) return;
    await _conAviso(
      () => ref.read(pendientesProvider.notifier).descartar(r.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final tenue = textos.bodyMedium?.copyWith(
      color: ColoresTema.textoSecundario(context),
    );
    final descarga = ref.watch(descargaProvider).value;
    final pendientes = ref.watch(pendientesProvider);
    final sinSenal = ref.watch(conexionProvider.select((c) => c.sinSenal));
    final lista = pendientes.value ?? const <RegistroPendiente>[];
    final ultima = descarga?.ultima;
    final enCurso = descarga?.enCurso ?? false;
    final total = descarga?.total ?? 0;

    return Scaffold(
      appBar: const AppTopBar(title: 'Trabajo sin conexión'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text('Antes de salir', style: textos.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            kIsWeb
                ? 'Guardar tus pacientes para verlos sin señal solo está '
                      'disponible en la app del celular.'
                : 'Guarda en este celular tus pacientes, su historia, sus '
                      'vacunas y la agenda de esta semana y la próxima. Al '
                      'abrir la app con señal, los pacientes con cita hoy, '
                      'mañana y pasado mañana se guardan solos.',
            style: tenue,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: enCurso ? 'Guardando...' : 'Guardar en este celular',
            icon: Icons.download_outlined,
            onPressed: kIsWeb || enCurso || sinSenal || descarga == null
                ? null
                : () =>
                      ref.read(descargaProvider.notifier).descargar(todo: true),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (enCurso) ...[
            LinearProgressIndicator(
              value: total == 0 ? null : descarga!.hechos / total,
              semanticsLabel: 'Guardando en este celular',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Deja la app abierta hasta que termine.', style: tenue),
          ] else ...[
            Text(
              [
                if (sinSenal) 'Necesitas señal para guardar.',
                ultima == null
                    ? 'Aún no has guardado todos tus pacientes.'
                    : 'Lo guardado dura 30 días. Última vez: '
                          '${fechaHoraCorta(aBogota(ultima))}',
              ].join(' '),
              style: tenue,
            ),
            if (descarga?.aviso case final aviso?) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                aviso,
                style: textos.bodyMedium?.copyWith(
                  color: ColoresTema.textoAviso(context),
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.xl),
          Text('Por subir', style: textos.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          if (pendientes.hasError)
            Text(
              'No pudimos leer lo que falta por subir. No cierres sesión y '
              'vuelve a abrir la app.',
              style: textos.bodyMedium?.copyWith(
                color: ColoresTema.textoAviso(context),
              ),
            )
          else if (lista.isEmpty)
            Text('Todo está al día.', style: tenue)
          else ...[
            Text(
              'Se sube cuando tengas la app abierta y con señal. Hasta entonces '
              'solo está en este celular.',
              style: tenue,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final r in lista) ...[
              _Registro(
                registro: r,
                onReintentar: _subiendo
                    ? null
                    : () => _subir(
                        () =>
                            ref.read(pendientesProvider.notifier).reintentar(r),
                      ),
                onDescartar: _subiendo ? null : () => _descartar(r),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (lista.any((r) => !r.rechazado))
              AppButton(
                label: 'Subir ahora',
                icon: Icons.cloud_upload_outlined,
                variant: AppButtonVariant.outline,
                isLoading: _subiendo,
                onPressed: () =>
                    _subir(ref.read(pendientesProvider.notifier).subir),
              ),
          ],
          const SizedBox(height: AppSpacing.xl),
          Text('Qué puedes hacer sin señal', style: textos.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Ver agenda, pacientes, clientes, historia y vacunas, y registrar '
            'consultas. Para crear pacientes o citas, registrar vacunas, '
            'cobrar o cambiar inventario necesitas conexión.',
            style: tenue,
          ),
        ],
      ),
    );
  }
}

class _Registro extends StatelessWidget {
  const _Registro({
    required this.registro,
    required this.onReintentar,
    required this.onDescartar,
  });

  final RegistroPendiente registro;
  final VoidCallback? onReintentar;
  final VoidCallback? onDescartar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final error = registro.error;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(registro.titulo, style: textos.bodyLarge),
          Text(
            fechaHoraCorta(aBogota(registro.creado)),
            style: textos.bodyMedium?.copyWith(
              color: ColoresTema.textoSecundario(context),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 16,
                  color: ColoresTema.iconoAviso(context),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    error,
                    style: textos.bodyMedium?.copyWith(
                      color: ColoresTema.textoAviso(context),
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                if (registro.params['p_mascota_id'] case final String id)
                  AppButton(
                    label: 'Ver en la historia',
                    variant: AppButtonVariant.text,
                    expand: false,
                    onPressed: () => context.go('/pacientes/$id'),
                  ),
                AppButton(
                  label: 'Reintentar',
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: onReintentar,
                ),
                AppButton(
                  label: 'Descartar',
                  variant: AppButtonVariant.text,
                  expand: false,
                  onPressed: onDescartar,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
