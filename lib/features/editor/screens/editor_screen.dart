import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../../shared/providers/documents_provider.dart';
import '../../../shared/providers/stats_provider.dart';
import '../../../shared/models/document_model.dart';
import '../../converter/controllers/pdf_converter.dart';

// --- Providers ---
final _currentPageIndexProvider = StateProvider<int>((ref) => 0);
final _editedPagesProvider =
    StateNotifierProvider<_EditedPagesNotifier, List<_PageEdit>>(
        (ref) => _EditedPagesNotifier());
final _isBuildingProvider = StateProvider<bool>((ref) => false);
final _buildProgressProvider = StateProvider<double>((ref) => 0);
final _activeToolProvider = StateProvider<String?>((ref) => null);

// --- State ---
class _PageEdit {
  final String originalPath;
  String processedPath;
  int rotation;
  String filter;
  double brightness;
  double contrast;

  _PageEdit({
    required this.originalPath,
    required this.processedPath,
    this.rotation = 0,
    this.filter = 'original',
    this.brightness = 0,
    this.contrast = 1,
  });

  _PageEdit copyWith({
    String? processedPath,
    int? rotation,
    String? filter,
    double? brightness,
    double? contrast,
  }) =>
      _PageEdit(
        originalPath: originalPath,
        processedPath: processedPath ?? this.processedPath,
        rotation: rotation ?? this.rotation,
        filter: filter ?? this.filter,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
      );
}

class _EditedPagesNotifier extends StateNotifier<List<_PageEdit>> {
  _EditedPagesNotifier() : super([]);

  void init(List<String> paths) {
    state = paths
        .map((p) => _PageEdit(originalPath: p, processedPath: p))
        .toList();
  }

  void updatePage(int index, _PageEdit edit) {
    final list = [...state];
    list[index] = edit;
    state = list;
  }

  void rotatePage(int index) {
    final list = [...state];
    final page = list[index];
    list[index] = page.copyWith(rotation: (page.rotation + 90) % 360);
    state = list;
  }

  void setFilter(int index, String filter) {
    final list = [...state];
    list[index] = list[index].copyWith(filter: filter);
    state = list;
  }

  void setBrightness(int index, double value) {
    final list = [...state];
    list[index] = list[index].copyWith(brightness: value);
    state = list;
  }

  void setContrast(int index, double value) {
    final list = [...state];
    list[index] = list[index].copyWith(contrast: value);
    state = list;
  }

  void updateProcessedPath(int index, String newPath) {
    final list = [...state];
    list[index] = list[index].copyWith(processedPath: newPath);
    state = list;
  }
}

// --- Image Processing (runs in isolate) ---
class _ImageProcessRequest {
  final String imagePath;
  final int rotation;
  final String filter;
  final double brightness;
  final double contrast;

  _ImageProcessRequest({
    required this.imagePath,
    required this.rotation,
    required this.filter,
    required this.brightness,
    required this.contrast,
  });
}

/// Processes an image by applying rotation, filter, brightness and contrast.
/// Runs entirely inside an isolate for performance.
Future<Uint8List> _processImageInIsolate(_ImageProcessRequest req) async {
  return Isolate.run(() async {
    final file = File(req.imagePath);
    final bytes = await file.readAsBytes();
    img.Image? image = img.decodeImage(bytes);
    if (image == null) return bytes;

    // Apply rotation
    if (req.rotation != 0) {
      image = img.copyRotate(image, angle: req.rotation);
    }

    // Apply filter
    switch (req.filter) {
      case 'bw':
        image = img.grayscale(image);
        break;
      case 'sepia':
        image = _applySepiaFilter(image);
        break;
      case 'enhance':
        image = img.adjustColor(image, contrast: 1.25);
        break;
    }

    // Apply brightness & contrast adjustments
    if (req.brightness != 0 || req.contrast != 1) {
      image = img.adjustColor(
        image,
        brightness: req.brightness,
        contrast: req.contrast,
      );
    }

    return Uint8List.fromList(img.encodeJpg(image, quality: 92));
  });
}

