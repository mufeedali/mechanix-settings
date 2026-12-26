import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/display/data/models/display_change.dart';

/// mxbrightnessd on the session bus: it owns the backlight and the auto-brightness setting, and
/// applies a brightness to the curve or the manual level as the mode wants.
class BrightnessService {
  static const String busName = 'org.mechanix.Brightness';
  static const String objectPath = '/org/mechanix/Brightness';
  static const String interface = 'org.mechanix.Brightness';

  final DBusClient? _injectedClient;
  DBusClient? _client;
  DBusRemoteObject? _object;

  BrightnessService({DBusClient? client}) : _injectedClient = client;

  DBusRemoteObject get _remote {
    _client ??= _injectedClient ?? DBusClient.session();
    return _object ??= DBusRemoteObject(
      _client!,
      name: busName,
      path: DBusObjectPath(objectPath),
    );
  }

  Future<DBusValue> _get(String name) => _remote.getProperty(interface, name);

  /// Perceived brightness, 0.0-1.0.
  Future<double> brightness() async =>
      (await _get('Brightness') as DBusDouble).value;

  Future<void> setBrightness(double value) => _remote.setProperty(
    interface,
    'Brightness',
    DBusDouble(value.clamp(0.0, 1.0)),
  );

  Future<bool> auto() async => (await _get('Auto') as DBusBoolean).value;

  Future<void> setAuto(bool enabled) =>
      _remote.setProperty(interface, 'Auto', DBusBoolean(enabled));

  /// False when there is no light sensor; automatic mode then acts as manual.
  Future<bool> autoAvailable() async =>
      (await _get('AutoAvailable') as DBusBoolean).value;

  /// Brightness, Auto and AutoAvailable as they change, from Settings or elsewhere (the launcher's
  /// quick settings, the brightness keys).
  Stream<DisplayChange> changes() => _remote.propertiesChanged
      .where((s) => s.propertiesInterface == interface)
      .expand(
        (s) => [
          for (final MapEntry(:key, :value) in s.changedProperties.entries)
            if (key == 'Brightness' && value is DBusDouble)
              BrightnessChange(value.value)
            else if (key == 'Auto' && value is DBusBoolean)
              AutoBrightnessChange(value.value)
            else if (key == 'AutoAvailable' && value is DBusBoolean)
              AutoBrightnessAvailableChange(value.value),
        ],
      );

  Future<void> close() async {
    if (_injectedClient == null) await _client?.close();
    _client = null;
    _object = null;
  }
}
