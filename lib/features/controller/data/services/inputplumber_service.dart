import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/generated/input.dart';

/// InputPlumber on the system bus: the virtual controller its composite
/// devices (the device's built-in pad) present to apps.
class InputPlumberService {
  static const String busName = 'org.shadowblip.InputPlumber';
  static const String rootPath = '/org/shadowblip/InputPlumber';
  static const String compositeIface = 'org.shadowblip.Input.CompositeDevice';

  final DBusClient? _injectedClient;
  DBusClient? _client;

  InputPlumberService({DBusClient? client}) : _injectedClient = client;

  DBusClient get _bus => _client ??= _injectedClient ?? DBusClient.system();

  /// The composite devices' object paths; empty without InputPlumber.
  Future<List<DBusObjectPath>> compositeDevices() async {
    try {
      final root = DBusRemoteObject(
        _bus,
        name: busName,
        path: DBusObjectPath(rootPath),
      );
      final node = await root.introspect();
      return [
        for (final child in node.children)
          if (child.name?.startsWith('CompositeDevice') ?? false)
            DBusObjectPath('$rootPath/${child.name}'),
      ];
    } on DBusServiceUnknownException {
      return const [];
    }
  }

  /// The targets to present for [target]: the pad, plus a keyboard and mouse
  /// for the device's extra buttons, and a touchpad beside pads without one.
  static List<String> targetsFor(GamepadTarget target) => [
    target.value,
    'keyboard',
    'mouse',
    if (target != GamepadTarget.ds5) 'touchpad',
  ];

  /// Presents [target] on every composite device.
  Future<void> apply(GamepadTarget target) async {
    for (final path in await compositeDevices()) {
      await DBusRemoteObject(_bus, name: busName, path: path).callMethod(
        compositeIface,
        'SetTargetDevices',
        [DBusArray.string(targetsFor(target))],
        replySignature: DBusSignature.empty,
      );
    }
  }

  Future<void> close() async {
    if (_injectedClient == null) await _client?.close();
    _client = null;
  }
}
