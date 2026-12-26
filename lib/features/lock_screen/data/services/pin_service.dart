import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/exceptions/lock_screen_exceptions.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';

/// mxpind on the system bus (`org.mechanix.Pin1`, part of mechanix-launcher's
/// mxpin): the caller's own lock screen PIN. Changes ask for the user's
/// password through polkit.
class PinService {
  static const String busName = 'org.mechanix.Pin1';
  static const String objectPath = '/org/mechanix/Pin1';
  static const String interface = 'org.mechanix.Pin1';

  final DBusClient? _injectedClient;
  DBusClient? _client;
  DBusRemoteObject? _object;

  PinService({DBusClient? client}) : _injectedClient = client;

  DBusRemoteObject get _remote {
    _client ??= _injectedClient ?? DBusClient.system();
    return _object ??= DBusRemoteObject(
      _client!,
      name: busName,
      path: DBusObjectPath(objectPath),
    );
  }

  Future<PinStatus> status() async {
    final reply = await _call(
      'Status',
      const [],
      replySignature: DBusSignature('yut'),
    );
    final values = reply.returnValues;
    return PinStatus(
      digits: values[0].asByte(),
      attemptsLeft: values[1].asUint32(),
      wait: Duration(milliseconds: values[2].asUint64()),
    );
  }

  /// Sets the PIN. It goes through a pipe, never in the message itself.
  Future<void> set(String pin) async {
    final pipe = await Pipe.create();
    pipe.write.add(utf8.encode(pin));
    await pipe.write.close();
    await _call('Set', [
      DBusUnixFd(ResourceHandle.fromReadPipe(pipe.read)),
    ], interactive: true);
  }

  Future<void> unset() => _call('Unset', const [], interactive: true);

  /// Fires after any PIN is set or removed.
  Stream<void> changes() => DBusRemoteObjectSignalStream(
    object: _remote,
    interface: interface,
    name: 'Changed',
  ).map((_) {});

  Future<DBusMethodSuccessResponse> _call(
    String method,
    List<DBusValue> args, {
    DBusSignature? replySignature,
    bool interactive = false,
  }) async {
    try {
      return await _remote.callMethod(
        interface,
        method,
        args,
        replySignature: replySignature ?? DBusSignature.empty,
        allowInteractiveAuthorization: interactive,
      );
    } on DBusAccessDeniedException {
      throw const PinNotAuthorizedException();
    } on DBusInvalidArgsException {
      throw const InvalidPinException();
    } on DBusServiceUnknownException {
      throw const PinUnavailableException();
    } on DBusMethodResponseException catch (e) {
      throw PinChangeException(e.errorName);
    }
  }

  Future<void> close() async {
    if (_injectedClient == null) await _client?.close();
    _client = null;
    _object = null;
  }
}
