import 'package:dbus/dbus.dart';
import 'package:equatable/equatable.dart';

enum LightingStatus { initial, loading, loaded, unavailable, error }

enum LightingError { loadFailed, updateFailed, notAllowed }

/// One independently lit part of the device (on the Retroid Pocket 6, a stick ring).
class LightingZone extends Equatable {
  final String id;
  final String label;

  /// 0xRRGGBB.
  final int color;

  /// 0-255.
  final int brightness;

  const LightingZone({
    required this.id,
    required this.label,
    required this.color,
    required this.brightness,
  });

  LightingZone copyWith({int? color, int? brightness}) => LightingZone(
    id: id,
    label: label,
    color: color ?? this.color,
    brightness: brightness ?? this.brightness,
  );

  @override
  List<Object?> get props => [id, label, color, brightness];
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
          zones.add(
            LightingZone(
              id: id.value,
              label: label.value,
              color: color.value & 0xFFFFFF,
              brightness: brightness.value,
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
  LightingSettings withZone(String id, {int? color, int? brightness}) =>
      copyWith(
        zones: [
          for (final zone in zones)
            if (linked || zone.id == id)
              zone.copyWith(color: color, brightness: brightness)
            else
              zone,
        ],
      );

  @override
  List<Object?> get props => [available, enabled, linked, followDisplay, zones];
}
