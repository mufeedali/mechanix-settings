import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/lighting_exceptions.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/repositories/lighting_repository_impl.dart';
import 'package:mechanix_settings/features/lighting/data/services/lighting_service.dart';
import 'package:mocktail/mocktail.dart';

class MockLightingService extends Mock implements LightingService {}

DBusStruct zone(String id, String label, int color, int brightness) =>
    DBusStruct([
      DBusString(id),
      DBusString(label),
      DBusUint32(color),
      DBusByte(brightness),
    ]);

Map<String, DBusValue> rp6Properties({bool available = true}) => {
  'Available': DBusBoolean(available),
  'Device': const DBusString('Retroid Pocket 6'),
  'Enabled': const DBusBoolean(true),
  'Linked': const DBusBoolean(false),
  'FollowDisplay': const DBusBoolean(true),
  'Zones': DBusArray(DBusSignature('(ssuy)'), [
    zone('left', 'Left stick', 0xFF0000, 180),
    zone('right', 'Right stick', 0x0000FF, 20),
  ]),
};

void main() {
  group('LightingSettings.fromProperties', () {
    test('reads the service properties', () {
      final s = LightingSettings.fromProperties(rp6Properties());
      expect(s.available, isTrue);
      expect(s.enabled, isTrue);
      expect(s.linked, isFalse);
      expect(s.followDisplay, isTrue);
      expect(s.zones, const [
        LightingZone(
          id: 'left',
          label: 'Left stick',
          color: 0xFF0000,
          brightness: 180,
        ),
        LightingZone(
          id: 'right',
          label: 'Right stick',
          color: 0x0000FF,
          brightness: 20,
        ),
      ]);
    });

    test('no zones or no hardware means unavailable', () {
      expect(LightingSettings.fromProperties(const {}).available, isFalse);
      expect(
        LightingSettings.fromProperties(
          rp6Properties(available: false),
        ).available,
        isFalse,
      );
    });

    test('a linked zone change reaches every zone', () {
      final unlinked = LightingSettings.fromProperties(rp6Properties());
      final linked = unlinked.copyWith(linked: true);
      expect(
        unlinked.withZone('left', brightness: 5).zones.map((z) => z.brightness),
        [5, 20],
      );
      expect(
        linked.withZone('left', color: 0x00FF00).zones.map((z) => z.color),
        [0x00FF00, 0x00FF00],
      );
    });
  });

  group('LightingRepositoryImpl', () {
    late MockLightingService service;
    late LightingRepositoryImpl repository;

    setUp(() {
      service = MockLightingService();
      repository = LightingRepositoryImpl(service: service);
    });

    test(
      'a burst of zone changes sends the first and then only the latest',
      () async {
        final sent = <int>[];
        final gate = Completer<void>();
        when(() => service.setZone(any(), any(), any())).thenAnswer((
          inv,
        ) async {
          sent.add(inv.positionalArguments[2] as int);
          if (sent.length == 1) await gate.future;
        });

        final calls = [
          for (var b = 1; b <= 5; b++) repository.setZone('left', 0xFFFFFF, b),
        ];
        gate.complete();
        await Future.wait(calls);

        expect(sent, [1, 5]);
      },
    );

    test('access denied is reported as not allowed', () async {
      when(() => service.setEnabled(any())).thenThrow(
        DBusMethodResponseException(
          DBusMethodErrorResponse('org.freedesktop.DBus.Error.AccessDenied'),
        ),
      );
      expect(
        () => repository.setEnabled(true),
        throwsA(isA<LightingNotAllowedException>()),
      );
    });

    test('other failures are update failures', () async {
      when(() => service.setLinked(any())).thenThrow(StateError('bus gone'));
      expect(
        () => repository.setLinked(true),
        throwsA(isA<LightingUpdateException>()),
      );
    });

    test('a missing bus means no lights', () async {
      when(() => service.isPresent()).thenThrow(StateError('no system bus'));
      expect(await repository.isAvailable(), isFalse);
    });
  });
}
