import 'package:mechanix_settings/core/constants/app_id.dart';
import 'package:mechanix_settings/core/exceptions/controller_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/controller/data/services/inputplumber_service.dart';
import 'package:mechanix_settings/generated/input.dart';
import 'package:mxconfig_dart/mxconfig.dart';
import 'controller_repository.dart';

/// The controller type is a user setting (`org.mechanix.input`, granted by this
/// app's manifest), which the session applies whenever InputPlumber starts or
/// the session changes; this app also applies it at once.
class ControllerRepositoryImpl implements ControllerRepository {
  final InputPlumberService _inputPlumber;
  final Future<InputSettings> Function() _openSettings;
  Future<InputSettings>? _opening;

  ControllerRepositoryImpl({
    InputPlumberService? inputPlumber,
    Future<InputSettings> Function()? openSettings,
  }) : _inputPlumber = inputPlumber ?? InputPlumberService(),
       _openSettings = openSettings ?? _openInputSettings;

  static Future<InputSettings> _openInputSettings() {
    Settings.appId ??= settingsAppId;
    return InputSettings.open();
  }

  Future<InputSettings> _settings() async {
    final opening = _opening ??= _openSettings();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  @override
  Future<bool> isAvailable() async {
    try {
      return (await _inputPlumber.compositeDevices()).isNotEmpty;
    } catch (e, stack) {
      AppLogger.e("Failed to find InputPlumber", error: e, stack: stack);
      return false;
    }
  }

  @override
  Future<GamepadTarget> getTarget() async => (await _settings()).gamepad.target;

  @override
  Future<void> setTarget(GamepadTarget target) async {
    try {
      (await _settings()).gamepad.setTarget(target);
      await _inputPlumber.apply(target);
    } catch (e, stack) {
      AppLogger.e("Failed to set the controller type", error: e, stack: stack);
      throw const SetControllerTargetException();
    }
  }

  @override
  Stream<GamepadTarget> targetChanges() async* {
    await for (final change in (await _settings()).changes()) {
      if (change case GamepadTargetChange(:final value)) yield value;
    }
  }

  @override
  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    (await opening)?.settings.dispose();
    await _inputPlumber.close();
  }
}
