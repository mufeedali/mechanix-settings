import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';

abstract class LightingRepository {
  /// Whether this device has lights at all.
  Future<bool> isAvailable();
  Future<LightingSettings> load();

  /// Fires whenever the lighting changes, from this app or elsewhere.
  Stream<void> get changes;
  Future<void> setEnabled(bool enabled);
  Future<void> setLinked(bool linked);
  Future<void> setFollowDisplay(bool follow);

  /// Slider and hue-bar drags call these many times a second; only the latest value per zone
  /// is sent.
  Future<void> setEffect(String id, LightingEffect effect);
  Future<void> setBrightness(String id, int brightness);
  Future<void> close();
}
