import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/lock_screen_exceptions.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_bloc.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_event.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_state.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';
import 'package:mechanix_settings/features/lock_screen/data/repositories/lock_screen_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockLockScreenRepository extends Mock implements LockScreenRepository {}

void main() {
  late MockLockScreenRepository repo;
  late StreamController<void> pinChanges;
  late StreamController<bool> autoSubmitChanges;

  setUp(() {
    repo = MockLockScreenRepository();
    pinChanges = StreamController<void>.broadcast();
    autoSubmitChanges = StreamController<bool>.broadcast();
    when(() => repo.getPinStatus()).thenAnswer((_) async => PinStatus.none);
    when(() => repo.getAutoSubmit()).thenAnswer((_) async => false);
    when(() => repo.pinChanges()).thenAnswer((_) => pinChanges.stream);
    when(
      () => repo.autoSubmitChanges(),
    ).thenAnswer((_) => autoSubmitChanges.stream);
  });

  tearDown(() async {
    await pinChanges.close();
    await autoSubmitChanges.close();
  });

  const ready = LockScreenState(status: LockScreenStatus.ready);
  const four = PinStatus(digits: 4);

  blocTest<LockScreenBloc, LockScreenState>(
    'loads the PIN and the auto-submit setting',
    build: () {
      when(() => repo.getPinStatus()).thenAnswer((_) async => four);
      when(() => repo.getAutoSubmit()).thenAnswer((_) async => true);
      return LockScreenBloc(repo);
    },
    act: (b) => b.add(const LockScreenStarted()),
    expect: () => [ready.copyWith(pin: four, autoSubmit: true)],
  );

  blocTest<LockScreenBloc, LockScreenState>(
    'is unavailable without mxpind',
    build: () {
      when(
        () => repo.getPinStatus(),
      ).thenThrow(const PinUnavailableException());
      return LockScreenBloc(repo);
    },
    act: (b) => b.add(const LockScreenStarted()),
    expect: () => [const LockScreenState(status: LockScreenStatus.unavailable)],
  );

  blocTest<LockScreenBloc, LockScreenState>(
    'sets a PIN and shows its length',
    build: () {
      when(() => repo.setPin('123456')).thenAnswer((_) async {});
      return LockScreenBloc(repo);
    },
    seed: () => ready,
    act: (b) {
      when(
        () => repo.getPinStatus(),
      ).thenAnswer((_) async => const PinStatus(digits: 6));
      b.add(const PinSetRequested('123456'));
    },
    expect: () => [
      ready.copyWith(busy: true),
      ready.copyWith(pin: const PinStatus(digits: 6)),
    ],
  );

  blocTest<LockScreenBloc, LockScreenState>(
    'a dismissed password prompt changes nothing and says so',
    build: () {
      when(() => repo.removePin()).thenThrow(const PinNotAuthorizedException());
      return LockScreenBloc(repo);
    },
    seed: () => ready.copyWith(pin: four),
    act: (b) => b.add(const PinRemoveRequested()),
    expect: () => [
      ready.copyWith(pin: four, busy: true),
      ready.copyWith(pin: four, error: LockScreenError.notAuthorized),
    ],
  );

  blocTest<LockScreenBloc, LockScreenState>(
    'a failed auto-submit write rolls back',
    build: () {
      when(
        () => repo.setAutoSubmit(true),
      ).thenThrow(const LockScreenSettingException());
      return LockScreenBloc(repo);
    },
    seed: () => ready.copyWith(pin: four),
    act: (b) => b.add(const AutoSubmitToggled(true)),
    expect: () => [
      ready.copyWith(pin: four, autoSubmit: true),
      ready.copyWith(pin: four, error: LockScreenError.settingFailed),
    ],
  );

  test('follows PIN changes made elsewhere', () async {
    final bloc = LockScreenBloc(repo)..add(const LockScreenStarted());
    addTearDown(bloc.close);
    await pumpEventQueue();
    when(() => repo.getPinStatus()).thenAnswer((_) async => four);
    pinChanges.add(null);
    autoSubmitChanges.add(true);
    await pumpEventQueue();
    expect(bloc.state.pin, four);
    expect(bloc.state.autoSubmit, isTrue);
  });

  test('validates PINs as mxpin does', () {
    for (final ok in ['1234', '123456']) {
      expect(PinStatus.isValid(ok), isTrue, reason: ok);
    }
    for (final bad in ['', '123', '12345', '1234567', '12a4', '١٢٣٤']) {
      expect(PinStatus.isValid(bad), isFalse, reason: bad);
    }
  });
}
