import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/lighting_exceptions.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_bloc.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_event.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_state.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/repositories/lighting_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockLightingRepository extends Mock implements LightingRepository {}

const left = LightingZone(
  id: 'left',
  label: 'Left stick',
  color: 0xFF0000,
  brightness: 180,
);
const right = LightingZone(
  id: 'right',
  label: 'Right stick',
  color: 0x0000FF,
  brightness: 20,
);
const settings = LightingSettings(
  available: true,
  enabled: true,
  linked: false,
  followDisplay: true,
  zones: [left, right],
);

void main() {
  late MockLightingRepository repository;
  late StreamController<void> changes;

  setUp(() {
    repository = MockLightingRepository();
    changes = StreamController<void>.broadcast();
    when(() => repository.isAvailable()).thenAnswer((_) async => true);
    when(() => repository.load()).thenAnswer((_) async => settings);
    when(() => repository.changes).thenAnswer((_) => changes.stream);
    when(() => repository.close()).thenAnswer((_) async {});
  });

  tearDown(() => changes.close());

  test('starts with no lights to offer', () {
    expect(LightingBloc(repository).state.hasLights, isFalse);
  });

  blocTest<LightingBloc, LightingState>(
    'a device without the LED service has no Lighting page',
    setUp: () =>
        when(() => repository.isAvailable()).thenAnswer((_) async => false),
    build: () => LightingBloc(repository),
    act: (bloc) => bloc.add(const LightingStarted()),
    expect: () => [const LightingState(status: LightingStatus.unavailable)],
    verify: (bloc) {
      expect(bloc.state.hasLights, isFalse);
      verifyNever(() => repository.load());
    },
  );

  blocTest<LightingBloc, LightingState>(
    'loads the settings',
    build: () => LightingBloc(repository),
    act: (bloc) => bloc.add(const LightingStarted()),
    expect: () => [
      const LightingState(status: LightingStatus.loading),
      const LightingState(status: LightingStatus.loaded, settings: settings),
    ],
    verify: (bloc) => expect(bloc.state.hasLights, isTrue),
  );

  blocTest<LightingBloc, LightingState>(
    'a change elsewhere reloads',
    build: () => LightingBloc(repository),
    seed: () =>
        const LightingState(status: LightingStatus.loaded, settings: settings),
    act: (bloc) async {
      bloc.add(const LightingStarted());
      await Future<void>.delayed(Duration.zero);
      when(
        () => repository.load(),
      ).thenAnswer((_) async => settings.copyWith(enabled: false));
      changes.add(null);
    },
    wait: const Duration(milliseconds: 10),
    verify: (bloc) => expect(bloc.state.settings.enabled, isFalse),
  );

  blocTest<LightingBloc, LightingState>(
    'a zone change shows at once and is sent',
    setUp: () => when(
      () => repository.setZone(any(), any(), any()),
    ).thenAnswer((_) async {}),
    build: () => LightingBloc(repository),
    seed: () =>
        const LightingState(status: LightingStatus.loaded, settings: settings),
    act: (bloc) => bloc.add(const LightingZoneChanged('right', brightness: 99)),
    expect: () => [
      LightingState(
        status: LightingStatus.loaded,
        settings: settings.copyWith(
          zones: [left, right.copyWith(brightness: 99)],
        ),
      ),
      const LightingState(status: LightingStatus.loaded, settings: settings),
    ],
    verify: (_) =>
        verify(() => repository.setZone('right', 0x0000FF, 99)).called(1),
  );

  blocTest<LightingBloc, LightingState>(
    'linking copies the first zone to the others',
    setUp: () {
      when(() => repository.setLinked(any())).thenAnswer((_) async {});
      when(
        () => repository.load(),
      ).thenAnswer((_) => Completer<LightingSettings>().future);
    },
    build: () => LightingBloc(repository),
    seed: () =>
        const LightingState(status: LightingStatus.loaded, settings: settings),
    act: (bloc) => bloc.add(const LightingLinkedChanged(true)),
    expect: () => [
      LightingState(
        status: LightingStatus.loaded,
        settings: settings.copyWith(
          linked: true,
          zones: [left, right.copyWith(color: 0xFF0000, brightness: 180)],
        ),
      ),
    ],
  );

  blocTest<LightingBloc, LightingState>(
    'a refused change says so and shows the service view again',
    setUp: () => when(
      () => repository.setEnabled(any()),
    ).thenThrow(const LightingNotAllowedException()),
    build: () => LightingBloc(repository),
    seed: () =>
        const LightingState(status: LightingStatus.loaded, settings: settings),
    act: (bloc) => bloc.add(const LightingEnabledChanged(false)),
    expect: () => [
      LightingState(
        status: LightingStatus.loaded,
        settings: settings.copyWith(enabled: false),
      ),
      LightingState(
        status: LightingStatus.error,
        settings: settings.copyWith(enabled: false),
        error: LightingError.notAllowed,
      ),
      const LightingState(status: LightingStatus.loaded, settings: settings),
    ],
  );
}
