import 'package:dbus/dbus.dart';

/// The USB mode, through usb_moded's D-Bus API (usb-signaller and usb_moded
/// both serve it): what the device is to a computer it's plugged into.
class UsbModeService {
  static const String busName = 'com.meego.usb_moded';
  static const String objectPath = '/com/meego/usb_moded';
  static const String interface = 'com.meego.usb_moded';

  final DBusClient _bus;
  UsbModeService(this._bus);

  DBusRemoteObject get _remote =>
      DBusRemoteObject(_bus, name: busName, path: DBusObjectPath(objectPath));

  Future<String> _string(
    String method, [
    List<DBusValue> args = const [],
  ]) async {
    final reply = await _remote.callMethod(
      interface,
      method,
      args,
      replySignature: DBusSignature('s'),
    );
    return reply.returnValues.first.asString();
  }

  /// The modes the device offers; null without usb_moded.
  Future<List<String>?> modes() async {
    try {
      final list = await _string('get_modes');
      return [
        for (final m in list.split(','))
          if (m.trim().isNotEmpty) m.trim(),
      ];
    } on DBusServiceUnknownException {
      return null;
    }
  }

  Future<String> current() => _string('mode_request');

  /// Switches now; the configured default comes back at the next boot.
  Future<void> set(String mode) => _string('set_mode', [DBusString(mode)]);

  /// The mode as it changes (usb_moded's event signal carries mode names
  /// among cable events).
  Stream<void> changes() => DBusRemoteObjectSignalStream(
    object: _remote,
    interface: interface,
    name: 'sig_usb_event_ind',
  ).map((_) {});
}

/// The SSH server, through systemd's D-Bus API; changing it asks for an
/// administrator's password through polkit.
class SshService {
  static const String unit = 'sshd.service';
  static const _systemd = 'org.freedesktop.systemd1';
  static const _manager = 'org.freedesktop.systemd1.Manager';
  static const _unitIface = 'org.freedesktop.systemd1.Unit';

  final DBusClient _bus;
  SshService(this._bus);

  DBusRemoteObject get _systemdManager => DBusRemoteObject(
    _bus,
    name: _systemd,
    path: DBusObjectPath('/org/freedesktop/systemd1'),
  );

  /// Whether sshd is installed.
  Future<bool> available() async {
    try {
      await _systemdManager.callMethod(_manager, 'GetUnitFileState', [
        const DBusString(unit),
      ], replySignature: DBusSignature('s'));
      return true;
    } on DBusMethodResponseException {
      return false;
    }
  }

  /// Running now; the toggle also keeps it across restarts.
  Future<bool> active() async {
    final reply = await _systemdManager.callMethod(_manager, 'LoadUnit', [
      const DBusString(unit),
    ], replySignature: DBusSignature('o'));
    final path = reply.returnValues.first.asObjectPath();
    final state = await DBusRemoteObject(
      _bus,
      name: _systemd,
      path: path,
    ).getProperty(_unitIface, 'ActiveState', signature: DBusSignature('s'));
    return state.asString() == 'active';
  }

  Future<void> setEnabled(bool on) async {
    final files = DBusArray.string([unit]);
    if (on) {
      await _systemdManager.callMethod(
        _manager,
        'EnableUnitFiles',
        [files, const DBusBoolean(false), const DBusBoolean(false)],
        replySignature: DBusSignature('ba(sss)'),
        allowInteractiveAuthorization: true,
      );
      await _systemdManager.callMethod(
        _manager,
        'StartUnit',
        [const DBusString(unit), const DBusString('replace')],
        replySignature: DBusSignature('o'),
        allowInteractiveAuthorization: true,
      );
    } else {
      await _systemdManager.callMethod(
        _manager,
        'DisableUnitFiles',
        [files, const DBusBoolean(false)],
        replySignature: DBusSignature('a(sss)'),
        allowInteractiveAuthorization: true,
      );
      await _systemdManager.callMethod(
        _manager,
        'StopUnit',
        [const DBusString(unit), const DBusString('replace')],
        replySignature: DBusSignature('o'),
        allowInteractiveAuthorization: true,
      );
    }
  }
}
