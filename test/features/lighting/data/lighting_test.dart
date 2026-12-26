import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/lighting_exceptions.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';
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
      expect(s.zones.map((z) => (z.id, z.color, z.brightness)), [
        ('left', 0xFF0000, 180),
        ('right', 0x0000FF, 20),
      ]);
      expect(
        s.zones.first.effect.kind,
        LightingEffectKind.solid,
        reason: 'no Effects: the colour',
      );
    });

    test('reads effects and segment positions', () {
      final props = rp6Properties()
        ..['Effects'] = DBusDict(DBusSignature('s'), DBusSignature('s'), {
          const DBusString('left'): const DBusString(
            '{"kind":"wave","colors":["FF0000","0000FF"],"period_ms":2000}',
          ),
        })
        ..['SegmentPositions'] = DBusDict(
          DBusSignature('s'),
          DBusSignature('ad'),
          {
            const DBusString('left'): DBusArray.double([
              0.125,
              0.375,
              0.625,
              0.875,
            ]),
          },
        );
      final s = LightingSettings.fromProperties(props);
      final left = s.zones.first;
      expect(left.effect.kind, LightingEffectKind.wave);
      expect(left.effect.colors, [0xFF0000, 0x0000FF]);
      expect(left.effect.periodMs, 2000);
      expect(left.segments, [0.125, 0.375, 0.625, 0.875]);
      expect(s.zones.last.segments, [0.0], reason: 'no positions: one segment');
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
        linked
            .withZone('left', effect: LightingEffect.solid(0x00FF00))
            .zones
            .map((z) => z.color),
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
        when(() => service.setBrightness(any(), any())).thenAnswer((inv) async {
          sent.add(inv.positionalArguments[1] as int);
          if (sent.length == 1) await gate.future;
        });

        final calls = [
          for (var b = 1; b <= 5; b++) repository.setBrightness('left', b),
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

  group('LightingEffect', () {
    test('round-trips the service JSON', () {
      const json =
          '{"kind":"wave","colors":["FF0000","0000FF"],"period_ms":2000}';
      expect(LightingEffect.fromJson(json).toJson(), json);
      const custom =
          '{"kind":"custom","frames":[{"colors":["FF0000"],"hold_ms":100,"fade_ms":50}]}';
      expect(
        LightingEffect.fromJson(custom).toJson(),
        custom,
        reason: 'unknown fields kept',
      );
      expect(
        LightingEffect.fromJson('nonsense').kind,
        LightingEffectKind.solid,
      );
    });

    test('switching effect keeps what carries over', () {
      final solid = LightingEffect.solid(0x00C8FF).withPeriod(1500);
      final wave = solid.asKind(LightingEffectKind.wave, segments: 4);
      expect(wave.colors.first, 0x00C8FF);
      expect(wave.colors, hasLength(2));
      expect(wave.periodMs, 1500);
      final perLight = wave.asKind(LightingEffectKind.segments, segments: 4);
      expect(perLight.colors, hasLength(4));
      expect(perLight.withColor(2, 0x123456).colors[2], 0x123456);
      expect(LightingEffectKind.rainbow.isAnimated, isTrue);
      expect(LightingEffectKind.gradient.isAnimated, isFalse);
    });

    test('speed maps to a cycle length both ways', () {
      expect(LightingEffect.periodForSpeed(0), 8000);
      expect(LightingEffect.periodForSpeed(1), 500);
      for (final ms in [500, 1000, 3000, 8000]) {
        expect(
          LightingEffect.periodForSpeed(LightingEffect.speedForPeriod(ms)),
          closeTo(ms, ms * 0.01),
        );
      }
    });
  });
}
