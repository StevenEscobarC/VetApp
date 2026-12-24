import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:vetapp/core/theme/app_typography.dart';

/// `main()` prohíbe descargar fuentes: si el tema usa una variante que no va
/// en la app, el texto saldría con otra letra sin que nada falle.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cada variante del tema va incluida en la app', () async {
    final assets = (await AssetManifest.loadFromAssetBundle(
      rootBundle,
    )).listAssets();
    final t = AppTypography.light;
    final familias = {
      for (final e in <TextStyle?>[
        t.displayLarge,
        t.displayMedium,
        t.displaySmall,
        t.headlineLarge,
        t.headlineMedium,
        t.headlineSmall,
        t.titleLarge,
        t.titleMedium,
        t.titleSmall,
        t.bodyLarge,
        t.bodyMedium,
        t.bodySmall,
        t.labelLarge,
        t.labelMedium,
        t.labelSmall,
      ])
        e!.fontFamily!,
    };
    const archivos = {'regular': 'Regular', '500': 'Medium', '600': 'SemiBold'};
    for (final f in familias) {
      final [nombre, variante] = f.split('_');
      expect(
        assets,
        contains('google_fonts/$nombre-${archivos[variante]}.ttf'),
        reason: f,
      );
    }
    expect(assets, contains('google_fonts/OFL.txt'));
  });

  test('los PDF (carné, cobros e historia clínica) usan las fuentes incluidas', () async {
    for (final cargar in [
      PdfGoogleFonts.caprasimoRegular,
      PdfGoogleFonts.figtreeRegular,
      PdfGoogleFonts.figtreeSemiBold,
    ]) {
      // Sin red, una fuente que falte cae a Helvetica.
      expect(await cargar(), isA<pw.TtfFont>());
    }
  });
}
