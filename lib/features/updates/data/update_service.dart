import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/updates/data/updates.dart';

/// Why an update action didn't happen.
enum UpdateError { notAuthorized, busy, failed }

class UpdateException implements Exception {
  final UpdateError error;
  final String message;
  const UpdateException(this.error, [this.message = '']);
}

/// The OS update service on the system bus, and logind for the restart.
class UpdateService {
  static const String busName = 'dev.mufeed.Uru.Update1';
  static const String objectPath = '/dev/mufeed/Uru/Update1';
  static const String interface = 'dev.mufeed.Uru.Update1';

  final DBusClient _bus;
  UpdateService(this._bus);

  DBusRemoteObject get _remote =>
      DBusRemoteObject(_bus, name: busName, path: DBusObjectPath(objectPath));

  /// Everything it reports; null without the service.
  Future<Updates?> read() async {
    final Map<String, DBusValue> p;
    try {
      p = await _remote.getAllProperties(interface);
    } on DBusServiceUnknownException {
      return null;
    }
    String s(String k) => (p[k] as DBusString?)?.value ?? '';
    bool b(String k) => (p[k] as DBusBoolean?)?.value ?? false;
    final checked = (p['LastChecked'] as DBusUint64?)?.value ?? 0;
    final channels = p['Channels'] is DBusArray
        ? [
            for (final c in (p['Channels'] as DBusArray).children)
              if (c is DBusStruct && c.children.length == 2)
                (c.children[0].asString(), c.children[1].asString()),
          ]
        : <(String, String)>[];
    return Updates(
      state: s('State').isEmpty ? 'idle' : s('State'),
      progress: (p['Progress'] as DBusDouble?)?.value ?? 0,
      phase: s('Phase'),
      canCancel: b('CanCancel'),
      channel: s('Channel'),
      channels: channels,
      bootedVersion: s('BootedVersion'),
      stagedVersion: s('StagedVersion'),
      rollbackVersion: s('RollbackVersion'),
      rollbackQueued: b('RollbackQueued'),
      updateAvailable: b('UpdateAvailable'),
      availableVersion: s('AvailableVersion'),
      lastChecked: checked == 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(checked * 1000),
      lastError: s('LastError'),
    );
  }

  Future<void> _call(
    String method, [
    List<DBusValue> args = const [],
    DBusSignature? reply,
  ]) async {
    try {
      await _remote.callMethod(
        interface,
        method,
        args,
        replySignature: reply ?? DBusSignature.empty,
        allowInteractiveAuthorization: true,
      );
    } on DBusAccessDeniedException {
      throw const UpdateException(UpdateError.notAuthorized);
    } on DBusMethodResponseException catch (e) {
      final message = e.response.values.isNotEmpty
          ? e.response.values.first.asString()
          : e.errorName;
      throw UpdateException(
        message.startsWith('busy') ? UpdateError.busy : UpdateError.failed,
        message,
      );
    }
  }

  Future<void> check() => _call('Check', const [], DBusSignature('bs'));
  Future<void> update() => _call('Update');
  Future<void> cancel() => _call('Cancel');
  Future<void> setChannel(String tag) => _call('SetChannel', [DBusString(tag)]);
  Future<void> rollback() => _call('Rollback');

  /// Restarts the device, through logind.
  Future<void> restart() async {
    try {
      await DBusRemoteObject(
        _bus,
        name: 'org.freedesktop.login1',
        path: DBusObjectPath('/org/freedesktop/login1'),
      ).callMethod(
        'org.freedesktop.login1.Manager',
        'Reboot',
        [const DBusBoolean(true)],
        replySignature: DBusSignature.empty,
        allowInteractiveAuthorization: true,
      );
    } on DBusAccessDeniedException {
      throw const UpdateException(UpdateError.notAuthorized);
    } on DBusMethodResponseException catch (e) {
      throw UpdateException(UpdateError.failed, e.errorName);
    }
  }

  /// Fires when anything it reports changes, or an operation finishes.
  Stream<void> changes() => _remote.propertiesChanged
      .where((s) => s.propertiesInterface == interface)
      .map((_) {});
}
