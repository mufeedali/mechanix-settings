import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/exceptions/lighting_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/services/lighting_service.dart';
import 'lighting_repository.dart';

class LightingRepositoryImpl implements LightingRepository {
  final LightingService _service;

  /// The latest colour and brightness waiting to be sent, per zone.
  final Map<String, (int, int)> _pending = {};
  final Map<String, Future<void>> _sending = {};

  LightingRepositoryImpl({LightingService? service})
    : _service = service ?? LightingService();

  @override
  Future<bool> isAvailable() async {
    try {
      return await _service.isPresent();
    } catch (e, stack) {
      AppLogger.e(
        'Lighting: cannot look for the LED service: $e',
        stack: stack,
      );
      return false;
    }
  }

  @override
  Future<LightingSettings> load() async {
    try {
      return await _service.read();
    } catch (e, stack) {
      AppLogger.e('Lighting: cannot read settings: $e', stack: stack);
      throw const LightingLoadException();
    }
  }

  @override
  Stream<void> get changes => _service.changes;

  @override
  Future<void> setEnabled(bool enabled) =>
      _guard(() => _service.setEnabled(enabled));

  @override
  Future<void> setLinked(bool linked) =>
      _guard(() => _service.setLinked(linked));

  @override
  Future<void> setFollowDisplay(bool follow) =>
      _guard(() => _service.setFollowDisplay(follow));

  @override
  Future<void> setZone(String id, int color, int brightness) {
    _pending[id] = (color, brightness);
    // The callback must not return the removed future: whenComplete would wait on itself.
    return _sending[id] ??= _drain(id).whenComplete(() {
      _sending.remove(id);
    });
  }

  /// Sends the zone's pending value, then whatever arrived meanwhile, until none is left.
  Future<void> _drain(String id) async {
    while (true) {
      final next = _pending.remove(id);
      if (next == null) return;
      final (color, brightness) = next;
      await _guard(() => _service.setZone(id, color, brightness));
    }
  }

  Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on DBusMethodResponseException catch (e, stack) {
      AppLogger.e('Lighting: $e', stack: stack);
      if (e.errorName == 'org.freedesktop.DBus.Error.AccessDenied') {
        throw const LightingNotAllowedException();
      }
      throw const LightingUpdateException();
    } catch (e, stack) {
      AppLogger.e('Lighting: update failed: $e', stack: stack);
      throw const LightingUpdateException();
    }
  }

  @override
  Future<void> close() => _service.close();
}
