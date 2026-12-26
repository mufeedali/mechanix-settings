import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/performance_exceptions.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_bloc.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_event.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_state.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';
import 'package:mechanix_settings/features/performance/data/repositories/performance_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockPerformanceRepository extends Mock implements PerformanceRepository {}

void main() {
  late MockPerformanceRepository repo;
  late StreamController<void> changes;

  const profile = Choice(available: ['Eco', 'Balanced'], current: 'Balanced');
  const gpu = GpuPerformance(
    level: Choice(available: ['auto', 'manual'], current: 'auto'),
    manualClock: 680,
    manualClockMin: 220,
    manualClockMax: 680,
  );
  const device = Performance(profile: profile, gpu: gpu);
  const ready = PerformanceState(loaded: true, performance: device);

  setUp(() {
    repo = MockPerformanceRepository();
    changes = StreamController<void>.broadcast();
    when(() => repo.read()).thenAnswer((_) async => device);
    when(() => repo.changes()).thenAnswer((_) => changes.stream);
  });
  tearDown(() => changes.close());

  blocTest<PerformanceBloc, PerformanceState>(
    'loads what the device offers',
    build: () => PerformanceBloc(repo),
    act: (b) => b.add(const PerformanceStarted()),
    expect: () => [ready],
    verify: (b) => expect(b.state.available, isTrue),
  );

  test('a device without SteamOS Manager offers no page', () async {
    when(() => repo.read()).thenAnswer((_) async => Performance.none);
    final bloc = PerformanceBloc(repo)..add(const PerformanceStarted());
    addTearDown(bloc.close);
    await pumpEventQueue();
    expect(bloc.state.loaded, isTrue);
    expect(bloc.state.available, isFalse);
  });

  blocTest<PerformanceBloc, PerformanceState>(
    'selects a profile at once',
    build: () {
      when(() => repo.setProfile('Eco')).thenAnswer((_) async {});
      return PerformanceBloc(repo);
    },
    seed: () => ready,
    act: (b) => b.add(const ProfileSelected('Eco')),
    expect: () => [
      ready.copyWith(
        performance: device.copyWith(profile: profile.withCurrent('Eco')),
      ),
    ],
  );

  blocTest<PerformanceBloc, PerformanceState>(
    'a refused write goes back and says so',
    build: () {
      when(
        () => repo.setGpuLevel('manual'),
      ).thenThrow(const SetPerformanceException('GPU performance level'));
      return PerformanceBloc(repo);
    },
    seed: () => ready,
    act: (b) => b.add(const GpuManualToggled(true)),
    expect: () => [
      ready.copyWith(
        performance: device.copyWith(
          gpu: gpu.copyWith(level: gpu.level.withCurrent('manual')),
        ),
      ),
      ready.copyWith(failed: true),
    ],
  );

  blocTest<PerformanceBloc, PerformanceState>(
    'manual off goes back to auto',
    build: () {
      when(() => repo.setGpuLevel('auto')).thenAnswer((_) async {});
      return PerformanceBloc(repo);
    },
    seed: () => ready.copyWith(
      performance: device.copyWith(
        gpu: gpu.copyWith(level: gpu.level.withCurrent('manual')),
      ),
    ),
    act: (b) => b.add(const GpuManualToggled(false)),
    expect: () => [ready],
    verify: (_) => verify(() => repo.setGpuLevel('auto')).called(1),
  );

  test('follows changes made elsewhere', () async {
    final bloc = PerformanceBloc(repo)..add(const PerformanceStarted());
    addTearDown(bloc.close);
    await pumpEventQueue();
    when(() => repo.read()).thenAnswer(
      (_) async => device.copyWith(profile: profile.withCurrent('Eco')),
    );
    changes.add(null);
    await pumpEventQueue();
    expect(bloc.state.performance.profile!.current, 'Eco');
  });
}
