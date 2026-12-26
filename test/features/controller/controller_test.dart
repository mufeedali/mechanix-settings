import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/exceptions/controller_exceptions.dart';
import 'package:mechanix_settings/features/controller/blocs/controller_bloc.dart';
import 'package:mechanix_settings/features/controller/data/repositories/controller_repository.dart';
import 'package:mechanix_settings/features/controller/data/services/inputplumber_service.dart';
import 'package:mechanix_settings/features/controller/presentation/screens/controller_screen.dart';
import 'package:mechanix_settings/generated/input.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

import 'fake_inputplumber.dart';

class MockControllerRepository extends Mock implements ControllerRepository {}

class MockControllerBloc extends MockBloc<ControllerEvent, ControllerState>
    implements ControllerBloc {}

void main() {
  group('InputPlumberService', () {
    late DBusAddress address;
    late DBusClient server;

    setUp(() async {
      final bus = DBusServer();
      address = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      server = DBusClient(address);
      addTearDown(server.close);
    });

    test('presents the target on every composite device', () async {
      await server.requestName(InputPlumberService.busName);
      final a = FakeComposite('CompositeDevice0');
      await server.registerObject(a);
      final service = InputPlumberService(client: DBusClient(address));
      addTearDown(service.close);

      expect(await service.compositeDevices(), hasLength(1));
      await service.apply(GamepadTarget.ds5);
      await service.apply(GamepadTarget.xboxSeries);
      expect(a.sets, [
        ['ds5', 'keyboard', 'mouse'],
        ['xbox-series', 'keyboard', 'mouse', 'touchpad'],
      ]);
    });

    test('finds nothing without InputPlumber', () async {
      final service = InputPlumberService(client: DBusClient(address));
      addTearDown(service.close);
      expect(await service.compositeDevices(), isEmpty);
    });
  });

  group('ControllerBloc', () {
    late MockControllerRepository repo;
    late StreamController<GamepadTarget> changes;

    setUp(() {
      repo = MockControllerRepository();
      changes = StreamController<GamepadTarget>.broadcast();
      when(() => repo.isAvailable()).thenAnswer((_) async => true);
      when(
        () => repo.getTarget(),
      ).thenAnswer((_) async => GamepadTarget.xboxSeries);
      when(() => repo.targetChanges()).thenAnswer((_) => changes.stream);
    });
    tearDown(() => changes.close());

    blocTest<ControllerBloc, ControllerState>(
      'loads the saved target',
      build: () => ControllerBloc(repo),
      act: (b) => b.add(const ControllerStarted()),
      expect: () => [const ControllerState(available: true)],
    );

    blocTest<ControllerBloc, ControllerState>(
      'stays unavailable without InputPlumber',
      build: () {
        when(() => repo.isAvailable()).thenAnswer((_) async => false);
        return ControllerBloc(repo);
      },
      act: (b) => b.add(const ControllerStarted()),
      expect: () => <ControllerState>[],
    );

    blocTest<ControllerBloc, ControllerState>(
      'a failed change goes back and says so',
      build: () {
        when(
          () => repo.setTarget(GamepadTarget.ds5),
        ).thenThrow(const SetControllerTargetException());
        return ControllerBloc(repo);
      },
      seed: () => const ControllerState(available: true),
      act: (b) => b.add(const ControllerTargetSelected(GamepadTarget.ds5)),
      expect: () => [
        const ControllerState(available: true, target: GamepadTarget.ds5),
        const ControllerState(available: true, failed: true),
      ],
    );
  });

  testWidgets('the screen lists every type and selects one', (tester) async {
    final bloc = MockControllerBloc();
    when(() => bloc.state).thenReturn(const ControllerState(available: true));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<ControllerBloc>.value(
          value: bloc,
          child: const ControllerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(ControllerScreen)),
    )!;
    for (final t in GamepadTarget.values) {
      expect(find.text(ControllerScreen.labels(l10n, t).$1), findsOneWidget);
    }
    await tester.tap(find.text(l10n.controllerDs5));
    verify(
      () => bloc.add(const ControllerTargetSelected(GamepadTarget.ds5)),
    ).called(1);
  });
}
