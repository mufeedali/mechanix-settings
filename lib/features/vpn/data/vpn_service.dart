import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/vpn/data/vpn.dart';

/// Why a VPN action didn't happen.
enum VpnError { notAuthorized, invalidFile, failed }

class VpnException implements Exception {
  final VpnError error;
  final String message;

  /// The faulty line of an imported file, if known.
  final int? line;
  const VpnException(this.error, [this.message = '', this.line]);

  @override
  String toString() => 'VpnException($error, $message)';
}

/// WireGuard profiles in NetworkManager, on the system bus.
class VpnService {
  static const String busName = 'org.freedesktop.NetworkManager';
  static const String managerPath = '/org/freedesktop/NetworkManager';
  static const String settingsPath = '/org/freedesktop/NetworkManager/Settings';
  static const String managerInterface = 'org.freedesktop.NetworkManager';
  static const String settingsInterface =
      'org.freedesktop.NetworkManager.Settings';
  static const String connectionInterface =
      'org.freedesktop.NetworkManager.Settings.Connection';
  static const String activeInterface =
      'org.freedesktop.NetworkManager.Connection.Active';

  final DBusClient _bus;
  VpnService(this._bus);

  DBusRemoteObject _object(String path) =>
      DBusRemoteObject(_bus, name: busName, path: DBusObjectPath(path));

  /// Every WireGuard profile, with its state; null without NetworkManager.
  Future<List<VpnProfile>?> read() async {
    final List<DBusObjectPath> paths;
    try {
      final reply = await _object(settingsPath).callMethod(
        settingsInterface,
        'ListConnections',
        const [],
        replySignature: DBusSignature('ao'),
      );
      paths = reply.returnValues.first.asObjectPathArray().toList();
    } on DBusServiceUnknownException {
      return null;
    }

    // Active connections by the profile they run.
    final active = <String, (String, VpnState)>{};
    final actives = (await _object(
      managerPath,
    ).getProperty(managerInterface, 'ActiveConnections')).asObjectPathArray();
    for (final a in actives) {
      try {
        final p = await _object(a.value).getAllProperties(activeInterface);
        if (p['Type']?.asString() != 'wireguard') continue;
        final profile = p['Connection']?.asObjectPath().value;
        final state = switch (p['State']?.asUint32()) {
          1 => VpnState.connecting,
          2 => VpnState.connected,
          3 => VpnState.disconnecting,
          _ => VpnState.off,
        };
        if (profile != null) active[profile] = (a.value, state);
      } on DBusMethodResponseException {
        // Gone between listing and asking.
      }
    }

    final profiles = <VpnProfile>[];
    for (final path in paths) {
      final Map<String, Map<String, DBusValue>> settings;
      try {
        settings = await _settings(path.value);
      } on DBusMethodResponseException {
        continue;
      }
      final c = settings['connection'] ?? const {};
      if (c['type']?.asString() != 'wireguard') continue;
      final (activePath, state) = active[path.value] ?? (null, VpnState.off);
      profiles.add(
        VpnProfile(
          path: path.value,
          name: c['id']?.asString() ?? '',
          interfaceName: c['interface-name']?.asString() ?? '',
          lastUsed: c['timestamp']?.asUint64() ?? 0,
          state: state,
          activePath: activePath,
        ),
      );
    }
    return profiles;
  }

  Future<Map<String, Map<String, DBusValue>>> _settings(String path) async {
    final reply = await _object(path).callMethod(
      connectionInterface,
      'GetSettings',
      const [],
      replySignature: DBusSignature('a{sa{sv}}'),
    );
    return {
      for (final e in reply.returnValues.first.asDict().entries)
        e.key.asString(): e.value.asStringVariantDict(),
    };
  }

  /// Saves a profile; returns its object path.
  Future<String> add(Map<String, Map<String, DBusValue>> settings) async {
    final reply = await _call(
      settingsPath,
      settingsInterface,
      'AddConnection',
      [
        DBusDict(DBusSignature('s'), DBusSignature('a{sv}'), {
          for (final e in settings.entries)
            DBusString(e.key): DBusDict.stringVariant(e.value),
        }),
      ],
      DBusSignature('o'),
    );
    return reply.first.asObjectPath().value;
  }

  Future<void> activate(String profilePath) => _call(
    managerPath,
    managerInterface,
    'ActivateConnection',
    [DBusObjectPath(profilePath), DBusObjectPath('/'), DBusObjectPath('/')],
    DBusSignature('o'),
  );

  Future<void> deactivate(String activePath) => _call(
    managerPath,
    managerInterface,
    'DeactivateConnection',
    [DBusObjectPath(activePath)],
  );

  Future<void> delete(String profilePath) =>
      _call(profilePath, connectionInterface, 'Delete', const []);

  Future<List<DBusValue>> _call(
    String path,
    String interface,
    String method,
    List<DBusValue> args, [
    DBusSignature? reply,
  ]) async {
    try {
      final r = await _object(path).callMethod(
        interface,
        method,
        args,
        replySignature: reply ?? DBusSignature.empty,
        allowInteractiveAuthorization: true,
      );
      return r.returnValues;
    } on DBusAccessDeniedException {
      throw const VpnException(VpnError.notAuthorized);
    } on DBusMethodResponseException catch (e) {
      if (e.errorName == 'org.freedesktop.NetworkManager.PermissionDenied') {
        throw const VpnException(VpnError.notAuthorized);
      }
      final message = e.response.values.isNotEmpty
          ? e.response.values.first.asString()
          : e.errorName;
      throw VpnException(VpnError.failed, message);
    }
  }

  /// Fires when a profile is added, changed or removed, or a connection
  /// comes up, changes state or goes down.
  Stream<void> changes() {
    DBusSignalStream signals(String interface, String name, [String? path]) =>
        DBusSignalStream(
          _bus,
          sender: busName,
          interface: interface,
          name: name,
          path: path == null ? null : DBusObjectPath(path),
        );
    final controller = StreamController<void>();
    final subscriptions = [
      for (final s in [
        signals(
          'org.freedesktop.DBus.Properties',
          'PropertiesChanged',
          managerPath,
        ).where((s) => s.values.first.asString() == managerInterface),
        signals(settingsInterface, 'NewConnection', settingsPath),
        signals(settingsInterface, 'ConnectionRemoved', settingsPath),
        signals(connectionInterface, 'Updated'),
        signals(activeInterface, 'StateChanged'),
      ])
        s.listen((_) => controller.add(null)),
    ];
    controller.onCancel = () async {
      for (final s in subscriptions) {
        await s.cancel();
      }
    };
    return controller.stream;
  }
}
