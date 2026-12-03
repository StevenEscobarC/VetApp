import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../../core/data/clock_provider.dart';
import '../../../../core/utils/zona_bogota.dart';
import '../../../clinic/presentation/providers/clinica_providers.dart';
import '../../../clinical_history/presentation/providers/historia_clinica_pdf_providers.dart';
import '../../data/services/carne_pdf_service.dart';
import '../../domain/entities/carne.dart';

final carnePdfServiceProvider = Provider<CarnePdfService>(
  (ref) => CarnePdfService(
    cargarFuenteDisplay: () => PdfGoogleFonts.caprasimoRegular(),
    cargarLogo: (path) =>
        ref.read(clinicaLogoDatasourceProvider).descargar(path),
  ),
);

/// Genera el PDF del carné y abre el menú nativo para compartirlo. Lo usan la
/// hoja "Compartir carné" del veterinario y el carné de solo lectura del
/// dueño (Fase 9), que no crea ni rota el enlace público. Propaga
/// `VacunaFailure`/`ConsultaFailure` para que cada pantalla muestre su aviso.
Future<void> compartirCarnePdf(WidgetRef ref, Carne carne) async {
  final ahora = ref.read(clockProvider)();
  final bytes = await ref
      .read(carnePdfServiceProvider)
      .generar(carne: carne, generadoEn: ahora);
  await ref.read(compartirPdfProvider)(
    bytes: bytes,
    filename: CarnePdfService.nombreArchivo(
      carne.mascotaNombre,
      aBogota(ahora),
    ),
  );
}
