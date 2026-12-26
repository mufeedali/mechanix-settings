import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/developer/data/services/developer_service.dart';

/// Why a developer setting didn't change.
enum DeveloperError { notAuthorized, failed }

class DeveloperException implements Exception {
  final DeveloperError error;
  const DeveloperException(this.error);
}

abstract class DeveloperRepository {
  /// The USB modes offered; null without usb_moded.
  Future<List<String>?> usbModes();
  Future<String> usbMode();
  Future<void> setUsbMode(String mode);
  Stream<void> usbChanges();

  /// Whether the device has an SSH server.
  Future<bool> sshAvailable();
  Future<bool> sshEnabled();
  Future<void> setSshEnabled(bool on);

  Future<void> close();
}

class DeveloperRepositoryImpl implements DeveloperRepository {
  final DBusClient _bus;
  final UsbModeService _usb;
  final SshService _ssh;

  DeveloperRepositoryImpl._(this._bus)
    : _usb = UsbModeService(_bus),
      _ssh = SshService(_bus);

  factory DeveloperRepositoryImpl({DBusClient? bus}) =>
      DeveloperRepositoryImpl._(bus ?? DBusClient.system());

  Future<T> _guard<T>(String what, Future<T> Function() action) async {
    try {
      return await action();
    } on DBusAccessDeniedException {
      throw const DeveloperException(DeveloperError.notAuthorized);
    } on DBusMethodResponseException catch (e) {
      if (e.errorName ==
          'org.freedesktop.DBus.Error.InteractiveAuthorizationRequired') {
        throw const DeveloperException(DeveloperError.notAuthorized);
      }
      AppLogger.e("Failed to $what: ${e.errorName}");
      throw const DeveloperException(DeveloperError.failed);
    }
  }

  @override
  Future<List<String>?> usbModes() async {
    try {
      return await _usb.modes();
    } catch (e, stack) {
      AppLogger.e("No USB mode service", error: e, stack: stack);
      return null;
    }
  }

  @override
  Future<String> usbMode() => _guard('read the USB mode', _usb.current);

  @override
  Future<void> setUsbMode(String mode) =>
      _guard('set the USB mode', () => _usb.set(mode));

  @override
  Stream<void> usbChanges() => _usb.changes();

  @override
  Future<bool> sshAvailable() async {
    try {
      return await _ssh.available();
    } catch (e, stack) {
      AppLogger.e("Failed to look for sshd", error: e, stack: stack);
      return false;
    }
  }

  @override
  Future<bool> sshEnabled() => _guard('read SSH', _ssh.active);

  @override
  Future<void> setSshEnabled(bool on) =>
      _guard('change SSH', () => _ssh.setEnabled(on));

  @override
  Future<void> close() => _bus.close();
}
