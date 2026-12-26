import 'package:mechanix_settings/features/performance/data/models/performance.dart';

abstract class PerformanceRepository {
  /// What the device offers; [Performance.none] when nothing.
  Future<Performance> read();
  Future<void> setProfile(String value);
  Future<void> setCpuGovernor(String value);
  Future<void> setCpuScheduler(String value);
  Future<void> setGpuLevel(String value);
  Future<void> setGpuClock(int mhz);

  /// Fires when a setting changes, here or elsewhere.
  Stream<void> changes();
  Future<void> close();
}
