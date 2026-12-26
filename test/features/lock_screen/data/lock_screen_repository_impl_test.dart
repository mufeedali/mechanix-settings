import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/lock_screen_exceptions.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';
import 'package:mechanix_settings/features/lock_screen/data/repositories/lock_screen_repository_impl.dart';
import 'package:mechanix_settings/features/lock_screen/data/services/pin_service.dart';
import 'package:mechanix_settings/generated/lockscreen.dart';
import 'package:mxconfig_dart/testing.dart';

/// mxpind, in memory.
class FakePinService implements PinService {
  PinStatus current = PinStatus.none;
  Object? failWith;
  final sets = <String>[];
  final changes_ = StreamController<void>.broadcast();

  @override
  Future<PinStatus> status() async => current;

  @override
  Future<void> set(String pin) async {
    if (failWith != null) throw failWith!;
    sets.add(pin);
    current = PinStatus(digits: pin.length);
  }

  @override
  Future<void> unset() async {
    if (failWith != null) throw failWith!;
    current = PinStatus.none;
  }

  @override
  Stream<void> changes() => changes_.stream;

  @override
  Future<void> close() => changes_.close();
}

void main() {
  late Directory dir;
  late LockscreenSettings settings;
  late FakePinService pin;
  late LockScreenRepositoryImpl repo;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('lockscreen-repo');
    await useUserDir(dir.path);
    settings = await LockscreenSettings.open();
    pin = FakePinService();
    repo = LockScreenRepositoryImpl(
      pin: pin,
      openSettings: () async => settings,
    );
  });

  tearDown(() async {
    await repo.close();
    dir.deleteSync(recursive: true);
  });

  test('sets, reports and removes the PIN', () async {
    await repo.setPin('2468');
    expect(pin.sets, ['2468']);
    expect((await repo.getPinStatus()).digits, 4);
    await repo.removePin();
    expect((await repo.getPinStatus()).isSet, isFalse);
  });

  test('refuses a malformed PIN without asking mxpind', () async {
    expect(() => repo.setPin('12345'), throwsA(isA<InvalidPinException>()));
    expect(pin.sets, isEmpty);
  });

  test('passes on a refused password prompt', () async {
    pin.failWith = const PinNotAuthorizedException();
    expect(
      () => repo.setPin('1234'),
      throwsA(isA<PinNotAuthorizedException>()),
    );
  });

  test('auto-submit is the lock screen\'s own setting', () async {
    expect(await repo.getAutoSubmit(), isFalse);
    final next = repo.autoSubmitChanges().first;
    await pumpEventQueue();
    await repo.setAutoSubmit(true);
    expect(settings.pinAutoSubmit, isTrue);
    expect(await next.timeout(const Duration(seconds: 5)), isTrue);
  });
}
