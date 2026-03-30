import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfConverter {
  /// Converts a list of image paths to a PDF byte array.
  /// Runs in an isolate for memory safety on large images.
  static Future<Uint8List> imagesToPdf(
    List<String> imagePaths, {
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    bool fitPage = true,
  }) async {
    final result = await Isolate.run(() async {
      final document = pw.Document(compress: true);

      for (final path in imagePaths) {
        final file = File(path);
        if (!await file.exists()) continue;

        final rawBytes = await file.readAsBytes();
        // Decode and optionally downsample for memory safety
        img.Image? decoded = img.decodeImage(rawBytes);
        if (decoded == null) continue;

        // Cap at 2480×3508 (A4 @ 300 DPI) to avoid OOM
        if (decoded.width > 2480 || decoded.height > 3508) {
          decoded = img.copyResize(
            decoded,
            width: decoded.width > decoded.height ? 2480 : null,
            height: decoded.height >= decoded.width ? 3508 : null,
          );
        }

        final jpegBytes = Uint8List.fromList(img.encodeJpg(decoded, quality: 85));
        final pdfImage = pw.MemoryImage(jpegBytes);

        document.addPage(
          pw.Page(
            pageFormat: pageFormat,
            margin: pw.EdgeInsets.zero,
            build: (pw.Context ctx) {
              return pw.Center(
                child: pw.Image(
                  pdfImage,
                  fit: fitPage ? pw.BoxFit.contain : pw.BoxFit.fill,
                ),
              );
            },
          ),
        );
      }

      return document.save();
    });

    return result;
  }

  /// Converts a list of image paths → PDF with custom quality.
  static Future<Uint8List> imagesToPdfWithQuality(
    List<String> imagePaths, {
    String quality = 'high',
    String pageSize = 'a4',
    String orientation = 'portrait',
  }) {
    final format = _getFormat(pageSize, orientation);
    final jpegQuality = quality == 'low'
        ? 50
        : quality == 'medium'
            ? 72
            : quality == 'original'
                ? 100
                : 85;

    return Isolate.run(() async {
      final document = pw.Document(compress: true);

      for (final path in imagePaths) {
        final file = File(path);
        if (!await file.exists()) continue;

        final rawBytes = await file.readAsBytes();
        img.Image? decoded = img.decodeImage(rawBytes);
        if (decoded == null) continue;

        if (decoded.width > 2480) {
          decoded = img.copyResize(decoded, width: 2480);
        }

        final jpegBytes =
            Uint8List.fromList(img.encodeJpg(decoded, quality: jpegQuality));

        document.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Center(
              child: pw.Image(pw.MemoryImage(jpegBytes), fit: pw.BoxFit.contain),
            ),
          ),
        );
      }

      return document.save();
    });
  }

  static PdfPageFormat _getFormat(String size, String orientation) {
    final landscape = orientation == 'landscape';
    switch (size.toLowerCase()) {
      case 'letter':
        return landscape ? PdfPageFormat.letter.landscape : PdfPageFormat.letter;
      case 'legal':
        return landscape ? PdfPageFormat.legal.landscape : PdfPageFormat.legal;
      case 'a5':
        return landscape ? PdfPageFormat.a5.landscape : PdfPageFormat.a5;
      default:
        return landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    }
  }
}