/// Applies a sepia tone using the standard matrix transformation.
img.Image _applySepiaFilter(img.Image src) {
  final result = img.Image.from(src);
  for (final pixel in result) {
    final r = pixel.r.toDouble();
    final g = pixel.g.toDouble();
    final b = pixel.b.toDouble();
    pixel
      ..r = ((0.393 * r + 0.769 * g + 0.189 * b).clamp(0, 255)).toInt()
      ..g = ((0.349 * r + 0.686 * g + 0.168 * b).clamp(0, 255)).toInt()
      ..b = ((0.272 * r + 0.534 * g + 0.131 * b).clamp(0, 255)).toInt();
  }
  return result;
}

// --- Screen ---
class EditorScreen extends ConsumerStatefulWidget {
  final List<String> imagePaths;
  const EditorScreen({super.key, required this.imagePaths});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(_editedPagesProvider.notifier).init(widget.imagePaths);
      ref.read(_activeToolProvider.notifier).state = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(_editedPagesProvider);
    final currentIndex = ref.watch(_currentPageIndexProvider);
    final isBuilding = ref.watch(_isBuildingProvider);
    final buildProgress = ref.watch(_buildProgressProvider);
    final colors = Theme.of(context).colorScheme;

    if (pages.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final currentPage = pages[currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          'Page ${currentIndex + 1} of ${pages.length}',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        leading: IconButton(
          icon: const Icon(Iconsax.arrow_left),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton(
            onPressed: isBuilding ? null : () => _buildPdf(context),
            child: isBuilding
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(buildProgress * 100).toInt()}%',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  )
                : Text(
                    'Save PDF',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Image preview
          Expanded(
            child: InteractiveViewer(
              child: Center(
                child: Transform.rotate(
                  angle: currentPage.rotation * math.pi / 180,
                  child: _buildFilteredImage(currentPage),
                ),
              ),
            ),
          ),

          // Page thumbnails strip
          if (pages.length > 1)
            SizedBox(
              height: 70,
              child: ListView.separated(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                scrollDirection: Axis.horizontal,
                itemCount: pages.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, index) => GestureDetector(
                  onTap: () {
                    ref.read(_currentPageIndexProvider.notifier).state = index;
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: index == currentIndex
                            ? colors.primary
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.file(
                        File(pages[index].processedPath),
                        width: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Tool bar
          _EditorToolbar(
            currentIndex: currentIndex,
            currentPage: currentPage,
            onCrop: () => _cropPage(currentIndex),
            onOcr: () => _navigateToOcr(currentIndex),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredImage(_PageEdit page) {
    return Image.file(
      File(page.processedPath),
      fit: BoxFit.contain,
      color: _filterColor(page.filter),
      colorBlendMode: _filterBlend(page.filter),
    );
  }

  Color? _filterColor(String filter) {
    switch (filter) {
      case 'bw':
        return Colors.grey;
      case 'sepia':
        return const Color(0xFFB8860B);
      case 'enhance':
        return Colors.white;
      default:
        return null;
    }
  }

  BlendMode? _filterBlend(String filter) {
    switch (filter) {
      case 'bw':
        return BlendMode.saturation;
      case 'sepia':
        return BlendMode.hue;
      case 'enhance':
        return BlendMode.luminosity;
      default:
        return null;
    }
  }

  /// Launch native crop UI using image_cropper.
  Future<void> _cropPage(int index) async {
    final pages = ref.read(_editedPagesProvider);
    final page = pages[index];

    final croppedFile = await ImageCropper().cropImage(
      sourcePath: page.processedPath,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Document',
          toolbarColor: const Color(0xFF6366F1),
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: const Color(0xFF6366F1),
          backgroundColor: Colors.black,
          dimmedLayerColor: Colors.black54,
          initAspectRatio: CropAspectRatioPreset.original,
          lockAspectRatio: false,
          cropStyle: CropStyle.rectangle,
        ),
        IOSUiSettings(
          title: 'Crop Document',
          doneButtonTitle: 'Apply',
          cancelButtonTitle: 'Cancel',
        ),
      ],
    );

    if (croppedFile != null) {
      ref
          .read(_editedPagesProvider.notifier)
          .updateProcessedPath(index, croppedFile.path);
    }
  }

  /// Navigate to OCR and handle the returned text.
  Future<void> _navigateToOcr(int index) async {
    final pages = ref.read(_editedPagesProvider);
    final result = await context.push<String>(
      '/ocr',
      extra: pages[index].processedPath,
    );
    // result contains the OCR text if user tapped Done
    // (we can use this to update the document later)
  }

  /// Bake all transformations (rotation, filter, brightness, contrast) into
  /// actual image bytes, then generate the final PDF.
  Future<void> _buildPdf(BuildContext context) async {
    ref.read(_isBuildingProvider.notifier).state = true;
    ref.read(_buildProgressProvider.notifier).state = 0;
    try {
      final pages = ref.read(_editedPagesProvider);
      final dir = await getApplicationDocumentsDirectory();
      final id = const Uuid().v4();
      final tempDir = Directory(p.join(dir.path, 'omniscanner', 'temp_$id'));
      await tempDir.create(recursive: true);

      // Phase 1: Bake transformations for each page
      final List<String> bakedPaths = [];
      for (int i = 0; i < pages.length; i++) {
        final page = pages[i];
        final needsProcessing = page.rotation != 0 ||
            page.filter != 'original' ||
            page.brightness != 0 ||
            page.contrast != 1;

        if (needsProcessing) {
          final processedBytes = await _processImageInIsolate(
            _ImageProcessRequest(
              imagePath: page.processedPath,
              rotation: page.rotation,
              filter: page.filter,
              brightness: page.brightness,
              contrast: page.contrast,
            ),
          );

          final outPath = p.join(tempDir.path, 'page_$i.jpg');
          await File(outPath).writeAsBytes(processedBytes);
          bakedPaths.add(outPath);
        } else {
          bakedPaths.add(page.processedPath);
        }

        ref.read(_buildProgressProvider.notifier).state =
            ((i + 1) / pages.length) * 0.5;
      }

      // Phase 2: Generate PDF from baked images
      final pdfPath = p.join(dir.path, 'omniscanner', '$id.pdf');
      await Directory(p.dirname(pdfPath)).create(recursive: true);

      final bytes = await PdfConverter.imagesToPdf(
        bakedPaths,
        onProgress: (progress) {
          ref.read(_buildProgressProvider.notifier).state =
              0.5 + (progress * 0.5);
        },
      );
      await File(pdfPath).writeAsBytes(bytes);

      // Create document model
      final doc = DocumentModel(
        name: 'Document ${DateTime.now().millisecondsSinceEpoch}',
        pdfPath: pdfPath,
        pages: pages
            .map((pg) => DocumentPage(
                  imagePath: pg.processedPath,
                  rotation: pg.rotation,
                  filterApplied: pg.filter,
                ))
            .toList(),
        fileSizeBytes: await File(pdfPath).length(),
        thumbnailPath: bakedPaths.isNotEmpty ? bakedPaths.first : null,
      );

      await ref.read(documentsProvider.notifier).addDocument(doc);
      await ref.read(statsServiceProvider).incrementScans();

      // Cleanup temp dir
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}

      if (mounted) {
        context.pop();
        context.go('/documents');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('PDF saved successfully!'),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      ref.read(_isBuildingProvider.notifier).state = false;
      ref.read(_buildProgressProvider.notifier).state = 0;
    }
  }
}

// --- Toolbar ---
const _filters = [
  ('original', 'Original', Iconsax.image),
  ('bw', 'B&W', Iconsax.moon),
  ('sepia', 'Sepia', Iconsax.sun_1),
  ('enhance', 'Enhance', Iconsax.magic_star),
];

class _EditorToolbar extends ConsumerWidget {
  final int currentIndex;
  final _PageEdit currentPage;
  final VoidCallback onCrop;
  final VoidCallback onOcr;

  const _EditorToolbar({
    required this.currentIndex,
    required this.currentPage,
    required this.onCrop,
    required this.onOcr,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final activeTool = ref.watch(_activeToolProvider);

    return Container(
      color: const Color(0xFF0A0A0F),
      child: Column(
        children: [
          // Brightness/Contrast panel (shown when adjustments tool is active)
          if (activeTool == 'adjust')
            _AdjustmentPanel(
              currentIndex: currentIndex,
              brightness: currentPage.brightness,
              contrast: currentPage.contrast,
            ),

          // Filter strip
          SizedBox(
            height: 76,
            child: ListView.separated(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final (key, label, icon) = _filters[i];
                final selected = currentPage.filter == key;
                return GestureDetector(
                  onTap: () => ref
                      .read(_editedPagesProvider.notifier)
                      .setFilter(currentIndex, key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.primary.withOpacity(0.2)
                          : Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? colors.primary
                            : Colors.white.withOpacity(0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(icon,
                            size: 16,
                            color:
                                selected ? colors.primary : Colors.white54),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            color:
                                selected ? colors.primary : Colors.white54,
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // Actions row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ToolBtn(
                  icon: Iconsax.rotate_left,
                  label: 'Rotate',
                  onTap: () => ref
                      .read(_editedPagesProvider.notifier)
                      .rotatePage(currentIndex),
                ),
                _ToolBtn(
                  icon: Iconsax.crop,
                  label: 'Crop',
                  onTap: onCrop,
                ),
                _ToolBtn(
                  icon: Iconsax.setting_4,
                  label: 'Adjust',
                  isActive: activeTool == 'adjust',
                  onTap: () {
                    ref.read(_activeToolProvider.notifier).state =
                        activeTool == 'adjust' ? null : 'adjust';
                  },
                ),
                _ToolBtn(
                  icon: Iconsax.text,
                  label: 'OCR',
                  onTap: onOcr,
                ),
                _ToolBtn(
                  icon: Iconsax.arrange_square_2,
                  label: 'Organize',
                  onTap: () {
                    final pages = ref.read(_editedPagesProvider);
                    context.push(
                      '/organizer',
                      extra:
                          pages.map((p) => p.processedPath).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Panel with Brightness and Contrast sliders.
class _AdjustmentPanel extends ConsumerWidget {
  final int currentIndex;
  final double brightness;
  final double contrast;

  const _AdjustmentPanel({
    required this.currentIndex,
    required this.brightness,
    required this.contrast,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: const BoxDecoration(
        color: Color(0xFF12121A),
        border: Border(
          bottom: BorderSide(color: Color(0xFF2A2A3E), width: 1),
        ),
      ),
      child: Column(
        children: [
          // Brightness slider
          Row(
            children: [
              const SizedBox(
                width: 70,
                child: Text(
                  'Brightness',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Icon(Iconsax.sun_1, size: 14, color: Colors.white38),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: colors.primary,
                    inactiveTrackColor: Colors.white12,
                    thumbColor: colors.primary,
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    value: brightness,
                    min: -100,
                    max: 100,
                    onChanged: (v) => ref
                        .read(_editedPagesProvider.notifier)
                        .setBrightness(currentIndex, v),
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  brightness.toInt().toString(),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          // Contrast slider
          Row(
            children: [
              const SizedBox(
                width: 70,
                child: Text(
                  'Contrast',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Icon(Iconsax.blend_2, size: 14, color: Colors.white38),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: colors.primary,
                    inactiveTrackColor: Colors.white12,
                    thumbColor: colors.primary,
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    value: contrast,
                    min: 0.5,
                    max: 2.0,
                    onChanged: (v) => ref
                        .read(_editedPagesProvider.notifier)
                        .setContrast(currentIndex, v),
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '${(contrast * 100).toInt()}%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  const _ToolBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon,
              color: isActive ? colors.primary : Colors.white, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isActive ? colors.primary : Colors.white70,
              fontSize: 11,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
