import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import '../../../shared/providers/stats_provider.dart';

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
  bool _isSmartScanning = false;
  bool _lowLightWarning = false;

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

      // Check exposure for low-light detection
      _checkLuminosity();

      setState(() => _isInitialized = true);
    } catch (e) {
      debugPrint('Camera init error: $e');
    }
  }

  /// Simple luminosity check using exposure offset range.
  /// If the camera reports it needs max exposure, light is likely low.
  Future<void> _checkLuminosity() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      final minExposure = await _controller!.getMinExposureOffset();
      final maxExposure = await _controller!.getMaxExposureOffset();
      // If the exposure range is very narrow or max exposure is needed,
      // we can infer the lighting might be poor. This is a heuristic.
      if (mounted) {
        setState(() {
          _lowLightWarning = maxExposure < 1.0;
        });
      }
    } catch (_) {}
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

  /// Cycle flash mode: off → auto → torch → off
  void _toggleFlash() {
    final current = ref.read(_flashModeProvider);
    FlashMode next;
    switch (current) {
      case FlashMode.off:
        next = FlashMode.auto;
        break;
      case FlashMode.auto:
        next = FlashMode.torch;
        break;
      default:
        next = FlashMode.off;
        break;
    }
    ref.read(_flashModeProvider.notifier).state = next;
    _controller?.setFlashMode(next);
  }

  IconData _flashIcon(FlashMode mode) {
    switch (mode) {
      case FlashMode.auto:
        return Iconsax.flash;
      case FlashMode.torch:
      case FlashMode.always:
        return Iconsax.flash;
      default:
        return Iconsax.flash_slash;
    }
  }

  String _flashLabel(FlashMode mode) {
    switch (mode) {
      case FlashMode.auto:
        return 'AUTO';
      case FlashMode.torch:
      case FlashMode.always:
        return 'ON';
      default:
        return 'OFF';
    }
  }

  /// Launch ML Kit Document Scanner for automatic edge detection, crop
  /// and perspective correction.
  Future<void> _launchSmartScan() async {
    if (_isSmartScanning) return;
    setState(() => _isSmartScanning = true);
    try {
      final options = DocumentScannerOptions(
        documentFormat: DocumentFormat.jpeg,
        mode: ScannerMode.full,
        pageLimit: 100,
      );
      final scanner = DocumentScanner(options: options);
      final result = await scanner.scanDocument();

      // Increment scan stats
      await ref.read(statsServiceProvider).incrementScans();

      if (!mounted) return;

      final images = result.images;
      if (images.isNotEmpty) {
        // Navigate directly to editor with scanned images
        context.pop();
        context.push('/editor', extra: images);
      }
      await scanner.close();
    } catch (e) {
      debugPrint('Smart scan error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Smart Scan unavailable: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSmartScanning = false);
    }
  }

  void _proceedToEditor() {
    final paths = ref.read(_capturedPathsProvider);
    if (paths.isEmpty) return;
    // Increment scan stats
    ref.read(statsServiceProvider).incrementScans();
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

          // Low-light warning
          if (_lowLightWarning && _isInitialized)
            Positioned(
              top: 100,
              left: 20,
              right: 20,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withOpacity(0.9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Iconsax.sun_1, color: Colors.white, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Low light — try enabling flash',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn().slideY(begin: -0.3),
            ),

          // Smart scan loading overlay
          if (_isSmartScanning)
            Positioned.fill(
              child: Container(
                color: Colors.black54,
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 16),
                      Text(
                        'Launching Smart Scanner…',
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ],
                  ),
                ),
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
                    onTap: () {
                      ref.read(_capturedPathsProvider.notifier).state = [];
                      context.pop();
                    },
                  ),
                  Text(
                    captured.isNotEmpty
                        ? '${captured.length} photos'
                        : 'Align document',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CamButton(
                        icon: _flashIcon(flash),
                        onTap: _toggleFlash,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _flashLabel(flash),
                        style: TextStyle(
                          color: flash == FlashMode.off
                              ? Colors.white54
                              : const Color(0xFFF59E0B),
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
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
                  colors: [
                    Colors.black.withOpacity(0.9),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Column(
                children: [
                  // Smart Scan button
                  if (captured.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: GestureDetector(
                        onTap: _isSmartScanning ? null : _launchSmartScan,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF6366F1),
                                Color(0xFF8B5CF6),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF6366F1).withOpacity(0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Iconsax.scan, color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Smart Scan',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2),
                    ),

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
                          ref.read(_capturedPathsProvider.notifier).state = [];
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
                            border:
                                Border.all(color: Colors.white, width: 4),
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
