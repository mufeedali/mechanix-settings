import 'dart:async';

import 'package:mechanix_settings/core/exceptions/lock_screen_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/core/constants/app_id.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';
import 'package:mechanix_settings/features/lock_screen/data/services/pin_service.dart';
import 'package:mechanix_settings/generated/lockscreen.dart';
import 'package:mxconfig_dart/mxconfig.dart';
import 'lock_screen_repository.dart';

/// The PIN through mxpind (`org.mechanix.Pin1`); the lock screen's own
/// settings (`org.mechanix.lockscreen`, granted by this app's manifest).
class LockScreenRepositoryImpl implements LockScreenRepository {
  final PinService _pin;
  final Future<LockscreenSettings> Function() _openSettings;
  Future<LockscreenSettings>? _opening;

  LockScreenRepositoryImpl({
    PinService? pin,
    Future<LockscreenSettings> Function()? openSettings,
  }) : _pin = pin ?? PinService(),
       _openSettings = openSettings ?? _openLockscreenSettings;

  static Future<LockscreenSettings> _openLockscreenSettings() {
    // Another app's namespace: reached under this app's manifest.
    Settings.appId ??= settingsAppId;
    return LockscreenSettings.open();
  }

  Future<LockscreenSettings> _settings() async {
    final opening = _opening ??= _openSettings();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  @override
  Future<PinStatus> getPinStatus() async {
    try {
      return await _pin.status();
    } on LockScreenException {
      rethrow;
    } catch (e, stack) {
      AppLogger.e("Failed to get the PIN status", error: e, stack: stack);
      throw const PinUnavailableException();
    }
  }

  @override
  Future<void> setPin(String pin) async {
    if (!PinStatus.isValid(pin)) throw const InvalidPinException();
    try {
      await _pin.set(pin);
    } on LockScreenException {
      rethrow;
    } catch (e, stack) {
      AppLogger.e("Failed to set the PIN", error: e, stack: stack);
      throw const PinChangeException();
    }
  }

  @override
  Future<void> removePin() async {
    try {
      await _pin.unset();
    } on LockScreenException {
      rethrow;
    } catch (e, stack) {
      AppLogger.e("Failed to remove the PIN", error: e, stack: stack);
      throw const PinChangeException();
    }
  }

  @override
  Stream<void> pinChanges() => _pin.changes();

  @override
  Future<bool> getAutoSubmit() async {
    try {
      return (await _settings()).pinAutoSubmit;
    } catch (e, stack) {
      AppLogger.e("Failed to read pin_auto_submit", error: e, stack: stack);
      return false;
    }
  }

  @override
  Future<void> setAutoSubmit(bool enabled) async {
    try {
      (await _settings()).setPinAutoSubmit(enabled);
    } catch (e, stack) {
      AppLogger.e("Failed to write pin_auto_submit", error: e, stack: stack);
      throw const LockScreenSettingException();
    }
  }

  @override
  Stream<bool> autoSubmitChanges() async* {
    final settings = await _settings();
    await for (final change in settings.changes()) {
      if (change case PinAutoSubmitChange(:final value)) yield value;
    }
  }

  @override
  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    (await opening)?.settings.dispose();
    await _pin.close();
  }
}
