import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:reorderables/reorderables.dart';

final _selectedPathsProvider = StateProvider<List<String>>((ref) => []);

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _picker = ImagePicker();
  bool _isLoading = false;

  Future<void> _pickImages() async {
    setState(() => _isLoading = true);
    try {
      final files = await _picker.pickMultiImage(imageQuality: 95);
      if (files.isNotEmpty) {
        final paths = files.map((f) => f.path).toList();
        final existing = ref.read(_selectedPathsProvider);
        ref.read(_selectedPathsProvider.notifier).state = [...existing, ...paths];
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _proceed() {
    final paths = ref.read(_selectedPathsProvider);
    if (paths.isEmpty) return;
    ref.read(_selectedPathsProvider.notifier).state = [];
    context.pop();
    context.push('/editor', extra: paths);
  }

  @override
  Widget build(BuildContext context) {
    final paths = ref.watch(_selectedPathsProvider);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Files'),
        leading: IconButton(
          icon: const Icon(Iconsax.arrow_left),
          onPressed: () {
            ref.read(_selectedPathsProvider.notifier).state = [];
            context.pop();
          },
        ),
        actions: [
          if (paths.isNotEmpty)
            TextButton(
              onPressed: _proceed,
              child: Text(
                'Edit ${paths.length}',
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
          // Pick button
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: GestureDetector(
              onTap: _pickImages,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1A1A28) : colors.primary.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colors.primary.withOpacity(0.4),
                    style: BorderStyle.solid,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(Iconsax.gallery_add, size: 32, color: colors.primary),
                    const SizedBox(height: 8),
                    Text(
                      'Tap to select images',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'JPG, PNG, WEBP, HEIC',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onSurface.withOpacity(0.4),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (paths.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${paths.length} selected • drag to reorder',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withOpacity(0.5),
                        ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(_selectedPathsProvider.notifier).state = [],
                    child: const Text('Clear all'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableWrap(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                spacing: 10,
                runSpacing: 10,
                onReorder: (oldIndex, newIndex) {
                  final list = [...ref.read(_selectedPathsProvider)];
                  final item = list.removeAt(oldIndex);
                  list.insert(newIndex, item);
                  ref.read(_selectedPathsProvider.notifier).state = list;
                },
                children: paths.asMap().entries.map((e) {
                  return _ThumbCard(
                    key: ValueKey(e.value),
                    path: e.value,
                    index: e.key + 1,
                    onRemove: () {
                      final list = [...ref.read(_selectedPathsProvider)];
                      list.removeAt(e.key);
                      ref.read(_selectedPathsProvider.notifier).state = list;
                    },
                  );
                }).toList(),
              ),
            ),
          ] else
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Iconsax.document_upload,
                      size: 64,
                      color: colors.onSurface.withOpacity(0.15),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No files selected',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurface.withOpacity(0.3),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          // Bottom action
          if (paths.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _proceed,
                    icon: const Icon(Iconsax.edit_2, size: 18),
                    label: Text('Edit ${paths.length} image${paths.length > 1 ? 's' : ''}'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ThumbCard extends StatelessWidget {
  final String path;
  final int index;
  final VoidCallback onRemove;

  const _ThumbCard({
    super.key,
    required this.path,
    required this.index,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(path),
            width: 100,
            height: 130,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          bottom: 4,
          left: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ).animate().fadeIn().scale(begin: const Offset(0.9, 0.9));
  }
}
