import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/utils/formato.dart';
import '../../../clinic/domain/clinica.dart';
import '../../../patients/domain/entities/mascota.dart';
import '../../domain/consulta_failure.dart';
import '../../domain/entities/consulta.dart';
import 'historia_clinica_pdf_service.dart';

Future<({pw.Font regular, pw.Font bold})> _fuentesReales() async => (
  regular: await PdfGoogleFonts.figtreeRegular(),
  bold: await PdfGoogleFonts.figtreeSemiBold(),
);

/// Fórmula de UNA consulta en una hoja para el dueño: el tratamiento tal como
/// se escribió, quién lo indicó y espacio para firmar. No lleva diagnóstico ni
/// el resto de la historia: esos datos los decide compartir el veterinario con
/// el PDF completo.
class FormulaPdfService {
  FormulaPdfService({CargarFuentesPdf? cargarFuentes})
    : _cargarFuentes = cargarFuentes ?? _fuentesReales;

  final CargarFuentesPdf _cargarFuentes;

  static const _porEscribir = '____________________';

  /// Textos de la hoja en orden de lectura; [generar] pinta estos mismos.
  static ({
    List<String> clinica,
    List<String> paciente,
    String indicaciones,
    List<String> firma,
  })
  textos({
    required Mascota mascota,
    required Consulta consulta,
    required Clinica? clinica,
    required String veterinario,
    String? matricula,
  }) {
    final raza = blancoANull(mascota.raza);
    final peso = consulta.examenFisico.pesoKg;
    final ubicacion = [
      ?blancoANull(clinica?.direccion),
      ?blancoANull(clinica?.ciudad),
    ].join(' · ');
    final telefono = blancoANull(clinica?.telefono);
    return (
      clinica: [
        ?blancoANull(clinica?.nombre),
        if (ubicacion.isNotEmpty) ubicacion,
        if (telefono != null) 'Tel. $telefono',
      ],
      paciente: [
        'Fecha: ${formatearFecha(consulta.fecha)}',
        'Paciente: ${mascota.nombre}',
        [
          mascota.especie.etiqueta,
          ?raza,
          if (peso != null) formatearPeso(peso),
        ].join(' · '),
        if (mascota.duenoNombre != null) 'Dueño: ${mascota.duenoNombre}',
      ],
      indicaciones: consulta.tratamiento.trim(),
      firma: [
        'Dr(a). ${veterinario.trim()}',
        'Matrícula profesional: ${blancoANull(matricula) ?? _porEscribir}',
      ],
    );
  }

  Future<Uint8List> generar({
    required Mascota mascota,
    required Consulta consulta,
    required Clinica? clinica,
    required String veterinario,
    String? matricula,
  }) async {
    try {
      final fuentes = await _cargarFuentes();
      final bold = pw.TextStyle(font: fuentes.bold);
      final t = textos(
        mascota: mascota,
        consulta: consulta,
        clinica: clinica,
        veterinario: veterinario,
        matricula: matricula,
      );
      final doc = pw.Document(
        theme: pw.ThemeData.withFont(base: fuentes.regular, bold: fuentes.bold),
      );
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(32),
          footer: (c) => c.pagesCount < 2
              ? pw.SizedBox()
              : pw.Text('Página ${c.pageNumber} de ${c.pagesCount}'),
          build: (_) => [
            for (final (i, l) in t.clinica.indexed)
              pw.Text(
                textoParaPdf(l),
                style: i == 0 ? bold.copyWith(fontSize: 14) : null,
              ),
            pw.SizedBox(height: 10),
            pw.Text(
              'Fórmula médica veterinaria',
              style: bold.copyWith(fontSize: 16),
            ),
            pw.Divider(),
            for (final l in t.paciente) pw.Text(textoParaPdf(l)),
            pw.SizedBox(height: 14),
            pw.Text('Indicaciones', style: bold),
            pw.SizedBox(height: 4),
            // `span`: un texto largo sigue en la página siguiente.
            pw.Text(
              textoParaPdf(t.indicaciones),
              overflow: pw.TextOverflow.span,
            ),
            pw.SizedBox(height: 56),
            pw.Container(width: 180, height: 0.8, color: PdfColors.black),
            pw.SizedBox(height: 4),
            for (final l in t.firma) pw.Text(textoParaPdf(l)),
          ],
        ),
      );
      return await doc.save();
    } catch (_) {
      throw const ConsultaFailure(
        'No pudimos generar el PDF. Intenta de nuevo.',
      );
    }
  }

  static String nombreArchivo(String nombreMascota) =>
      HistoriaClinicaPdfService.nombreArchivo(
        nombreMascota,
      ).replaceFirst('historia_clinica_', 'formula_');
}
