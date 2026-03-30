import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:reorderables/reorderables.dart';
import 'package:flutter_animate/flutter_animate.dart';

final _orgPagesProvider = StateNotifierProvider<_OrgNotifier, List<String>>(
    (ref) => _OrgNotifier());

class _OrgNotifier extends StateNotifier<List<String>> {
  _OrgNotifier() : super([]);

  void init(List<String> paths) => state = List.from(paths);

  void reorder(int oldIndex, int newIndex) {
    final list = [...state];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = list;
  }

  void deletePage(int index) {
    final list = [...state];
    list.removeAt(index);
    state = list;
  }

  void duplicatePage(int index) {
    final list = [...state];
    list.insert(index + 1, list[index]);
    state = list;
  }
}

class OrganizerScreen extends ConsumerStatefulWidget {
  final List<String> imagePaths;
  const OrganizerScreen({super.key, required this.imagePaths});

  @override
  ConsumerState<OrganizerScreen> createState() => _OrganizerScreenState();
}

class _OrganizerScreenState extends ConsumerState<OrganizerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(_orgPagesProvider.notifier).init(widget.imagePaths);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(_orgPagesProvider);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('Organize Pages (${pages.length})'),
        leading: IconButton(
          icon: const Icon(Iconsax.arrow_left),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton(
            onPressed: pages.isEmpty
                ? null
                : () {
                    context.pop();
                    context.push('/editor', extra: pages);
                  },
            child: Text(
              'Done',
              style: TextStyle(
                  color: colors.primary, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Long-press to drag • Swipe left on a card to delete',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurface.withOpacity(0.4),
                  ),
            ),
          ),
          Expanded(
            child: pages.isEmpty
                ? Center(
                    child: Text('No pages',
                        style: Theme.of(context).textTheme.bodyMedium))
                : ReorderableWrap(
                    padding: const EdgeInsets.all(16),
                    spacing: 12,
                    runSpacing: 12,
                    onReorder: (old, nw) =>
                        ref.read(_orgPagesProvider.notifier).reorder(old, nw),
                    children: pages.asMap().entries.map((e) {
                      return _PageTile(
                        key: ValueKey(e.value + e.key.toString()),
                        path: e.value,
                        pageNumber: e.key + 1,
                        onDelete: () =>
                            ref.read(_orgPagesProvider.notifier).deletePage(e.key),
                        onDuplicate: () => ref
                            .read(_orgPagesProvider.notifier)
                            .duplicatePage(e.key),
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  final String path;
  final int pageNumber;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;

  const _PageTile({
    super.key,
    required this.path,
    required this.pageNumber,
    required this.onDelete,
    required this.onDuplicate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: colors.outline.withOpacity(0.3)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(path),
              width: 110,
              height: 150,
              fit: BoxFit.cover,
            ),
          ),
        ),
        // Page number badge
        Positioned(
          top: 6,
          left: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$pageNumber',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ),
        // Actions
        Positioned(
          top: 6,
          right: 6,
          child: Column(
            children: [
              _MiniBtn(icon: Icons.copy_rounded, onTap: onDuplicate),
              const SizedBox(height: 4),
              _MiniBtn(
                  icon: Icons.delete_rounded,
                  onTap: onDelete,
                  color: Colors.red),
            ],
          ),
        ),
      ],
    ).animate().fadeIn().scale(begin: const Offset(0.92, 0.92));
  }
}

class _MiniBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  const _MiniBtn({required this.icon, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.7),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 14, color: color ?? Colors.white),
      ),
    );
  }
}
