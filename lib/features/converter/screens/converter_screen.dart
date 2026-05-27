import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import '../../../shared/providers/documents_provider.dart';
import '../../../shared/providers/stats_provider.dart';
import '../../../shared/models/document_model.dart';
import '../controllers/pdf_converter.dart';

final _convQualityProvider = StateProvider<String>((ref) => 'high');
final _convPageSizeProvider = StateProvider<String>((ref) => 'a4');
final _convOrientationProvider = StateProvider<String>((ref) => 'portrait');
final _convProgressProvider = StateProvider<double?>((ref) => null);
final _convSelectedPathsProvider = StateProvider<List<String>>((ref) => []);

class ConverterScreen extends ConsumerWidget {
  const ConverterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality = ref.watch(_convQualityProvider);
    final pageSize = ref.watch(_convPageSizeProvider);
    final orientation = ref.watch(_convOrientationProvider);
    final progress = ref.watch(_convProgressProvider);
    final selectedPaths = ref.watch(_convSelectedPathsProvider);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            title: const Text('Converter'),
            backgroundColor:
                isDark ? const Color(0xFF0A0A0F) : const Color(0xFFF8F9FF),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Select files
                  _SectionCard(
                    title: 'Input Files',
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            final picker = ImagePicker();
                            final files = await picker.pickMultiImage();
                            if (files.isNotEmpty) {
                              ref
                                  .read(_convSelectedPathsProvider.notifier)
                                  .state = files.map((f) => f.path).toList();
                            }
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: colors.primary.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: colors.primary.withOpacity(0.3),
                                  style: BorderStyle.solid),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Iconsax.gallery_add,
                                    color: colors.primary),
                                const SizedBox(width: 10),
                                Text(
                                  selectedPaths.isEmpty
                                      ? 'Select images to convert'
                                      : '${selectedPaths.length} image${selectedPaths.length > 1 ? 's' : ''} selected',
                                  style: TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Quality
                  _SectionCard(
                    title: 'Quality',
                    child: _SegmentedRow(
                      options: const ['low', 'medium', 'high', 'original'],
                      labels: const ['Low', 'Medium', 'High', 'Original'],
                      selected: quality,
                      onSelect: (v) =>
                          ref.read(_convQualityProvider.notifier).state = v,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Page size
                  _SectionCard(
                    title: 'Page Size',
                    child: _SegmentedRow(
                      options: const ['a4', 'letter', 'legal', 'a5'],
                      labels: const ['A4', 'Letter', 'Legal', 'A5'],
                      selected: pageSize,
                      onSelect: (v) =>
                          ref.read(_convPageSizeProvider.notifier).state = v,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Orientation
                  _SectionCard(
                    title: 'Orientation',
                    child: _SegmentedRow(
                      options: const ['portrait', 'landscape'],
                      labels: const ['Portrait', 'Landscape'],
                      selected: orientation,
                      onSelect: (v) =>
                          ref.read(_convOrientationProvider.notifier).state = v,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Progress
                  if (progress != null) ...[
                    LinearPercentIndicator(
                      lineHeight: 8,
                      percent: progress.clamp(0.0, 1.0),
                      backgroundColor: colors.surfaceContainerHighest,
                      progressColor: colors.primary,
                      barRadius: const Radius.circular(4),
                      padding: EdgeInsets.zero,
                      animation: true,
                      animationDuration: 200,
                      animateFromLastPercent: true,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        '${(progress * 100).toInt()}% — Processing page by page…',
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Convert button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: selectedPaths.isEmpty || progress != null
                          ? null
                          : () => _convert(context, ref),
                      icon: const Icon(Iconsax.convert_3d_cube, size: 18),
                      label: Text(progress != null
                          ? 'Converting…'
                          : 'Convert to PDF'),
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

  Future<void> _convert(BuildContext context, WidgetRef ref) async {
    final paths = ref.read(_convSelectedPathsProvider);
    final quality = ref.read(_convQualityProvider);
    final pageSize = ref.read(_convPageSizeProvider);
    final orientation = ref.read(_convOrientationProvider);

    ref.read(_convProgressProvider.notifier).state = 0.0;

    try {
      final bytes = await PdfConverter.imagesToPdfWithQuality(
        paths,
        quality: quality,
        pageSize: pageSize,
        orientation: orientation,
        onProgress: (progress) {
          ref.read(_convProgressProvider.notifier).state = progress;
        },
      );

      final dir = await getApplicationDocumentsDirectory();
      final id = const Uuid().v4();
      final outPath = p.join(dir.path, 'omniscanner', '$id.pdf');
      await Directory(p.dirname(outPath)).create(recursive: true);
      await File(outPath).writeAsBytes(bytes);

      final doc = DocumentModel(
        name: 'Converted_${DateTime.now().millisecondsSinceEpoch}',
        pdfPath: outPath,
        pages: paths
            .map((path) => DocumentPage(imagePath: path))
            .toList(),
        fileSizeBytes: bytes.length,
        thumbnailPath: paths.isNotEmpty ? paths.first : null,
      );
      await ref.read(documentsProvider.notifier).addDocument(doc);

      // Increment conversion stats
      await ref.read(statsServiceProvider).incrementConversions();

      await Future.delayed(const Duration(milliseconds: 300));
      ref.read(_convProgressProvider.notifier).state = null;
      ref.read(_convSelectedPathsProvider.notifier).state = [];

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('PDF converted and saved!'),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            action: SnackBarAction(
              label: 'View',
              textColor: Colors.white,
              onPressed: () => context.push('/viewer', extra: outPath),
            ),
          ),
        );
      }
    } catch (e) {
      ref.read(_convProgressProvider.notifier).state = null;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Conversion error: $e')),
        );
      }
    }
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A28) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF2A2A3E) : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _SegmentedRow extends StatelessWidget {
  final List<String> options;
  final List<String> labels;
  final String selected;
  final ValueChanged<String> onSelect;

  const _SegmentedRow({
    required this.options,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: options.asMap().entries.map((e) {
        final isSelected = e.value == selected;
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelect(e.value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin:
                  EdgeInsets.only(right: e.key < options.length - 1 ? 6 : 0),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? colors.primary
                    : colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                labels[e.key],
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : colors.onSurface.withOpacity(0.6),
                  fontSize: 12,
                  fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
