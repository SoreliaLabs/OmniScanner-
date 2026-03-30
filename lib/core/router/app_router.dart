import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/camera/screens/camera_screen.dart';
import '../../features/import/screens/import_screen.dart';
import '../../features/editor/screens/editor_screen.dart';
import '../../features/ocr/screens/ocr_screen.dart';
import '../../features/organizer/screens/organizer_screen.dart';
import '../../features/converter/screens/converter_screen.dart';
import '../../features/documents/screens/documents_screen.dart';
import '../../features/viewer/screens/pdf_viewer_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../shared/widgets/main_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            name: 'home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/documents',
            name: 'documents',
            builder: (context, state) => const DocumentsScreen(),
          ),
          GoRoute(
            path: '/converter',
            name: 'converter',
            builder: (context, state) => const ConverterScreen(),
          ),
          GoRoute(
            path: '/settings',
            name: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/camera',
        name: 'camera',
        builder: (context, state) => const CameraScreen(),
      ),
      GoRoute(
        path: '/import',
        name: 'import',
        builder: (context, state) => const ImportScreen(),
      ),
      GoRoute(
        path: '/editor',
        name: 'editor',
        builder: (context, state) {
          final imagePaths = state.extra as List<String>? ?? [];
          return EditorScreen(imagePaths: imagePaths);
        },
      ),
      GoRoute(
        path: '/ocr',
        name: 'ocr',
        builder: (context, state) {
          final imagePath = state.extra as String? ?? '';
          return OcrScreen(imagePath: imagePath);
        },
      ),
      GoRoute(
        path: '/organizer',
        name: 'organizer',
        builder: (context, state) {
          final paths = state.extra as List<String>? ?? [];
          return OrganizerScreen(imagePaths: paths);
        },
      ),
      GoRoute(
        path: '/viewer',
        name: 'viewer',
        builder: (context, state) {
          final pdfPath = state.extra as String? ?? '';
          return PdfViewerScreen(pdfPath: pdfPath);
        },
      ),
    ],
  );
});
