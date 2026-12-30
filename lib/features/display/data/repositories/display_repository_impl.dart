import 'dart:async';

import 'package:mechanix_settings/core/exceptions/display_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/display/data/models/display_change.dart';
import 'package:mechanix_settings/features/display/data/services/brightness_service.dart';
import 'package:mechanix_settings/core/constants/app_id.dart';
import 'package:mechanix_settings/features/display/data/services/panel_modes.dart';
import 'package:mechanix_settings/generated/comp.dart' as comp;
import 'package:mechanix_settings/generated/power.dart' as power;
import 'package:mxconfig_dart/mxconfig.dart';
import 'display_repository.dart';

/// Brightness and auto-brightness are mxbrightnessd's (over D-Bus, which applies a level to the
/// curve or the manual setting as the mode wants); the screen-off time is mxpowerd's own
/// `org.mechanix.power` settings, which this app's manifest grants, where "never" is
/// `screen.keep_awake`.
class DisplayRepositoryImpl implements DisplayRepository {
  // mxpowerd's bounds for screen.timeout.
  static const _minTimeout = 10;
  static const _maxTimeout = 1800;

  /// The rate smooth motion off asks the compositor for.
  static const _standardRefresh = 60;

  final BrightnessService _brightness;
  final Future<power.PowerSettings> Function() _openPower;
  Future<power.PowerSettings>? _opening;
  final Future<comp.CompSettings> Function() _openComp;
  Future<comp.CompSettings>? _compOpening;
  final Future<bool> Function() _hasRefreshChoice;

  DisplayRepositoryImpl({
    BrightnessService? brightness,
    Future<power.PowerSettings> Function()? openPower,
    Future<comp.CompSettings> Function()? openComp,
    Future<bool> Function()? hasRefreshChoice,
  }) : _brightness = brightness ?? BrightnessService(),
       _openPower = openPower ?? _openPowerSettings,
       _openComp = openComp ?? _openCompSettings,
       _hasRefreshChoice = hasRefreshChoice ?? panelHasRefreshChoice;

  static Future<comp.CompSettings> _openCompSettings() {
    // The compositor's namespace: reached under this app's manifest.
    Settings.appId ??= settingsAppId;
    return comp.CompSettings.open();
  }

  Future<comp.CompSettings> _comp() async {
    final opening = _compOpening ??= _openComp();
    try {
      return await opening;
    } catch (_) {
      if (identical(_compOpening, opening)) _compOpening = null;
      rethrow;
    }
  }

  static bool _smoothOf(comp.CompSettings c) {
    final hz = c.output.refresh;
    return hz == null || hz > _standardRefresh;
  }

  @override
  Future<bool> getSmoothMotionAvailable() => _hasRefreshChoice();

  @override
  Future<bool> getSmoothMotion() async {
    try {
      return _smoothOf(await _comp());
    } catch (e, stackTrace) {
      AppLogger.e("Error reading the refresh rate: $e", stack: stackTrace);
      return true;
    }
  }

  @override
  Future<void> setSmoothMotion(bool on) async {
    try {
      final output = (await _comp()).output;
      if (on) {
        output.clearRefresh();
      } else {
        output.setRefresh(_standardRefresh);
      }
    } catch (e, stackTrace) {
      AppLogger.e("Failed to set the refresh rate: $e", stack: stackTrace);
      throw const SetSmoothMotionException();
    }
  }

  static Future<power.PowerSettings> _openPowerSettings() {
    // Another app's namespace: reached under this app's manifest.
    Settings.appId ??= settingsAppId;
    return power.PowerSettings.open();
  }

