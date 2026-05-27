
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../shared/providers/stats_provider.dart';

final _ocrTextProvider = StateProvider<String>((ref) => '');
final _ocrLoadingProvider = StateProvider<bool>((ref) => false);
final _ocrBlocksProvider =
    StateProvider<List<TextBlock>>((ref) => []);

class OcrScreen extends ConsumerStatefulWidget {
  final String imagePath;
  const OcrScreen({super.key, required this.imagePath});

  @override
  ConsumerState<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends ConsumerState<OcrScreen> {
  late TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runOcr());
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _runOcr() async {
    ref.read(_ocrLoadingProvider.notifier).state = true;
    try {
      final inputImage = InputImage.fromFilePath(widget.imagePath);
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final result = await recognizer.processImage(inputImage);
      await recognizer.close();

      ref.read(_ocrTextProvider.notifier).state = result.text;
      ref.read(_ocrBlocksProvider.notifier).state = result.blocks;
      _textController.text = result.text;

      // Increment OCR stats
      await ref.read(statsServiceProvider).incrementOcrScans();
    } catch (e) {
      ref.read(_ocrTextProvider.notifier).state = 'OCR failed: $e';
      _textController.text = 'OCR failed: $e';
    } finally {
      ref.read(_ocrLoadingProvider.notifier).state = false;
    }
  }

  Future<void> _copyToClipboard() async {
    final text = _textController.text;
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Text copied to clipboard!'),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Future<void> _exportAsText() async {
    final text = _textController.text;
    if (text.isEmpty) return;
    // Share as plain text via clipboard for now
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Text exported to clipboard!'),
          backgroundColor: const Color(0xFF6366F1),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(_ocrLoadingProvider);
    final ocrText = ref.watch(_ocrTextProvider);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('OCR · Text Recognition'),
        leading: IconButton(
          icon: const Icon(Iconsax.arrow_left),
          onPressed: () {
            // Return the OCR text to the caller
            context.pop(_textController.text);
          },
        ),
        actions: [
          if (ocrText.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Iconsax.export_1),
              tooltip: 'Export text',
              onPressed: _exportAsText,
            ),
            IconButton(
              icon: const Icon(Iconsax.copy),
              tooltip: 'Copy text',
              onPressed: _copyToClipboard,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          // Image with overlay
          SizedBox(
            height: 240,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(widget.imagePath),
                  fit: BoxFit.cover,
                ),
                if (isLoading)
                  Container(
                    color: Colors.black54,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 12),
                          Text(
                            'Analyzing text…',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Results
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : ocrText.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Iconsax.slash,
                              size: 48,
                              color: colors.onSurface.withOpacity(0.2),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No text detected',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                      color: colors.onSurface.withOpacity(0.4)),
                            ),
                          ],
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Iconsax.text,
                                    size: 16, color: colors.primary),
                                const SizedBox(width: 8),
                                Text(
                                  'Extracted Text',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(color: colors.primary),
                                ),
                                const Spacer(),
                                Text(
                                  '${ocrText.split(' ').length} words',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                          color: colors.onSurface
                                              .withOpacity(0.4)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1A1A28)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF2A2A3E)
                                        : Colors.grey.shade200,
                                  ),
                                ),
                                child: TextField(
                                  controller: _textController,
                                  maxLines: null,
                                  expands: true,
                                  style:
                                      Theme.of(context).textTheme.bodyMedium,
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    filled: false,
                                    isCollapsed: true,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(),
          ),

          // Action buttons
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _runOcr,
                      icon: const Icon(Iconsax.refresh, size: 16),
                      label: const Text('Re-scan'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: ocrText.isEmpty
                          ? null
                          : () => context.pop(_textController.text),
                      icon: const Icon(Iconsax.tick_circle, size: 16),
                      label: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
