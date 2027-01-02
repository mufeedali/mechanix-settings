import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/updates/data/update_service.dart';
import 'package:mechanix_settings/features/updates/data/updates.dart';

abstract class UpdatesRepository {
  /// What the update service reports; null without one.
  Future<Updates?> read();
  Future<void> check();
  Future<void> update();
  Future<void> cancel();
  Future<void> setChannel(String tag);
  Future<void> rollback();
  Future<void> restart();
  Stream<void> changes();
  Future<void> close();
}

class UpdatesRepositoryImpl implements UpdatesRepository {
  final DBusClient _bus;
  final UpdateService _service;

  UpdatesRepositoryImpl._(this._bus) : _service = UpdateService(_bus);

  factory UpdatesRepositoryImpl({DBusClient? bus}) =>
      UpdatesRepositoryImpl._(bus ?? DBusClient.system());

  @override
  Future<Updates?> read() async {
    try {
      return await _service.read();
    } catch (e, stack) {
      AppLogger.e("Failed to read the update service", error: e, stack: stack);
      return null;
    }
  }

  @override
  Future<void> check() => _service.check();

  @override
  Future<void> update() => _service.update();

  @override
  Future<void> cancel() => _service.cancel();

  @override
  Future<void> setChannel(String tag) => _service.setChannel(tag);

  @override
  Future<void> rollback() => _service.rollback();

  @override
  Future<void> restart() => _service.restart();

  @override
  Stream<void> changes() => _service.changes();

  @override
  Future<void> close() => _bus.close();
}
