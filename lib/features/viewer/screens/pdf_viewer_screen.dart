import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'dart:io';

class PdfViewerScreen extends ConsumerStatefulWidget {
  final String pdfPath;
  const PdfViewerScreen({super.key, required this.pdfPath});

  @override
  ConsumerState<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends ConsumerState<PdfViewerScreen> {
  final PdfViewerController _pdfController = PdfViewerController();
  int _currentPage = 1;
  int _totalPages = 0;
  bool _showControls = true;

  @override
  void dispose() {
    _pdfController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _showControls
          ? AppBar(
              backgroundColor: Colors.black.withOpacity(0.85),
              foregroundColor: Colors.white,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('PDF Viewer', style: TextStyle(fontSize: 16)),
                  if (_totalPages > 0)
                    Text(
                      'Page $_currentPage of $_totalPages',
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white54),
                    ),
                ],
              ),
              leading: IconButton(
                icon: const Icon(Iconsax.arrow_left),
                onPressed: () => context.pop(),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Iconsax.share),
                  onPressed: () => Share.shareXFiles(
                    [XFile(widget.pdfPath)],
                    subject: 'Document',
                  ),
                ),
              ],
            )
          : null,
      body: GestureDetector(
        onTap: () => setState(() => _showControls = !_showControls),
        child: widget.pdfPath.isEmpty || !File(widget.pdfPath).existsSync()
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Iconsax.document_text, size: 64, color: Colors.white24),
                    SizedBox(height: 16),
                    Text(
                      'PDF file not found',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ],
                ),
              )
            : SfPdfViewer.file(
                File(widget.pdfPath),
                controller: _pdfController,
                onPageChanged: (detail) {
                  setState(() => _currentPage = detail.newPageNumber);
                },
                onDocumentLoaded: (detail) {
                  setState(() => _totalPages = detail.document.pages.count);
                },
              ),
      ),
      bottomNavigationBar: _showControls && _totalPages > 0
          ? Container(
              color: Colors.black.withOpacity(0.85),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Iconsax.arrow_left_2,
                          color: Colors.white),
                      onPressed: _currentPage > 1
                          ? () => _pdfController.previousPage()
                          : null,
                    ),
                    Text(
                      '$_currentPage / $_totalPages',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    IconButton(
                      icon: const Icon(Iconsax.arrow_right_3,
                          color: Colors.white),
                      onPressed: _currentPage < _totalPages
                          ? () => _pdfController.nextPage()
                          : null,
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}
