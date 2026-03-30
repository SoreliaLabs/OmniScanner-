import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';

final _cameraControllerProvider =
    StateProvider<CameraController?>((ref) => null);
final _flashModeProvider = StateProvider<FlashMode>((ref) => FlashMode.off);
final _capturedPathsProvider = StateProvider<List<String>>((ref) => []);
final _isCapturedProvider = StateProvider<bool>((ref) => false);

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isInitialized = false;
  bool _isCapturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;

      _controller = CameraController(
        _cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _controller!.initialize();
      if (!mounted) return;

      setState(() => _isInitialized = true);
    } catch (e) {
      debugPrint('Camera init error: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller!.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (_isCapturing) return;

    setState(() => _isCapturing = true);
    try {
      final XFile file = await _controller!.takePicture();
      final paths = [...ref.read(_capturedPathsProvider), file.path];
      ref.read(_capturedPathsProvider.notifier).state = paths;
      ref.read(_isCapturedProvider.notifier).state = true;
      await Future.delayed(const Duration(milliseconds: 300));
      ref.read(_isCapturedProvider.notifier).state = false;
    } catch (e) {
      debugPrint('Capture error: $e');
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  void _toggleFlash() {
    final current = ref.read(_flashModeProvider);
    final next = current == FlashMode.off ? FlashMode.torch : FlashMode.off;
    ref.read(_flashModeProvider.notifier).state = next;
    _controller?.setFlashMode(next);
  }

  void _proceedToEditor() {
    final paths = ref.read(_capturedPathsProvider);
    if (paths.isEmpty) return;
    ref.read(_capturedPathsProvider.notifier).state = [];
    context.pop();
    context.push('/editor', extra: paths);
  }

  @override
  Widget build(BuildContext context) {
    final flash = ref.watch(_flashModeProvider);
    final captured = ref.watch(_capturedPathsProvider);
    final isFlash = ref.watch(_isCapturedProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera preview
          if (_isInitialized && _controller != null)
            Positioned.fill(
              child: CameraPreview(_controller!),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),

          // Flash overlay
          if (isFlash)
            Positioned.fill(
              child: Container(color: Colors.white.withOpacity(0.4))
                  .animate()
                  .fadeOut(duration: 300.ms),
            ),

          // Document outline overlay
          if (_isInitialized)
            Positioned.fill(
              child: CustomPaint(
                painter: _DocumentFramePainter(),
              ),
            ),

          // Top controls
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _CamButton(
                    icon: Iconsax.arrow_left,
                    onTap: () => context.pop(),
                  ),
                  Text(
                    captured.isNotEmpty ? '${captured.length} photos' : 'Align document',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  _CamButton(
                    icon: flash == FlashMode.off
                        ? Iconsax.flash_slash
                        : Iconsax.flash,
                    onTap: _toggleFlash,
                  ),
                ],
              ),
            ),
          ),

          // Thumbnail strip + bottom controls
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.black.withOpacity(0.9), Colors.transparent],
                ),
              ),
              child: Column(
                children: [
                  // Captured thumbnails
                  if (captured.isNotEmpty)
                    SizedBox(
                      height: 64,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: captured.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(captured[index]),
                            width: 48,
                            height: 64,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  // Controls row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Import from gallery
                      _CamButton(
                        icon: Iconsax.gallery,
                        onTap: () {
                          context.pop();
                          context.push('/import');
                        },
                      ),
                      // Capture button
                      GestureDetector(
                        onTap: _capturePhoto,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Done/Proceed
                      _CamButton(
                        icon: captured.isEmpty
                            ? Iconsax.tick_circle
                            : Iconsax.arrow_right_3,
                        accent: captured.isNotEmpty,
                        onTap: captured.isEmpty ? () {} : _proceedToEditor,
                      ),
                    ],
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

class _CamButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool accent;

  const _CamButton({
    required this.icon,
    required this.onTap,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: accent
              ? const Color(0xFF6366F1)
              : Colors.black.withOpacity(0.5),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withOpacity(0.2)),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

class _DocumentFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6366F1).withOpacity(0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final cornerPaint = Paint()
      ..color = const Color(0xFF6366F1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final margin = size.width * 0.08;
    final topMargin = size.height * 0.15;
    final bottomMargin = size.height * 0.25;

    final rect = Rect.fromLTRB(
      margin,
      topMargin,
      size.width - margin,
      size.height - bottomMargin,
    );

    // Dashed border
    const dashWidth = 8.0;
    const dashGap = 6.0;
    final path = Path()..addRect(rect);
    final dashPath = _createDashedPath(path, dashWidth, dashGap);
    canvas.drawPath(dashPath, paint);

    // Corners
    const cornerLen = 24.0;
    final corners = [
      [rect.topLeft, const Offset(1, 0), const Offset(0, 1)],
      [rect.topRight, const Offset(-1, 0), const Offset(0, 1)],
      [rect.bottomLeft, const Offset(1, 0), const Offset(0, -1)],
      [rect.bottomRight, const Offset(-1, 0), const Offset(0, -1)],
    ];

    for (final c in corners) {
      final origin = c[0] as Offset;
      final hDir = c[1] as Offset;
      final vDir = c[2] as Offset;
      canvas.drawLine(origin, origin + hDir * cornerLen, cornerPaint);
      canvas.drawLine(origin, origin + vDir * cornerLen, cornerPaint);
    }
  }

  Path _createDashedPath(Path source, double dashWidth, double dashGap) {
    final result = Path();
    for (final metric in source.computeMetrics()) {
      double distance = 0;
      bool draw = true;
      while (distance < metric.length) {
        final len = draw ? dashWidth : dashGap;
        if (draw) {
          result.addPath(
            metric.extractPath(distance, distance + len),
            Offset.zero,
          );
        }
        distance += len;
        draw = !draw;
      }
    }
    return result;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
