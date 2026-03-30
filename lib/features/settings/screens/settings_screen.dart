import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/providers/documents_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final docs = ref.watch(documentsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            title: const Text('Settings'),
            backgroundColor:
                isDark ? const Color(0xFF0A0A0F) : const Color(0xFFF8F9FF),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Appearance
                  _SettingsGroup(
                    title: 'Appearance',
                    children: [
                      _SettingsTile(
                        icon: Iconsax.moon,
                        iconColor: const Color(0xFF6366F1),
                        title: 'Dark Mode',
                        subtitle: themeMode == ThemeMode.dark
                            ? 'Enabled'
                            : 'Disabled',
                        trailing: Switch(
                          value: themeMode == ThemeMode.dark,
                          activeColor: colors.primary,
                          onChanged: (v) {
                            ref.read(themeModeProvider.notifier).state =
                                v ? ThemeMode.dark : ThemeMode.light;
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Output
                  _SettingsGroup(
                    title: 'Output Defaults',
                    children: [
                      _SettingsTile(
                        icon: Iconsax.document,
                        iconColor: const Color(0xFF10B981),
                        title: 'Default Format',
                        subtitle: 'PDF',
                        trailing: Icon(
                          Iconsax.arrow_right_3,
                          size: 16,
                          color: colors.onSurface.withOpacity(0.3),
                        ),
                        onTap: () {},
                      ),
                      _SettingsTile(
                        icon: Iconsax.image,
                        iconColor: const Color(0xFFF59E0B),
                        title: 'Output Quality',
                        subtitle: 'High',
                        trailing: Icon(
                          Iconsax.arrow_right_3,
                          size: 16,
                          color: colors.onSurface.withOpacity(0.3),
                        ),
                        onTap: () {},
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // OCR
                  _SettingsGroup(
                    title: 'OCR / Recognition',
                    children: [
                      _SettingsTile(
                        icon: Iconsax.translate,
                        iconColor: const Color(0xFF8B5CF6),
                        title: 'OCR Language',
                        subtitle: 'English + Spanish',
                        trailing: Icon(
                          Iconsax.arrow_right_3,
                          size: 16,
                          color: colors.onSurface.withOpacity(0.3),
                        ),
                        onTap: () {},
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Storage
                  _SettingsGroup(
                    title: 'Storage',
                    children: [
                      FutureBuilder<String>(
                        future: _getStorageInfo(),
                        builder: (ctx, snap) => _SettingsTile(
                          icon: Iconsax.folder,
                          iconColor: const Color(0xFFEF4444),
                          title: 'Storage Used',
                          subtitle: snap.data ?? 'Calculating…',
                        ),
                      ),
                      _SettingsTile(
                        icon: Iconsax.trash,
                        iconColor: Colors.red,
                        title: 'Clear Cache',
                        subtitle:
                            '${docs.length} document${docs.length != 1 ? 's' : ''}',
                        onTap: () => _showClearDialog(context, ref),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // About
                  _SettingsGroup(
                    title: 'About',
                    children: [
                      _SettingsTile(
                        icon: Iconsax.info_circle,
                        iconColor: const Color(0xFF6366F1),
                        title: 'OmniScanner',
                        subtitle: 'Version 1.0.0 • Sorelia Labs',
                      ),
                    ],
                  ),

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<String> _getStorageInfo() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final omniscanDir = Directory('${dir.path}/omniscanner');
      if (!await omniscanDir.exists()) return '0 MB';
      int total = 0;
      await for (final entity in omniscanDir.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      if (total < 1048576) return '${(total / 1024).toStringAsFixed(1)} KB';
      return '${(total / 1048576).toStringAsFixed(1)} MB';
    } catch (_) {
      return 'Unknown';
    }
  }

  void _showClearDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Clear all documents?'),
        content: const Text(
          'This will remove all saved documents from this app. PDF files already saved to your device will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final docs = ref.read(documentsProvider);
              for (final doc in docs) {
                await ref.read(documentsProvider.notifier).deleteDocument(doc.id);
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsGroup({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.4),
                  letterSpacing: 1.2,
                ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A28) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF2A2A3E) : Colors.grey.shade200,
            ),
          ),
          child: Column(
            children: children.asMap().entries.map((e) {
              return Column(
                children: [
                  e.value,
                  if (e.key < children.length - 1)
                    Divider(
                      height: 1,
                      indent: 56,
                      color: isDark
                          ? const Color(0xFF2A2A3E)
                          : Colors.grey.shade100,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(title, style: Theme.of(context).textTheme.bodyMedium),
      subtitle: Text(
        subtitle,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
            ),
      ),
      trailing: trailing,
    );
  }
}
