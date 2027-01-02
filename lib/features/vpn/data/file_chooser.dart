import 'dart:math';

import 'package:dbus/dbus.dart';

/// The desktop portal's file chooser, on the session bus.
class FileChooser {
  static const String busName = 'org.freedesktop.portal.Desktop';
  static const String objectPath = '/org/freedesktop/portal/desktop';
  static const String interface = 'org.freedesktop.portal.FileChooser';

  final DBusClient _bus;
  FileChooser(this._bus);

  /// Asks for one file matching [patterns]; null if the user cancels.
  Future<Uri?> openFile({
    required String title,
    required String acceptLabel,
    required String filterName,
    required List<String> patterns,
  }) async {
    await _bus.ping();
    final token = 'mechanix_settings_${Random().nextInt(1 << 31)}';
    final sender = _bus.uniqueName.substring(1).replaceAll('.', '_');
    final handle = DBusObjectPath('$objectPath/request/$sender/$token');
    // Listen before asking, so a quick answer isn't missed.
    final response = DBusSignalStream(
      _bus,
      sender: busName,
      interface: 'org.freedesktop.portal.Request',
      name: 'Response',
      path: handle,
    ).first;
    await DBusRemoteObject(
      _bus,
      name: busName,
      path: DBusObjectPath(objectPath),
    ).callMethod(interface, 'OpenFile', [
      const DBusString(''),
      DBusString(title),
      DBusDict.stringVariant({
        'handle_token': DBusString(token),
        'modal': const DBusBoolean(true),
        'accept_label': DBusString(acceptLabel),
        'filters': DBusArray(DBusSignature('(sa(us))'), [
          DBusStruct([
            DBusString(filterName),
            DBusArray(DBusSignature('(us)'), [
              for (final p in patterns)
                DBusStruct([const DBusUint32(0), DBusString(p)]),
            ]),
          ]),
        ]),
      }),
    ], replySignature: DBusSignature('o'));
    final signal = await response;
    if (signal.values[0].asUint32() != 0) return null;
    final uris = signal.values[1].asStringVariantDict()['uris'];
    final first = uris?.asStringArray().firstOrNull;
    return first == null ? null : Uri.parse(first);
  }
}
