import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';

abstract class LightingRepository {
  /// Whether this device has lights at all.
  Future<bool> isAvailable();
  Future<LightingSettings> load();

  /// Fires whenever the lighting changes, from this app or elsewhere.
  Stream<void> get changes;
  Future<void> setEnabled(bool enabled);
  Future<void> setLinked(bool linked);
  Future<void> setFollowDisplay(bool follow);

  /// Slider drags call this many times a second; only the latest value per zone is sent.
  Future<void> setZone(String id, int color, int brightness);
  Future<void> close();
}
