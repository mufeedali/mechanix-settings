import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/exceptions/lighting_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';
import 'package:mechanix_settings/features/lighting/data/services/lighting_service.dart';
import 'lighting_repository.dart';

class LightingRepositoryImpl implements LightingRepository {
  final LightingService _service;

  /// The latest call waiting to be sent, per kind and zone (e.g. `effect:left`).
  final Map<String, Future<void> Function()> _pending = {};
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
  Future<void> setEffect(String id, LightingEffect effect) =>
      _latest('effect:$id', () => _service.setEffect(id, effect.toJson()));

  @override
  Future<void> setBrightness(String id, int brightness) =>
      _latest('brightness:$id', () => _service.setBrightness(id, brightness));

  /// Sends [call] for [key] unless a newer one arrives first; one call per key is in flight.
  Future<void> _latest(String key, Future<void> Function() call) {
    _pending[key] = call;
    // The callback must not return the removed future: whenComplete would wait on itself.
    return _sending[key] ??= _drain(key).whenComplete(() {
      _sending.remove(key);
    });
  }

  /// Sends the key's pending call, then whatever arrived meanwhile, until none is left.
  Future<void> _drain(String key) async {
    while (true) {
      final next = _pending.remove(key);
      if (next == null) return;
      await _guard(next);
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
