import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/display_exceptions.dart';
import 'package:mechanix_settings/features/display/data/models/display_change.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository_impl.dart';
import 'package:mechanix_settings/features/display/data/services/brightness_service.dart';
import 'package:mechanix_settings/features/display/data/services/power_schema.dart';
import 'package:mxconfig_dart/mxconfig.dart';
import 'package:mxconfig_dart/testing.dart';

/// mxbrightnessd's properties, in memory.
class FakeBrightnessService implements BrightnessService {
  double level = 0.5;
  bool autoMode = true;
  bool sensor = false;
  bool fail = false;
  bool closed = false;
  final controller = StreamController<DisplayChange>.broadcast();

  void _check() {
    if (fail) throw Exception('mxbrightnessd is gone');
  }

  @override
  Future<double> brightness() async {
    _check();
    return level;
  }

  @override
  Future<void> setBrightness(double value) async {
    _check();
    level = value;
  }

  @override
  Future<bool> auto() async {
    _check();
    return autoMode;
  }

  @override
  Future<void> setAuto(bool enabled) async {
    _check();
    autoMode = enabled;
  }

  @override
  Future<bool> autoAvailable() async {
    _check();
    return sensor;
  }

  @override
  Stream<DisplayChange> changes() => controller.stream;

  @override
  Future<void> close() async => closed = true;
}

void main() {
  late Directory tempDir;
  late FakeBrightnessService brightness;
  late DisplayRepositoryImpl repository;
  late Settings power;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('display-repo');
    power = await openIn(userDir: tempDir.path, schemaToml: powerSchema);
    brightness = FakeBrightnessService();
    repository = DisplayRepositoryImpl(
      brightness: brightness,
      openPower: () async => power,
    );
    await repository.init();
  });

  tearDown(() async {
    await repository.close();
    await brightness.controller.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Initialization', () {
    test('opens mxpowerd settings once', () async {
      var opens = 0;
      final repo = DisplayRepositoryImpl(
        brightness: brightness,
        openPower: () async {
          opens++;
          return power;
        },
      );
      await repo.init();
      await repo.getScreenTimeout();
      expect(opens, equals(1));
    });

    test('a failed open throws DisplayInitializationException', () {
      final repo = DisplayRepositoryImpl(
        brightness: brightness,
        openPower: () async => throw Exception('open failed'),
      );
      expect(repo.init, throwsA(isA<DisplayInitializationException>()));
    });
  });

  group('Brightness', () {
    test('reads and writes mxbrightnessd', () async {
      brightness.level = 0.7;
      expect(await repository.getBrightness(), equals(0.7));
      await repository.setBrightness(1.4);
      expect(brightness.level, equals(1.0));
    });

    test('auto mode and light sensor', () async {
      expect(await repository.getAutoBrightness(), isTrue);
      await repository.setAutoBrightness(false);
      expect(brightness.autoMode, isFalse);
      expect(await repository.getAutoBrightnessAvailable(), isFalse);
    });

    test('mxbrightnessd failures map to display exceptions', () async {
      brightness.fail = true;
      expect(repository.getBrightness, throwsA(isA<GetBrightnessException>()));
      expect(
        () => repository.setBrightness(0.5),
        throwsA(isA<SetBrightnessException>()),
      );
      expect(
        repository.getAutoBrightness,
        throwsA(isA<GetAutoBrightnessException>()),
      );
      expect(
        () => repository.setAutoBrightness(true),
        throwsA(isA<SetAutoBrightnessException>()),
      );
      // Unknown means offer the switch.
      expect(await repository.getAutoBrightnessAvailable(), isTrue);
    });
  });

  group('Screen timeout', () {
    test("defaults to mxpowerd's 60 seconds", () async {
      expect(await repository.getScreenTimeout(), equals(60));
    });

    test('writes screen.timeout and clears keep awake', () async {
      power.setBool('screen.keep_awake', true);
      await repository.setScreenTimeout(120);
      expect(power.getInt('screen.timeout'), equals(120));
      expect(power.getBool('screen.keep_awake'), isFalse);
      expect(await repository.getScreenTimeout(), equals(120));
    });

    test('never is keep awake, keeping the timeout', () async {
      await repository.setScreenTimeout(300);
      await repository.setScreenTimeout(0);
      expect(power.getBool('screen.keep_awake'), isTrue);
      expect(power.getInt('screen.timeout'), equals(300));
      expect(await repository.getScreenTimeout(), equals(0));
    });

    test("clamps to mxpowerd's range", () async {
      await repository.setScreenTimeout(5);
      expect(power.getInt('screen.timeout'), equals(10));
      await repository.setScreenTimeout(7200);
      expect(power.getInt('screen.timeout'), equals(1800));
    });
  });

  group('Changes', () {
    test('passes on mxbrightnessd changes', () async {
      final next = repository.changes().first;
      await pumpEventQueue();
      brightness.controller.add(const BrightnessChange(0.3));
      final change = await next;
      expect(change, isA<BrightnessChange>());
      expect((change as BrightnessChange).value, equals(0.3));
    });

    test('reports the effective timeout when keep awake changes', () async {
      final next = repository.changes().firstWhere(
        (c) => c is ScreenTimeoutChange,
      );
      await pumpEventQueue();
      power.setBool('screen.keep_awake', true);
      final change = await next.timeout(const Duration(seconds: 5));
      expect((change as ScreenTimeoutChange).value, equals(0));
    });
  });

  test('close releases mxbrightnessd', () async {
    final repo = DisplayRepositoryImpl(
      brightness: brightness,
      openPower: () async => power,
    );
    await repo.close();
    expect(brightness.closed, isTrue);
  });
}