  /// Opens mxpowerd's settings on first use and shares that open between callers.
  Future<power.PowerSettings> _power() async {
    final opening = _opening ??= _openPower();
    try {
      return await opening;
    } catch (_) {
      // Let the next call retry rather than replay the failure.
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  static int _timeoutOf(power.PowerSettings p) =>
      p.screen.keepAwake ? 0 : p.screen.timeout;

  @override
  Future<void> init() async {
    try {
      await _power();
      AppLogger.d("DisplayRepositoryImpl initialized successfully");
    } catch (e, stackTrace) {
      AppLogger.e(
        "Failed to initialize DisplayRepository: $e",
        stack: stackTrace,
      );
      throw const DisplayInitializationException();
    }
  }

  @override
  Future<double> getBrightness() async {
    try {
      return await _brightness.brightness();
    } catch (e, stackTrace) {
      AppLogger.e(
        "Error getting brightness from mxbrightnessd: $e",
        stack: stackTrace,
      );
      throw const GetBrightnessException();
    }
  }

  @override
  Future<void> setBrightness(double brightness) async {
    try {
      await _brightness.setBrightness(brightness.clamp(0.0, 1.0));
    } catch (e, stackTrace) {
      AppLogger.e("Failed to set brightness: $e", stack: stackTrace);
      throw const SetBrightnessException();
    }
  }

  @override
  Future<bool> getAutoBrightness() async {
    try {
      return await _brightness.auto();
    } catch (e, stackTrace) {
      AppLogger.e(
        "Error getting auto-brightness from mxbrightnessd: $e",
        stack: stackTrace,
      );
      throw const GetAutoBrightnessException();
    }
  }

  @override
  Future<void> setAutoBrightness(bool enabled) async {
    try {
      await _brightness.setAuto(enabled);
      AppLogger.i("AutoBrightness set to $enabled");
    } catch (e, stackTrace) {
      AppLogger.e("Failed to set auto-brightness: $e", stack: stackTrace);
      throw const SetAutoBrightnessException();
    }
  }

  @override
  Future<bool> getAutoBrightnessAvailable() async {
    try {
      return await _brightness.autoAvailable();
    } catch (e, stackTrace) {
      // Without the answer, offer the switch: mxbrightnessd treats auto as manual anyway.
      AppLogger.e(
        "Error asking mxbrightnessd for a light sensor: $e",
        stack: stackTrace,
      );
      return true;
    }
  }

  @override
  Future<int> getScreenTimeout() async {
    try {
      return _timeoutOf(await _power());
    } catch (e, stackTrace) {
      AppLogger.e("Error getting screen timeout: $e", stack: stackTrace);
      throw const GetScreenTimeoutException();
    }
  }

  @override
  Future<void> setScreenTimeout(int timeoutSeconds) async {
    try {
      final settings = await _power();
      if (timeoutSeconds <= 0) {
        settings.screen.setKeepAwake(true);
      } else {
        settings
            .edit()
            .screenTimeout(timeoutSeconds.clamp(_minTimeout, _maxTimeout))
            .screenKeepAwake(false)
            .write();
      }
      AppLogger.i("ScreenTimeout set to $timeoutSeconds");
    } catch (e, stackTrace) {
      AppLogger.e("Failed to set screen timeout: $e", stack: stackTrace);
      throw const SetScreenTimeoutException();
    }
  }

  @override
  Stream<DisplayChange> changes() {
    late final StreamController<DisplayChange> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    controller = StreamController<DisplayChange>(
      onListen: () async {
        subscriptions.add(
          _brightness.changes().listen(
            controller.add,
            onError: controller.addError,
          ),
        );
        try {
          final settings = await _power();
          subscriptions.add(
            settings
                .changes()
                .where(
                  (c) =>
                      c is power.ScreenTimeoutChange ||
                      c is power.ScreenKeepAwakeChange,
                )
                .listen(
                  (_) =>
                      controller.add(ScreenTimeoutChange(_timeoutOf(settings))),
                  onError: controller.addError,
                ),
          );
        } catch (e, stack) {
          controller.addError(e, stack);
        }
        try {
          final settings = await _comp();
          subscriptions.add(
            settings
                .changes()
                .where((c) => c is comp.OutputRefreshChange)
                .listen(
                  (_) =>
                      controller.add(SmoothMotionChange(_smoothOf(settings))),
                  onError: controller.addError,
                ),
          );
        } catch (e, stack) {
          AppLogger.e("No compositor settings to follow: $e", stack: stack);
        }
      },
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
      },
    );
    return controller.stream;
  }

  @override
  Stream<ScreenTimeoutChange> watchWriteFailed() async* {
    final settings = await _power();
    yield* settings.settings.watchWriteFailed().map(
      (_) => ScreenTimeoutChange(_timeoutOf(settings)),
    );
  }

  @override
  Future<void> close() async {
    try {
      final opening = _opening;
      _opening = null;
      (await opening)?.settings.dispose();
      final compOpening = _compOpening;
      _compOpening = null;
      (await compOpening)?.settings.dispose();
      await _brightness.close();
    } catch (e, stackTrace) {
      AppLogger.e("Error closing DisplayRepository: $e", stack: stackTrace);
      throw const DisplayCloseException();
    }
  }
}
