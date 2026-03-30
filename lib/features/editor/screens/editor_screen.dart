import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../../shared/providers/documents_provider.dart';
import '../../../shared/models/document_model.dart';
import '../../converter/controllers/pdf_converter.dart';

// --- Providers ---
final _currentPageIndexProvider = StateProvider<int>((ref) => 0);
final _editedPagesProvider =
    StateNotifierProvider<_EditedPagesNotifier, List<_PageEdit>>(
        (ref) => _EditedPagesNotifier());
final _isBuildingProvider = StateProvider<bool>((ref) => false);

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
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(_editedPagesProvider);
    final currentIndex = ref.watch(_currentPageIndexProvider);
    final isBuilding = ref.watch(_isBuildingProvider);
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
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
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
                  angle: currentPage.rotation * 3.14159 / 180,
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
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
            currentFilter: currentPage.filter,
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

  Future<void> _buildPdf(BuildContext context) async {
    ref.read(_isBuildingProvider.notifier).state = true;
    try {
      final pages = ref.read(_editedPagesProvider);
      final paths = pages.map((p) => p.processedPath).toList();

      final dir = await getApplicationDocumentsDirectory();
      final id = const Uuid().v4();
      final pdfPath = p.join(dir.path, 'omniscanner', '$id.pdf');

      await Directory(p.dirname(pdfPath)).create(recursive: true);

      final bytes = await PdfConverter.imagesToPdf(paths);
      await File(pdfPath).writeAsBytes(bytes);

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
        thumbnailPath: paths.isNotEmpty ? paths.first : null,
      );

      await ref.read(documentsProvider.notifier).addDocument(doc);

      if (mounted) {
        context.pop();
        context.go('/documents');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('PDF saved successfully!'),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
  final String currentFilter;

  const _EditorToolbar({
    required this.currentIndex,
    required this.currentFilter,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      color: const Color(0xFF0A0A0F),
      child: Column(
        children: [
          // Filter strip
          SizedBox(
            height: 76,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                final (key, label, icon) = _filters[i];
                final selected = currentFilter == key;
                return GestureDetector(
                  onTap: () => ref
                      .read(_editedPagesProvider.notifier)
                      .setFilter(currentIndex, key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                            color: selected ? colors.primary : Colors.white54),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            color: selected ? colors.primary : Colors.white54,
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
                  onTap: () {},
                ),
                _ToolBtn(
                  icon: Iconsax.text,
                  label: 'OCR',
                  onTap: () {
                    final pages = ref.read(_editedPagesProvider);
                    context.push(
                      '/ocr',
                      extra: pages[currentIndex].processedPath,
                    );
                  },
                ),
                _ToolBtn(
                  icon: Iconsax.arrange_square_2,
                  label: 'Organize',
                  onTap: () {
                    final pages = ref.read(_editedPagesProvider);
                    context.push(
                      '/organizer',
                      extra: pages.map((p) => p.processedPath).toList(),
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

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ToolBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
