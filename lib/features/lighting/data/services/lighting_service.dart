import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';

/// Talks to the system LED service (`dev.mufeed.Uru.Leds1`). Changes are checked against polkit
/// by the service, which grants them to the active local session.
class LightingService {
  static const String busName = 'dev.mufeed.Uru.Leds1';
  static const String objectPath = '/dev/mufeed/Uru/Leds1';
  static const String interface = 'dev.mufeed.Uru.Leds1';

  final DBusClient? _injectedClient;
  DBusClient? _client;
  DBusRemoteObject? _object;

  LightingService({DBusClient? client}) : _injectedClient = client;

  DBusRemoteObject get _remote {
    _client ??= _injectedClient ?? DBusClient.system();
    return _object ??= DBusRemoteObject(
      _client!,
      name: busName,
      path: DBusObjectPath(objectPath),
    );
  }

  /// Whether the service is installed (or running); devices without it have no lights.
  Future<bool> isPresent() async {
    _remote;
    final names = await _client!.listNames();
    if (names.contains(busName)) return true;
    final activatable = await _client!.listActivatableNames();
    return activatable.contains(busName);
  }

  Future<LightingSettings> read() async => LightingSettings.fromProperties(
    await _remote.getAllProperties(interface),
  );

  /// Fires whenever the service reports a change, from this app or anyone else.
  Stream<void> get changes => _remote.propertiesChanged
      .where((signal) => signal.propertiesInterface == interface)
      .map((_) {});

  Future<void> setEnabled(bool enabled) =>
      _call('SetEnabled', [DBusBoolean(enabled)]);

  Future<void> setLinked(bool linked) =>
      _call('SetLinked', [DBusBoolean(linked)]);

  Future<void> setFollowDisplay(bool follow) =>
      _call('SetFollowDisplay', [DBusBoolean(follow)]);

  /// The zone's effect, as the service's JSON (every zone's while linked).
  Future<void> setEffect(String id, String effectJson) =>
      _call('SetEffect', [DBusString(id), DBusString(effectJson)]);

  /// The zone's brightness, 0-255 (every zone's while linked).
  Future<void> setBrightness(String id, int brightness) => _call(
    'SetBrightness',
    [DBusString(id), DBusByte(brightness.clamp(0, 255))],
  );

  Future<void> _call(String method, List<DBusValue> args) => _remote.callMethod(
    interface,
    method,
    args,
    replySignature: DBusSignature(''),
  );

  Future<void> close() async {
    if (_injectedClient == null) await _client?.close();
    _client = null;
    _object = null;
  }
}
