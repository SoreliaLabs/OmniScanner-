import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Hive box for persisting app-wide statistics.
final statsBoxProvider = Provider<Box>((ref) {
  return Hive.box('app_stats');
});

/// Total number of document scans performed.
final scanCountProvider = Provider<int>((ref) {
  final box = ref.watch(statsBoxProvider);
  return box.get('scan_count', defaultValue: 0) as int;
});

/// Total number of PDF conversions performed.
final conversionCountProvider = Provider<int>((ref) {
  final box = ref.watch(statsBoxProvider);
  return box.get('conversion_count', defaultValue: 0) as int;
});

/// Total number of OCR scans performed.
final ocrCountProvider = Provider<int>((ref) {
  final box = ref.watch(statsBoxProvider);
  return box.get('ocr_count', defaultValue: 0) as int;
});

/// Helper class to increment stats. Invalidates providers after writes so
/// the UI rebuilds automatically.
class StatsService {
  final Ref _ref;
  StatsService(this._ref);

  Future<void> incrementScans() async {
    final box = _ref.read(statsBoxProvider);
    final current = box.get('scan_count', defaultValue: 0) as int;
    await box.put('scan_count', current + 1);
    _ref.invalidate(scanCountProvider);
  }

  Future<void> incrementConversions() async {
    final box = _ref.read(statsBoxProvider);
    final current = box.get('conversion_count', defaultValue: 0) as int;
    await box.put('conversion_count', current + 1);
    _ref.invalidate(conversionCountProvider);
  }

  Future<void> incrementOcrScans() async {
    final box = _ref.read(statsBoxProvider);
    final current = box.get('ocr_count', defaultValue: 0) as int;
    await box.put('ocr_count', current + 1);
    _ref.invalidate(ocrCountProvider);
  }
}

/// Provider that exposes the [StatsService] singleton.
final statsServiceProvider = Provider<StatsService>((ref) {
  return StatsService(ref);
});
