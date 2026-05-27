import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfConverter {
  /// Converts a list of image paths to a PDF byte array.
  /// Reports real per-page progress via [onProgress] callback.
  static Future<Uint8List> imagesToPdf(
    List<String> imagePaths, {
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    bool fitPage = true,
    void Function(double progress)? onProgress,
  }) async {
    final total = imagePaths.length;
    final List<Uint8List> processedImages = [];

    // Phase 1: Pre-process each image in its own isolate (real per-page progress)
    for (int i = 0; i < total; i++) {
      final path = imagePaths[i];
      final jpegBytes = await Isolate.run(() async {
        final file = File(path);
        if (!await file.exists()) return null;

        final rawBytes = await file.readAsBytes();
        img.Image? decoded = img.decodeImage(rawBytes);
        if (decoded == null) return null;

        // Cap at A4 @ 300 DPI to avoid OOM
        if (decoded.width > 2480 || decoded.height > 3508) {
          decoded = img.copyResize(
            decoded,
            width: decoded.width > decoded.height ? 2480 : null,
            height: decoded.height >= decoded.width ? 3508 : null,
          );
        }

        return Uint8List.fromList(img.encodeJpg(decoded, quality: 85));
      });

      if (jpegBytes != null) {
        processedImages.add(jpegBytes);
      }

      // Report per-page progress (0.0 → 0.9 for image processing)
      onProgress?.call(((i + 1) / total) * 0.9);
    }

    // Phase 2: Build PDF document from pre-processed images
    final result = await Isolate.run(() {
      final document = pw.Document(compress: true);

      for (final jpegBytes in processedImages) {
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

    onProgress?.call(1.0);
    return result;
  }

  /// Converts a list of image paths → PDF with custom quality and real progress.
  static Future<Uint8List> imagesToPdfWithQuality(
    List<String> imagePaths, {
    String quality = 'high',
    String pageSize = 'a4',
    String orientation = 'portrait',
    void Function(double progress)? onProgress,
  }) async {
    final format = _getFormat(pageSize, orientation);
    final jpegQuality = quality == 'low'
        ? 50
        : quality == 'medium'
            ? 72
            : quality == 'original'
                ? 100
                : 85;

    final total = imagePaths.length;
    final List<Uint8List> processedImages = [];

    // Phase 1: Process images individually with real progress
    for (int i = 0; i < total; i++) {
      final path = imagePaths[i];
      final jpegBytes = await Isolate.run(() async {
        final file = File(path);
        if (!await file.exists()) return null;

        final rawBytes = await file.readAsBytes();
        img.Image? decoded = img.decodeImage(rawBytes);
        if (decoded == null) return null;

        if (decoded.width > 2480) {
          decoded = img.copyResize(decoded, width: 2480);
        }

        return Uint8List.fromList(
            img.encodeJpg(decoded, quality: jpegQuality));
      });

      if (jpegBytes != null) {
        processedImages.add(jpegBytes);
      }

      onProgress?.call(((i + 1) / total) * 0.9);
    }

    // Phase 2: Build PDF
    final result = await Isolate.run(() {
      final document = pw.Document(compress: true);

      for (final jpegBytes in processedImages) {
        document.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Center(
              child: pw.Image(pw.MemoryImage(jpegBytes),
                  fit: pw.BoxFit.contain),
            ),
          ),
        );
      }

      return document.save();
    });

    onProgress?.call(1.0);
    return result;
  }

  static PdfPageFormat _getFormat(String size, String orientation) {
    final landscape = orientation == 'landscape';
    switch (size.toLowerCase()) {
      case 'letter':
        return landscape
            ? PdfPageFormat.letter.landscape
            : PdfPageFormat.letter;
      case 'legal':
        return landscape ? PdfPageFormat.legal.landscape : PdfPageFormat.legal;
      case 'a5':
        return landscape ? PdfPageFormat.a5.landscape : PdfPageFormat.a5;
      default:
        return landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    }
  }
}
