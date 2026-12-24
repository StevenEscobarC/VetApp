import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_spacing.dart';
import 'core/theme/app_theme.dart';
import 'features/appointments/presentation/providers/recordatorios_providers.dart';
import 'features/offline/presentation/providers/sincronizacion_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Las fuentes van en la app: nunca se piden a los servidores de Google.
  GoogleFonts.config.allowRuntimeFetching = false;
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseAnonKey);

  runApp(const ProviderScope(child: VetApp()));
}

class VetApp extends ConsumerWidget {
  const VetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Mantiene los recordatorios sincronizados durante toda la sesión.
    ref.watch(recordatoriosSyncProvider);
    // Sube lo registrado sin señal y mantiene la copia del celular.
    ref.watch(sincronizacionOfflineProvider);
    return MaterialApp.router(
      title: 'VetApp',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}

/// Rendered instead of [VetApp] when Supabase credentials are missing at
/// build time. No auth UI is shown without a real Supabase client — the
/// router never runs without a configured backend.
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: AppTheme.light,
    locale: const Locale('es', 'CO'),
    supportedLocales: const [Locale('es', 'CO'), Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    builder: (context, child) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Falta la configuración de Supabase.'),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Ejecuta: flutter run --dart-define-from-file=dart_define.json',
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
