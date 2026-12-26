import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/sleep/blocs/sleep_bloc.dart';
import 'package:mechanix_settings/features/sleep/data/sleep_repository.dart';
import 'package:mechanix_settings/features/sleep/presentation/sleep_screen.dart';
import 'package:mechanix_settings/generated/power.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockSleepRepository extends Mock implements SleepRepository {}

class MockSleepBloc extends MockBloc<SleepEvent, SleepState>
    implements SleepBloc {}

void main() {
  late MockSleepRepository repo;
  late StreamController<void> changes;

  const settings = SleepSettings(
    powerKey: SleepPowerKey.sleep,
    whenIdle: true,
    suspends: true,
  );
  final ready = const SleepState().withSettings(settings);

  setUp(() {
    repo = MockSleepRepository();
    changes = StreamController<void>.broadcast();
    when(() => repo.read()).thenAnswer((_) async => settings);
    when(() => repo.changes()).thenAnswer((_) => changes.stream);
    when(() => repo.writeFailures()).thenAnswer((_) => const Stream.empty());
  });
  tearDown(() => changes.close());

  blocTest<SleepBloc, SleepState>(
    'loads mxpowerd\'s sleep settings',
    build: () => SleepBloc(repo),
    act: (b) => b.add(const SleepStarted()),
    expect: () => [ready],
  );

  blocTest<SleepBloc, SleepState>(
    'a refused write goes back and says so',
    build: () {
      when(
        () => repo.setWhenIdle(false),
      ).thenThrow(const SleepWriteException());
      return SleepBloc(repo);
    },
    seed: () => ready,
    act: (b) => b.add(const SleepWhenIdleToggled(false)),
    expect: () => [
      ready.copyWith(whenIdle: false),
      ready.copyWith(failed: true),
    ],
  );

  test('follows changes made elsewhere', () async {
    final bloc = SleepBloc(repo)..add(const SleepStarted());
    addTearDown(bloc.close);
    await pumpEventQueue();
    when(() => repo.read()).thenAnswer(
      (_) async => const SleepSettings(
        powerKey: SleepPowerKey.screenOff,
        whenIdle: false,
        suspends: true,
      ),
    );
    changes.add(null);
    await pumpEventQueue();
    expect(bloc.state.powerKey, SleepPowerKey.screenOff);
    expect(bloc.state.whenIdle, isFalse);
  });

  Future<AppLocalizations> pump(WidgetTester tester, SleepBloc bloc) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<SleepBloc>.value(
          value: bloc,
          child: const SleepScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.of(tester.element(find.byType(SleepScreen)))!;
  }

  testWidgets('picks the power button action', (tester) async {
    final bloc = MockSleepBloc();
    when(() => bloc.state).thenReturn(ready);
    final l10n = await pump(tester, bloc);
    expect(find.text(l10n.sleepPowerKeySleep), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sleep_power_key')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('power_key_screen-off')));
    await tester.pumpAndSettle();
    verify(
      () => bloc.add(const PowerKeySelected(SleepPowerKey.screenOff)),
    ).called(1);
  });

  testWidgets('says when the device doesn\'t suspend', (tester) async {
    final bloc = MockSleepBloc();
    when(() => bloc.state).thenReturn(ready.copyWith(suspends: false));
    final l10n = await pump(tester, bloc);
    expect(find.text(l10n.sleepNoSuspendHint), findsOneWidget);
  });
}
