import 'package:mechanix_settings/core/constants/app_id.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/generated/power.dart';
import 'package:mxconfig_dart/mxconfig.dart';

/// Sleep, as mxpowerd's own settings (`org.mechanix.power`, granted by this
/// app's manifest).
class SleepSettings {
  final SleepPowerKey powerKey;
  final bool whenIdle;

  /// Whether sleeping suspends the device, which the OS decides.
  final bool suspends;

  const SleepSettings({
    required this.powerKey,
    required this.whenIdle,
    required this.suspends,
  });
}

class SleepWriteException implements Exception {
  const SleepWriteException();
}

abstract class SleepRepository {
  Future<SleepSettings> read();
  Future<void> setPowerKey(SleepPowerKey value);
  Future<void> setWhenIdle(bool value);

  /// Fires when a sleep setting changes, here or elsewhere.
  Stream<void> changes();

  /// A write mxpowerd's settings refused.
  Stream<void> writeFailures();
  Future<void> close();
}

class SleepRepositoryImpl implements SleepRepository {
  final Future<PowerSettings> Function() _open;
  Future<PowerSettings>? _opening;

  SleepRepositoryImpl({Future<PowerSettings> Function()? open})
    : _open = open ?? _openPower;

  static Future<PowerSettings> _openPower() {
    Settings.appId ??= settingsAppId;
    return PowerSettings.open();
  }

  Future<PowerSettings> _power() async {
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  @override
  Future<SleepSettings> read() async {
    final sleep = (await _power()).sleep;
    return SleepSettings(
      powerKey: sleep.powerKey,
      whenIdle: sleep.whenIdle,
      suspends: sleep.suspend,
    );
  }

  Future<void> _write(void Function(Sleep sleep) write) async {
    try {
      write((await _power()).sleep);
    } catch (e, stack) {
      AppLogger.e("Failed to write a sleep setting", error: e, stack: stack);
      throw const SleepWriteException();
    }
  }

  @override
  Future<void> setPowerKey(SleepPowerKey value) =>
      _write((s) => s.setPowerKey(value));

  @override
  Future<void> setWhenIdle(bool value) => _write((s) => s.setWhenIdle(value));

  @override
  Stream<void> changes() async* {
    await for (final change in (await _power()).changes()) {
      if (change is SleepPowerKeyChange ||
          change is SleepWhenIdleChange ||
          change is SleepSuspendChange) {
        yield null;
      }
    }
  }

  @override
  Stream<void> writeFailures() async* {
    yield* (await _power()).settings.watchWriteFailed().map((_) {});
  }

  @override
  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    (await opening)?.settings.dispose();
  }
}
