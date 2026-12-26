import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:dbus/dbus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/developer/blocs/developer_bloc.dart';
import 'package:mechanix_settings/features/developer/data/repositories/developer_repository.dart';
import 'package:mechanix_settings/features/developer/presentation/screens/developer_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

/// usb_moded: its modes, the current one, and set_mode.
class FakeUsbModed extends DBusObject {
  FakeUsbModed() : super(DBusObjectPath('/com/meego/usb_moded'));
  String mode = 'developer_mode';

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch (call.name) {
      case 'get_modes':
        return DBusMethodSuccessResponse([
          const DBusString('developer_mode,mtp_ffs_mode,charging_only'),
        ]);
      case 'mode_request':
        return DBusMethodSuccessResponse([DBusString(mode)]);
      case 'set_mode':
        mode = call.values.first.asString();
        return DBusMethodSuccessResponse([DBusString(mode)]);
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

/// systemd's manager and sshd's unit; changes refused, as polkit does for
/// a caller that isn't allowed.
class FakeSystemd extends DBusObject {
  FakeSystemd() : super(DBusObjectPath('/org/freedesktop/systemd1'));
  final calls = <String>[];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    calls.add(call.name);
    switch (call.name) {
      case 'GetUnitFileState':
        return DBusMethodSuccessResponse([const DBusString('enabled')]);
      case 'LoadUnit':
        return DBusMethodSuccessResponse([
          DBusObjectPath('/org/freedesktop/systemd1/unit/sshd_2eservice'),
        ]);
      case 'DisableUnitFiles':
        return DBusMethodErrorResponse.accessDenied('not allowed');
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

class FakeUnit extends DBusObject {
  FakeUnit()
    : super(DBusObjectPath('/org/freedesktop/systemd1/unit/sshd_2eservice'));

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      DBusGetPropertyResponse(const DBusString('active'));
}

class MockDeveloperRepository extends Mock implements DeveloperRepository {}

class MockDeveloperBloc extends MockBloc<DeveloperEvent, DeveloperState>
    implements DeveloperBloc {}

void main() {
  group('DeveloperRepositoryImpl over D-Bus', () {
    late DBusAddress address;
    late FakeUsbModed usb;
    late FakeSystemd systemd;

    setUp(() async {
      final bus = DBusServer();
      address = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      final usbSide = DBusClient(address);
      addTearDown(usbSide.close);
      await usbSide.requestName('com.meego.usb_moded');
      usb = FakeUsbModed();
      await usbSide.registerObject(usb);
      final systemdSide = DBusClient(address);
      addTearDown(systemdSide.close);
      await systemdSide.requestName('org.freedesktop.systemd1');
      systemd = FakeSystemd();
      await systemdSide.registerObject(systemd);
      await systemdSide.registerObject(FakeUnit());
    });

    test('reads and switches the USB mode', () async {
      final repo = DeveloperRepositoryImpl(bus: DBusClient(address));
      addTearDown(repo.close);
      expect(await repo.usbModes(), [
        'developer_mode',
        'mtp_ffs_mode',
        'charging_only',
      ]);
      expect(await repo.usbMode(), 'developer_mode');
      await repo.setUsbMode('mtp_ffs_mode');
      expect(usb.mode, 'mtp_ffs_mode');
    });

    test('reads SSH and reports a refused change', () async {
      final repo = DeveloperRepositoryImpl(bus: DBusClient(address));
      addTearDown(repo.close);
      expect(await repo.sshAvailable(), isTrue);
      expect(await repo.sshEnabled(), isTrue);
      await expectLater(
        repo.setSshEnabled(false),
        throwsA(
          isA<DeveloperException>().having(
            (e) => e.error,
            'error',
            DeveloperError.notAuthorized,
          ),
        ),
      );
      expect(systemd.calls, isNot(contains('StopUnit')));
    });
  });

  group('DeveloperBloc', () {
    late MockDeveloperRepository repo;
    late StreamController<void> events;

    setUp(() {
      repo = MockDeveloperRepository();
      events = StreamController<void>.broadcast();
      when(() => repo.usbModes()).thenAnswer((_) async => ['developer_mode']);
      when(() => repo.usbMode()).thenAnswer((_) async => 'developer_mode');
      when(() => repo.usbChanges()).thenAnswer((_) => events.stream);
      when(() => repo.sshAvailable()).thenAnswer((_) async => true);
      when(() => repo.sshEnabled()).thenAnswer((_) async => true);
    });
    tearDown(() => events.close());

    const ready = DeveloperState(
      loaded: true,
      usbModes: ['developer_mode'],
      usbMode: 'developer_mode',
      sshAvailable: true,
      sshEnabled: true,
    );

    blocTest<DeveloperBloc, DeveloperState>(
      'loads the USB mode and SSH',
      build: () => DeveloperBloc(repo),
      act: (b) => b.add(const DeveloperStarted()),
      expect: () => [ready],
    );

    blocTest<DeveloperBloc, DeveloperState>(
      'a dismissed password prompt keeps SSH as it was',
      build: () {
        when(
          () => repo.setSshEnabled(false),
        ).thenThrow(const DeveloperException(DeveloperError.notAuthorized));
        return DeveloperBloc(repo);
      },
      seed: () => ready,
      act: (b) => b.add(const SshToggled(false)),
      expect: () => [
        ready.copyWith(sshBusy: true),
        ready.copyWith(error: DeveloperError.notAuthorized),
      ],
    );
  });

  testWidgets('the screen names USB modes and toggles SSH', (tester) async {
    final bloc = MockDeveloperBloc();
    when(() => bloc.state).thenReturn(
      const DeveloperState(
        loaded: true,
        usbModes: ['developer_mode', 'mtp_ffs_mode'],
        usbMode: 'mtp_ffs_mode',
        sshAvailable: true,
        sshEnabled: true,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<DeveloperBloc>.value(
          value: bloc,
          child: const DeveloperScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(DeveloperScreen)),
    )!;
    expect(find.text(l10n.developerUsbFiles), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('developer_ssh')));
    verify(() => bloc.add(const SshToggled(false))).called(1);

    await tester.tap(find.byKey(const ValueKey('developer_usb_mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('usb_mode_developer_mode')));
    await tester.pumpAndSettle();
    verify(() => bloc.add(const UsbModeSelected('developer_mode'))).called(1);
  });
}
