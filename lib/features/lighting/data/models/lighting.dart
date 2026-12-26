import 'package:dbus/dbus.dart';
import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';

enum LightingStatus { initial, loading, loaded, unavailable, error }

enum LightingError { loadFailed, updateFailed, notAllowed }

/// One independently lit part of the device (on the Retroid Pocket 6, a stick ring).
class LightingZone extends Equatable {
  final String id;
  final String label;

  /// 0-255.
  final int brightness;
  final LightingEffect effect;

  /// Where each segment sits, 0.0-1.0 clockwise from the top, in the order effects list
  /// colours.
  final List<double> segments;

  const LightingZone({
    required this.id,
    required this.label,
    required this.brightness,
    required this.effect,
    this.segments = const [0.0],
  });

  /// The colour that stands for the zone.
  int get color => effect.primary;

  LightingZone copyWith({int? brightness, LightingEffect? effect}) =>
      LightingZone(
        id: id,
        label: label,
        brightness: brightness ?? this.brightness,
        effect: effect ?? this.effect,
        segments: segments,
      );

  @override
  List<Object?> get props => [id, label, brightness, effect, segments];
}

/// The LED service's state, as `dev.mufeed.Uru.Leds1` reports it.
class LightingSettings extends Equatable {
  /// The device has lights the service can drive.
  final bool available;
  final bool enabled;

  /// Every zone shares the first zone's colour and brightness.
  final bool linked;

  /// The lights scale with the display brightness.
  final bool followDisplay;
  final List<LightingZone> zones;

  const LightingSettings({
    this.available = false,
    this.enabled = false,
    this.linked = true,
    this.followDisplay = true,
    this.zones = const [],
  });

  /// Reads the interface's properties (from `GetAll`).
  factory LightingSettings.fromProperties(Map<String, DBusValue> properties) {
    bool flag(String name, bool fallback) {
      final value = properties[name];
      return value is DBusBoolean ? value.value : fallback;
    }

    final effects = <String, String>{};
    final rawEffects = properties['Effects'];
    if (rawEffects is DBusDict) {
      rawEffects.children.forEach((k, v) {
        if (k is DBusString && v is DBusString) effects[k.value] = v.value;
      });
    }
    final positions = <String, List<double>>{};
    final rawPositions = properties['SegmentPositions'];
    if (rawPositions is DBusDict) {
      rawPositions.children.forEach((k, v) {
        if (k is DBusString && v is DBusArray) {
          positions[k.value] = [
            for (final d in v.children)
              if (d is DBusDouble) d.value,
          ];
        }
      });
    }

    final zones = <LightingZone>[];
    final raw = properties['Zones'];
    if (raw is DBusArray) {
      for (final child in raw.children) {
        if (child is! DBusStruct || child.children.length != 4) continue;
        final [id, label, color, brightness] = child.children;
        if (id is DBusString &&
            label is DBusString &&
            color is DBusUint32 &&
            brightness is DBusByte) {
          final json = effects[id.value];
          final segments = positions[id.value];
          zones.add(
            LightingZone(
              id: id.value,
              label: label.value,
              brightness: brightness.value,
              // A service without effects reports only the colour.
              effect: json != null
                  ? LightingEffect.fromJson(json)
                  : LightingEffect.solid(color.value),
              segments: segments == null || segments.isEmpty
                  ? const [0.0]
                  : segments,
            ),
          );
        }
      }
    }

    return LightingSettings(
      available: flag('Available', false) && zones.isNotEmpty,
      enabled: flag('Enabled', false),
      linked: flag('Linked', true),
      followDisplay: flag('FollowDisplay', true),
      zones: zones,
    );
  }

  LightingSettings copyWith({
    bool? enabled,
    bool? linked,
    bool? followDisplay,
    List<LightingZone>? zones,
  }) => LightingSettings(
    available: available,
    enabled: enabled ?? this.enabled,
    linked: linked ?? this.linked,
    followDisplay: followDisplay ?? this.followDisplay,
    zones: zones ?? this.zones,
  );

  /// The zone, with the change applied; while linked, every zone takes it (as the service does).
  LightingSettings withZone(
    String id, {
    int? brightness,
    LightingEffect? effect,
  }) => copyWith(
    zones: [
      for (final zone in zones)
        if (linked || zone.id == id)
          zone.copyWith(brightness: brightness, effect: effect)
        else
          zone,
    ],
  );

  @override
  List<Object?> get props => [available, enabled, linked, followDisplay, zones];
}
