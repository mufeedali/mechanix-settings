import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/updates/blocs/updates_bloc.dart';
import 'package:mechanix_settings/features/updates/data/update_service.dart';
import 'package:mechanix_settings/features/updates/data/updates.dart';
import 'package:mechanix_settings/features/updates/data/updates_repository.dart';
import 'package:mechanix_settings/features/updates/presentation/updates_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:widgets/widgets.dart';

/// The update service: properties, Check, and refused changes.
class FakeUpdateService extends DBusObject {
  FakeUpdateService() : super(DBusObjectPath(UpdateService.objectPath));
  final calls = <String>[];

  Map<String, DBusValue> props = {
    'State': const DBusString('idle'),
    'Progress': const DBusDouble(0),
    'Phase': const DBusString(''),
    'CanCancel': const DBusBoolean(true),
    'Channel': const DBusString('testing'),
    'Channels': DBusArray(DBusSignature('(ss)'), [
      DBusStruct([const DBusString('stable'), const DBusString('Stable')]),
      DBusStruct([const DBusString('testing'), const DBusString('Testing')]),
    ]),
    'BootedVersion': const DBusString('20261226.1525588'),
    'StagedVersion': const DBusString(''),
    'RollbackVersion': const DBusString('20261226.3a72408'),
    'RollbackQueued': const DBusBoolean(false),
    'UpdateAvailable': const DBusBoolean(false),
    'AvailableVersion': const DBusString(''),
    'LastChecked': const DBusUint64(0),
    'LastError': const DBusString(''),
  };

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(props);

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    calls.add(call.name);
    switch (call.name) {
      case 'Check':
        props['UpdateAvailable'] = const DBusBoolean(true);
        props['AvailableVersion'] = const DBusString('20261231.e96c63a');
        props['LastChecked'] = const DBusUint64(1798656962);
        await emitPropertiesChanged(
          UpdateService.interface,
          changedProperties: {'UpdateAvailable': const DBusBoolean(true)},
        );
        return DBusMethodSuccessResponse([
          const DBusBoolean(true),
          const DBusString('20261231.e96c63a'),
        ]);
      case 'Update':
        return DBusMethodErrorResponse.accessDenied('not granted');
      case 'Rollback':
        return DBusMethodErrorResponse.failed('busy: updating');
      case 'Cancel':
        return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

class MockUpdatesRepository extends Mock implements UpdatesRepository {}

class MockUpdatesBloc extends MockBloc<UpdatesEvent, UpdatesState>
    implements UpdatesBloc {}

void main() {
  group('UpdateService', () {
    late DBusAddress address;
    late FakeUpdateService fake;

    setUp(() async {
      final bus = DBusServer();
      address = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      final side = DBusClient(address);
      addTearDown(side.close);
      await side.requestName(UpdateService.busName);
      fake = FakeUpdateService();
      await side.registerObject(fake);
    });

    test('reads what the service reports', () async {
      final client = DBusClient(address);
      addTearDown(client.close);
      final u = (await UpdateService(client).read())!;
      expect(u.bootedVersion, '20261226.1525588');
      expect(u.channels, [('stable', 'Stable'), ('testing', 'Testing')]);
      expect(u.lastChecked, isNull);
      expect(u.restartPending, isFalse);
      expect(u.canCancel, isTrue);
      await UpdateService(client).cancel();
      expect(fake.calls, contains('Cancel'));
    });

    test('checks, and reports refusals and busy', () async {
      final client = DBusClient(address);
      addTearDown(client.close);
      final service = UpdateService(client);
      final changed = service.changes().first;
      await service.check();
      await changed.timeout(const Duration(seconds: 5));
      final u = (await service.read())!;
      expect(u.updateAvailable, isTrue);
      expect(u.lastChecked, isNotNull);
      await expectLater(
        service.update(),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.error,
            'error',
            UpdateError.notAuthorized,
          ),
        ),
      );
      await expectLater(
        service.rollback(),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.error,
            'error',
            UpdateError.busy,
          ),
        ),
      );
    });

