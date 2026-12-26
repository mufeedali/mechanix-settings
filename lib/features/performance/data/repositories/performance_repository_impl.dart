import 'package:mechanix_settings/core/exceptions/performance_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';
import 'package:mechanix_settings/features/performance/data/services/steamos_manager_service.dart';
import 'performance_repository.dart';

class PerformanceRepositoryImpl implements PerformanceRepository {
  final SteamOsManagerService _service;

  PerformanceRepositoryImpl({SteamOsManagerService? service})
    : _service = service ?? SteamOsManagerService();

  @override
  Future<Performance> read() async {
    try {
      return await _service.read();
    } catch (e, stack) {
      AppLogger.e(
        "Failed to read performance settings",
        error: e,
        stack: stack,
      );
      return Performance.none;
    }
  }

  Future<void> _set(String what, Future<void> Function() write) async {
    try {
      await write();
    } catch (e, stack) {
      AppLogger.e("Failed to set $what", error: e, stack: stack);
      throw SetPerformanceException(what);
    }
  }

  @override
  Future<void> setProfile(String value) =>
      _set('performance profile', () => _service.setProfile(value));

  @override
  Future<void> setCpuGovernor(String value) =>
      _set('CPU governor', () => _service.setCpuGovernor(value));

  @override
  Future<void> setCpuScheduler(String value) =>
      _set('CPU scheduler', () => _service.setCpuScheduler(value));

  @override
  Future<void> setGpuLevel(String value) =>
      _set('GPU performance level', () => _service.setGpuLevel(value));

  @override
  Future<void> setGpuClock(int mhz) =>
      _set('GPU clock', () => _service.setGpuClock(mhz));

  @override
  Stream<void> changes() => _service.changes();

  @override
  Future<void> close() => _service.close();
}
