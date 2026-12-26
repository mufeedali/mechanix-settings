import 'package:mechanix_settings/generated/input.dart';

abstract class ControllerRepository {
  /// Whether the device has a controller InputPlumber manages.
  Future<bool> isAvailable();

  Future<GamepadTarget> getTarget();

  /// Saves [target] and presents it now.
  Future<void> setTarget(GamepadTarget target);

  /// The saved target as it changes, here or elsewhere.
  Stream<GamepadTarget> targetChanges();

  Future<void> close();
}