    test('nothing without the service', () async {
      final bus = DBusServer();
      final empty = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      final client = DBusClient(empty);
      addTearDown(client.close);
      expect(await UpdateService(client).read(), isNull);
    });
  });

  group('UpdatesBloc', () {
    late MockUpdatesRepository repo;
    late StreamController<void> changes;
    const u = Updates(bootedVersion: 'v1');

    setUp(() {
      repo = MockUpdatesRepository();
      changes = StreamController<void>.broadcast();
      when(() => repo.read()).thenAnswer((_) async => u);
      when(() => repo.changes()).thenAnswer((_) => changes.stream);
    });
    tearDown(() => changes.close());

    blocTest<UpdatesBloc, UpdatesState>(
      'loads, and offers no page without a service',
      build: () {
        when(() => repo.read()).thenAnswer((_) async => null);
        return UpdatesBloc(repo);
      },
      act: (b) => b.add(const UpdatesStarted()),
      expect: () => [const UpdatesState(loaded: true)],
      verify: (b) => expect(b.state.available, isFalse),
    );

    blocTest<UpdatesBloc, UpdatesState>(
      'a refused install says so',
      build: () {
        when(
          () => repo.update(),
        ).thenThrow(const UpdateException(UpdateError.notAuthorized));
        return UpdatesBloc(repo);
      },
      seed: () => const UpdatesState(loaded: true, updates: u),
      act: (b) => b.add(const UpdatesInstallRequested()),
      expect: () => [
        const UpdatesState(
          loaded: true,
          updates: u,
          error: UpdateError.notAuthorized,
        ),
        const UpdatesState(loaded: true, updates: u),
      ],
    );

    test('follows the service', () async {
      final bloc = UpdatesBloc(repo)..add(const UpdatesStarted());
      addTearDown(bloc.close);
      await pumpEventQueue();
      when(() => repo.read()).thenAnswer(
        (_) async => const Updates(
          bootedVersion: 'v1',
          state: 'updating',
          progress: 0.5,
        ),
      );
      changes.add(null);
      await pumpEventQueue();
      expect(bloc.state.updates!.progress, 0.5);
    });
  });

  group('UpdatesScreen', () {
    late MockUpdatesBloc bloc;

    Future<AppLocalizations> pump(WidgetTester tester, Updates u) async {
      bloc = MockUpdatesBloc();
      when(() => bloc.state).thenReturn(UpdatesState(loaded: true, updates: u));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BlocProvider<UpdatesBloc>.value(
            value: bloc,
            child: const UpdatesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return AppLocalizations.of(tester.element(find.byType(UpdatesScreen)))!;
    }

    testWidgets('an available update offers to install', (tester) async {
      final l10n = await pump(
        tester,
        const Updates(
          bootedVersion: 'v1',
          updateAvailable: true,
          availableVersion: 'v2',
          rollbackVersion: 'v0',
        ),
      );
      expect(find.text(l10n.updatesAvailableVersion('v2')), findsOneWidget);
      expect(find.byKey(const ValueKey('updates_install')), findsOneWidget);
      expect(find.byKey(const ValueKey('updates_restart')), findsNothing);
      expect(find.text(l10n.updatesRollback('v0')), findsOneWidget);
      // One channel: no picker.
      expect(find.byKey(const ValueKey('updates_channel')), findsNothing);
    });

    testWidgets('a staged update asks for a restart', (tester) async {
      final l10n = await pump(
        tester,
        const Updates(
          bootedVersion: 'v1',
          stagedVersion: 'v2',
          channels: [('stable', 'Stable'), ('testing', 'Testing')],
          channel: 'testing',
        ),
      );
      expect(find.text(l10n.updatesReady('v2')), findsOneWidget);
      expect(find.byKey(const ValueKey('updates_restart')), findsOneWidget);
      expect(find.byKey(const ValueKey('updates_install')), findsNothing);
      expect(find.text('Testing'), findsOneWidget);
    });

    testWidgets('an update in progress shows its progress', (tester) async {
      final l10n = await pump(
        tester,
        const Updates(bootedVersion: 'v1', state: 'updating', progress: 0.3),
      );
      expect(find.text(l10n.updatesDownloading), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 0.3);
    });

    testWidgets('a cancellable update offers to cancel it', (tester) async {
      await pump(
        tester,
        const Updates(
          bootedVersion: 'v1',
          state: 'updating',
          phase: 'downloading',
          progress: 0.3,
          canCancel: true,
          updateAvailable: true,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('updates_cancel')));
      verify(() => bloc.add(const UpdatesCancelRequested())).called(1);
    });

    testWidgets('a staging update cannot be cancelled', (tester) async {
      await pump(
        tester,
        const Updates(
          bootedVersion: 'v1',
          state: 'updating',
          phase: 'staging',
          progress: 0.9,
        ),
      );
      expect(find.byKey(const ValueKey('updates_cancel')), findsNothing);
    });

    testWidgets('actions show as disabled while busy', (tester) async {
      await pump(
        tester,
        const Updates(
          bootedVersion: 'v1',
          state: 'updating',
          updateAvailable: true,
          rollbackVersion: 'v0',
        ),
      );
      for (final key in [
        'updates_install',
        'updates_check',
        'updates_rollback',
      ]) {
        final tile = tester.widget<MechanixListTile>(find.byKey(ValueKey(key)));
        expect(tile.enabled, isFalse, reason: key);
      }
    });
  });
}
