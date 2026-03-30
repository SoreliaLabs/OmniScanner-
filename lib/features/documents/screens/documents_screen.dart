import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../shared/providers/documents_provider.dart';
import '../../../shared/widgets/shared_widgets.dart';

final _sortModeProvider = StateProvider<String>((ref) => 'date');
final _viewModeProvider = StateProvider<bool>((ref) => false); // false=list, true=grid

class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docs = ref.watch(filteredDocumentsProvider);
    final sortMode = ref.watch(_sortModeProvider);
    final isGrid = ref.watch(_viewModeProvider);
    final searchQuery = ref.watch(searchQueryProvider);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final sortedDocs = [...docs];
    if (sortMode == 'name') {
      sortedDocs.sort((a, b) => a.name.compareTo(b.name));
    } else if (sortMode == 'size') {
      sortedDocs.sort((a, b) => b.fileSizeBytes.compareTo(a.fileSizeBytes));
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            title: const Text('My Documents'),
            backgroundColor:
                isDark ? const Color(0xFF0A0A0F) : const Color(0xFFF8F9FF),
            actions: [
              IconButton(
                icon: Icon(
                    isGrid ? Iconsax.element_3 : Iconsax.element_4),
                onPressed: () =>
                    ref.read(_viewModeProvider.notifier).state = !isGrid,
              ),
              PopupMenuButton<String>(
                icon: const Icon(Iconsax.sort),
                onSelected: (v) =>
                    ref.read(_sortModeProvider.notifier).state = v,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'date', child: Text('Sort by Date')),
                  PopupMenuItem(value: 'name', child: Text('Sort by Name')),
                  PopupMenuItem(value: 'size', child: Text('Sort by Size')),
                ],
              ),
            ],
          ),

          // Search bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search documents…',
                  prefixIcon: const Icon(Iconsax.search_normal, size: 20),
                  suffixIcon: searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => ref
                              .read(searchQueryProvider.notifier)
                              .state = '',
                        )
                      : null,
                ),
                onChanged: (v) =>
                    ref.read(searchQueryProvider.notifier).state = v,
              ),
            ),
          ),

          if (sortedDocs.isEmpty)
            SliverFillRemaining(
              child: EmptyState(
                icon: Iconsax.document_text,
                title: searchQuery.isNotEmpty
                    ? 'Nothing found'
                    : 'No documents yet',
                subtitle: searchQuery.isNotEmpty
                    ? 'Try a different search term'
                    : 'Start scanning to create your first document.',
                buttonLabel: searchQuery.isEmpty ? 'Scan Now' : null,
                onButton: () => context.push('/camera'),
              ),
            )
          else if (isGrid)
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.72,
                ),
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _GridDocCard(
                    document: sortedDocs[i],
                    onTap: () =>
                        context.push('/viewer', extra: sortedDocs[i].pdfPath),
                  ).animate(delay: Duration(milliseconds: 40 * i)).fadeIn(),
                  childCount: sortedDocs.length,
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) {
                  final doc = sortedDocs[i];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Slidable(
                      endActionPane: ActionPane(
                        motion: const DrawerMotion(),
                        children: [
                          SlidableAction(
                            onPressed: (_) => Share.shareXFiles(
                              [XFile(doc.pdfPath)],
                              subject: doc.name,
                            ),
                            backgroundColor: const Color(0xFF6366F1),
                            foregroundColor: Colors.white,
                            icon: Iconsax.share,
                            label: 'Share',
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(14),
                              bottomLeft: Radius.circular(14),
                            ),
                          ),
                          SlidableAction(
                            onPressed: (_) =>
                                ref.read(documentsProvider.notifier)
                                    .deleteDocument(doc.id),
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            icon: Iconsax.trash,
                            label: 'Delete',
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(14),
                              bottomRight: Radius.circular(14),
                            ),
                          ),
                        ],
                      ),
                      child: DocCard(
                        document: doc,
                        onTap: () =>
                            context.push('/viewer', extra: doc.pdfPath),
                      ),
                    ),
                  ).animate(delay: Duration(milliseconds: 40 * i)).fadeIn().slideX(begin: 0.03);
                },
                childCount: sortedDocs.length,
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _GridDocCard extends StatelessWidget {
  final dynamic document;
  final VoidCallback onTap;

  const _GridDocCard({required this.document, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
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
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: colors.primary.withOpacity(0.08),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(15),
                    topRight: Radius.circular(15),
                  ),
                ),
                child: document.thumbnailPath != null
                    ? ClipRRect(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(15),
                          topRight: Radius.circular(15),
                        ),
                        child: Image.file(
                          File(document.thumbnailPath!),
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => Icon(
                            Iconsax.document_text5,
                            color: colors.primary,
                            size: 40,
                          ),
                        ),
                      )
                    : Center(
                        child: Icon(
                          Iconsax.document_text5,
                          color: colors.primary,
                          size: 40,
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    document.name,
                    style: Theme.of(context).textTheme.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${document.pageCount} pages • ${document.formattedSize}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withOpacity(0.4),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
