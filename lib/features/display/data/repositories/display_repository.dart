import 'package:mechanix_settings/features/display/data/models/display_change.dart';

abstract class DisplayRepository {
  Future<void> init();

  /// Perceived brightness, 0.0-1.0.
  Future<double> getBrightness();
  Future<void> setBrightness(double brightness);
  Future<bool> getAutoBrightness();
  Future<void> setAutoBrightness(bool enabled);

  /// Whether there is a light sensor for automatic brightness to follow.
  Future<bool> getAutoBrightnessAvailable();

  /// Seconds before the screen goes off for being idle; 0 means never.
  Future<int> getScreenTimeout();
  Future<void> setScreenTimeout(int timeoutSeconds);

  /// Whether the panel has a refresh rate to choose.
  Future<bool> getSmoothMotionAvailable();

  /// The panel at its highest refresh rate (on) or 60 Hz (off).
  Future<bool> getSmoothMotion();
  Future<void> setSmoothMotion(bool on);

  /// Every display setting change, from this app or elsewhere.
  Stream<DisplayChange> changes();

  /// A screen-off time write that failed, with the value it holds now.
  Stream<ScreenTimeoutChange> watchWriteFailed();
  Future<void> close();
}
