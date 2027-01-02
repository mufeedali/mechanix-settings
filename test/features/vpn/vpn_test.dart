import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/vpn/blocs/vpn_bloc.dart';
import 'package:mechanix_settings/features/vpn/data/vpn.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_repository.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_service.dart';
import 'package:mechanix_settings/features/vpn/presentation/vpn_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:widgets/widgets.dart';

import 'wireguard_config_test.dart' show proton;

const _settingsPath = '/org/freedesktop/NetworkManager/Settings';

/// A saved profile.
class FakeConnection extends DBusObject {
  final FakeNetworkManager nm;
  Map<String, Map<String, DBusValue>> settings;
  FakeConnection(this.nm, String path, this.settings)
    : super(DBusObjectPath(path));

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    nm.calls.add('${call.name} ${path.value}');
    switch (call.name) {
      case 'GetSettings':
        return DBusMethodSuccessResponse([
          DBusDict(DBusSignature('s'), DBusSignature('a{sv}'), {
            for (final e in settings.entries)
              DBusString(e.key): DBusDict.stringVariant(e.value),
          }),
        ]);
      case 'Delete':
        await nm.remove(this);
        return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

/// A running connection.
class FakeActive extends DBusObject {
  final Map<String, DBusValue> props;
  FakeActive(String path, this.props) : super(DBusObjectPath(path));

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(props);
}

class FakeSettings extends DBusObject {
  final FakeNetworkManager nm;
  FakeSettings(this.nm) : super(DBusObjectPath(_settingsPath));

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    nm.calls.add(call.name);
    switch (call.name) {
      case 'ListConnections':
        return DBusMethodSuccessResponse([
          DBusArray.objectPath([for (final c in nm.connections) c.path]),
        ]);
      case 'AddConnection':
        if (nm.denyChanges) {
          return DBusMethodErrorResponse(
            'org.freedesktop.NetworkManager.PermissionDenied',
          );
        }
        final settings = {
          for (final e in call.values.first.asDict().entries)
            e.key.asString(): e.value.asStringVariantDict(),
        };
        final c = await nm.addConnection(settings);
        return DBusMethodSuccessResponse([c.path]);
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

/// NetworkManager's manager, settings, profiles and running connections.
class FakeNetworkManager extends DBusObject {
  final DBusClient side;
  final calls = <String>[];
  final connections = <FakeConnection>[];
  final actives = <FakeActive>[];
  bool denyChanges = false;
  int _next = 1;

  FakeNetworkManager(this.side)
    : super(DBusObjectPath('/org/freedesktop/NetworkManager'));

  Future<FakeConnection> addConnection(
    Map<String, Map<String, DBusValue>> settings,
  ) async {
    final c = FakeConnection(this, '$_settingsPath/${_next++}', settings);
    connections.add(c);
    await side.registerObject(c);
    return c;
  }

  Future<void> remove(FakeConnection c) async {
    connections.remove(c);
    await side.unregisterObject(c);
  }

  Future<FakeActive> activate(FakeConnection c, {int state = 2}) async {
    final a = FakeActive(
      '/org/freedesktop/NetworkManager/ActiveConnection/${_next++}',
      {
        'Type': c.settings['connection']!['type']!,
        'Id': c.settings['connection']!['id']!,
        'State': DBusUint32(state),
        'Connection': c.path,
      },
    );
    actives.add(a);
    await side.registerObject(a);
    return a;
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    if (name == 'ActiveConnections') {
      return DBusGetPropertyResponse(
        DBusArray.objectPath([for (final a in actives) a.path]),
      );
    }
    return DBusMethodErrorResponse.unknownProperty();
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    final target = call.values.first.asObjectPath().value;
    calls.add('${call.name} $target');
    if (denyChanges) {
      return DBusMethodErrorResponse(
        'org.freedesktop.NetworkManager.PermissionDenied',
      );
    }
    switch (call.name) {
      case 'ActivateConnection':
        final a = await activate(
          connections.firstWhere((c) => c.path.value == target),
        );
        return DBusMethodSuccessResponse([a.path]);
      case 'DeactivateConnection':
        final a = actives.firstWhere((a) => a.path.value == target);
        actives.remove(a);
        await side.unregisterObject(a);
        return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

Map<String, Map<String, DBusValue>> profile(
  String name, {
  String type = 'wireguard',
  String interface = '',
}) => {
  'connection': {
    'id': DBusString(name),
    'type': DBusString(type),
    'interface-name': DBusString(interface),
    'timestamp': const DBusUint64(1767225600),
  },
};

class MockVpnBloc extends MockBloc<VpnEvent, VpnBlocState> implements VpnBloc {}

void main() {
  setUpAll(() {
    registerFallbackValue(const VpnStarted());
    registerFallbackValue(Uri());
  });

  group('NetworkManager', () {
    late DBusAddress address;
    late FakeNetworkManager nm;
    late DBusClient client;

    setUp(() async {
      final bus = DBusServer();
      address = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      final side = DBusClient(address);
      addTearDown(side.close);
      await side.requestName(VpnService.busName);
      nm = FakeNetworkManager(side);
      await side.registerObject(nm);
      await side.registerObject(FakeSettings(nm));
      client = DBusClient(address);
      addTearDown(client.close);
    });

    test('lists WireGuard profiles with their state', () async {
      final home = await nm.addConnection(
        profile('Home Wi-Fi', type: '802-11-wireless'),
      );
      final nl = await nm.addConnection(
        profile('NL-FREE#42', interface: 'wg0'),
      );
      await nm.addConnection(profile('CH-7', interface: 'wg1'));
      await nm.activate(home);
      final active = await nm.activate(nl, state: 1);

      final profiles = (await VpnService(client).read())!;
      expect(profiles.map((p) => p.name), ['NL-FREE#42', 'CH-7']);
      expect(profiles[0].state, VpnState.connecting);
      expect(profiles[0].activePath, active.path.value);
      expect(profiles[0].interfaceName, 'wg0');
      expect(profiles[0].lastUsed, 1767225600);
      expect(profiles[1].state, VpnState.off);
      expect(profiles[1].activePath, isNull);
    });

    test('nothing without NetworkManager', () async {
      final other = DBusClient(address);
      addTearDown(other.close);
      final bus = DBusServer();
      final empty = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      final lonely = DBusClient(empty);
      addTearDown(lonely.close);
      expect(await VpnService(lonely).read(), isNull);
    });

    test('imports a file, switches one VPN at a time, and removes', () async {
      final dir = await Directory.systemTemp.createTemp('vpn_test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/NL-FREE#42.conf')
        ..writeAsStringSync(proton);
      final other = await nm.addConnection(profile('CH-7', interface: 'wg0'));
      final running = await nm.activate(other);
      final repo = VpnRepositoryImpl(
        system: client,
        session: client,
        interfaces: () async => {'lo', 'wlan0', 'wg1'},
      );

      expect(await repo.import(file.uri), 'NL-FREE#42');
      final added = nm.connections.last.settings;
      expect(added['connection']!['id'], const DBusString('NL-FREE#42'));
      // wg0 is CH-7's and wg1 is on the system already.
      expect(added['connection']!['interface-name'], const DBusString('wg2'));
      expect(added['connection']!['autoconnect'], const DBusBoolean(false));
      expect(added['ipv4']!['method'], const DBusString('manual'));

      // The same file again gets its own name.
      expect(await repo.import(file.uri), 'NL-FREE#42 (2)');

      final nl = (await repo.read())!.firstWhere((p) => p.name == 'NL-FREE#42');
      nm.calls.clear();
      await repo.setOn(nl, true);
      expect(nm.calls.where((c) => c.contains('Connection /')), [
        'DeactivateConnection ${running.path.value}',
        'ActivateConnection ${nl.path}',
      ]);

      final on = (await repo.read())!.firstWhere((p) => p.name == 'NL-FREE#42');
      expect(on.state, VpnState.connected);
      await repo.remove(on);
      expect(nm.actives, isEmpty);
      expect(nm.connections.map((c) => c.settings['connection']!['id']), [
        const DBusString('CH-7'),
        const DBusString('NL-FREE#42 (2)'),
      ]);
    });

    test('reports bad files and refusals', () async {
      final dir = await Directory.systemTemp.createTemp('vpn_test');
      addTearDown(() => dir.delete(recursive: true));
      final repo = VpnRepositoryImpl(
        system: client,
        session: client,
        interfaces: () async => {},
      );
      Matcher fails(VpnError error, [int? line]) => throwsA(
        isA<VpnException>()
            .having((e) => e.error, 'error', error)
            .having((e) => e.line, 'line', line),
      );

      final html = File('${dir.path}/download.conf')
        ..writeAsStringSync('<!doctype html>\n<p>Sign in</p>');
      await expectLater(repo.import(html.uri), fails(VpnError.invalidFile, 1));
      final binary = File('${dir.path}/x.conf')
        ..writeAsBytesSync([0xff, 0xfe, 0]);
      await expectLater(repo.import(binary.uri), fails(VpnError.invalidFile));
      final huge = File('${dir.path}/huge.conf')
        ..writeAsStringSync('#' * (65 * 1024));
      await expectLater(repo.import(huge.uri), fails(VpnError.invalidFile));
      await expectLater(
        repo.import(Uri.file('${dir.path}/missing.conf')),
        fails(VpnError.failed),
      );

      nm.denyChanges = true;
      final good = File('${dir.path}/ok.conf')..writeAsStringSync(proton);
      await expectLater(repo.import(good.uri), fails(VpnError.notAuthorized));
      final c = await nm.addConnection(profile('CH-7'));
      await expectLater(
        repo.setOn(VpnProfile(path: c.path.value, name: 'CH-7'), true),
        fails(VpnError.notAuthorized),
      );
    });

    test('names profiles after their files', () {
      expect(
        VpnRepositoryImpl.profileName(Uri.file('/d/NL-FREE#42.conf')),
        'NL-FREE#42',
      );
      expect(
        VpnRepositoryImpl.profileName(Uri.file('/d/wg-US-CA-9.CONF')),
        'wg-US-CA-9',
      );
      expect(VpnRepositoryImpl.profileName(Uri.file('/d/.conf')), 'WireGuard');
    });
  });

  group('VpnScreen', () {
    late MockVpnBloc bloc;

    Future<AppLocalizations> pump(WidgetTester tester, VpnBlocState s) async {
      bloc = MockVpnBloc();
      when(() => bloc.state).thenReturn(s);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BlocProvider<VpnBloc>.value(
            value: bloc,
            child: const VpnScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return AppLocalizations.of(tester.element(find.byType(VpnScreen)))!;
    }

    const nl = VpnProfile(
      path: '/p/1',
      name: 'NL-FREE#42',
      state: VpnState.connected,
      activePath: '/a/1',
    );
    const ch = VpnProfile(path: '/p/2', name: 'CH-7');

    testWidgets('no profiles explains how to add one', (tester) async {
      final l10n = await pump(
        tester,
        const VpnBlocState(loaded: true, profiles: []),
      );
      expect(find.text(l10n.vpnEmpty), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('vpn_import')));
      verify(
        () => bloc.add(
          VpnImportRequested(
            title: l10n.vpnImport,
            acceptLabel: l10n.vpnImportAccept,
          ),
        ),
      ).called(1);
    });

    testWidgets('profiles show their state and switch', (tester) async {
      final l10n = await pump(
        tester,
        const VpnBlocState(loaded: true, profiles: [nl, ch]),
      );
      expect(find.text(l10n.vpnConnected), findsOneWidget);
      expect(find.text(l10n.vpnEmpty), findsNothing);
      final nlSwitch = tester.widget<MechanixSwitch>(
        find.byKey(const ValueKey('vpn_switch_/p/1')),
      );
      expect(nlSwitch.value, isTrue);
      await tester.tap(find.text('CH-7'));
      verify(() => bloc.add(const VpnToggled(ch, true))).called(1);
      await tester.tap(find.text('NL-FREE#42'));
      verify(() => bloc.add(const VpnToggled(nl, false))).called(1);
    });

    testWidgets('removing asks first', (tester) async {
      final l10n = await pump(
        tester,
        const VpnBlocState(loaded: true, profiles: [ch]),
      );
      await tester.tap(find.byKey(const ValueKey('vpn_remove_/p/2')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.vpnRemovePrompt('CH-7')), findsOneWidget);
      verifyNever(() => bloc.add(any()));
      await tester.tap(find.byKey(const ValueKey('vpn_remove_confirm')));
      await tester.pumpAndSettle();
      verify(() => bloc.add(const VpnRemoveRequested(ch))).called(1);
    });

    testWidgets('without NetworkManager it says so', (tester) async {
      final l10n = await pump(tester, const VpnBlocState(loaded: true));
      expect(find.text(l10n.vpnUnavailable), findsOneWidget);
      expect(find.byKey(const ValueKey('vpn_import')), findsNothing);
    });

    test('notices', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        VpnScreen.notice(l10n, const VpnBlocState(imported: 'CH-7')),
        'Added CH-7.',
      );
      expect(
        VpnScreen.notice(
          l10n,
          const VpnBlocState(error: VpnError.invalidFile, errorLine: 3),
        ),
        l10n.vpnInvalidFileLine(3),
      );
      expect(
        VpnScreen.notice(l10n, const VpnBlocState(error: VpnError.invalidFile)),
        l10n.vpnInvalidFile,
      );
      expect(
        VpnScreen.notice(
          l10n,
          const VpnBlocState(error: VpnError.notAuthorized),
        ),
        l10n.vpnNotAuthorized,
      );
    });
  });

  group('VpnBloc', () {
    blocTest<VpnBloc, VpnBlocState>(
      'a cancelled import says nothing',
      build: () {
        final repo = MockVpnRepository();
        when(
          () => repo.pickFile(
            title: any(named: 'title'),
            acceptLabel: any(named: 'acceptLabel'),
          ),
        ).thenAnswer((_) async => null);
        when(repo.read).thenAnswer((_) async => const []);
        return VpnBloc(repo);
      },
      act: (b) => b.add(const VpnImportRequested(title: 't', acceptLabel: 'a')),
      expect: () => <VpnBlocState>[],
    );

    blocTest<VpnBloc, VpnBlocState>(
      'an import reports the new profile once',
      build: () {
        final repo = MockVpnRepository();
        when(
          () => repo.pickFile(
            title: any(named: 'title'),
            acceptLabel: any(named: 'acceptLabel'),
          ),
        ).thenAnswer((_) async => Uri.file('/d/CH-7.conf'));
        when(() => repo.import(any())).thenAnswer((_) async => 'CH-7');
        when(repo.read).thenAnswer((_) async => const [ch]);
        return VpnBloc(repo);
      },
      act: (b) => b.add(const VpnImportRequested(title: 't', acceptLabel: 'a')),
      expect: () => [
        const VpnBlocState(notice: 1, imported: 'CH-7'),
        const VpnBlocState(
          loaded: true,
          profiles: [ch],
          notice: 1,
          imported: 'CH-7',
        ),
      ],
    );
  });
}

const ch = VpnProfile(path: '/p/2', name: 'CH-7');

class MockVpnRepository extends Mock implements VpnRepository {}
