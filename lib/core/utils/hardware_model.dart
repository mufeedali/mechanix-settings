import 'package:dbus/dbus.dart';

/// The device's model as systemd-hostnamed reports it (DMI, or HARDWARE_MODEL in
/// /etc/machine-info), such as "Retroid Pocket 6"; null when unknown or unreachable.
Future<String?> readHardwareModel() async {
  final client = DBusClient.system();
  try {
    final object = DBusRemoteObject(
      client,
      name: 'org.freedesktop.hostname1',
      path: DBusObjectPath('/org/freedesktop/hostname1'),
    );
    final value = await object.getProperty(
      'org.freedesktop.hostname1',
      'HardwareModel',
    );
    final model = value is DBusString ? value.value.trim() : '';
    return model.isEmpty ? null : model;
  } catch (_) {
    return null;
  } finally {
    await client.close();
  }
}
