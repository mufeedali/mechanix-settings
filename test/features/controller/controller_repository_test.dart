import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/controller/data/repositories/controller_repository_impl.dart';
import 'package:mechanix_settings/features/controller/data/services/inputplumber_service.dart';
import 'package:mechanix_settings/generated/input.dart';
import 'package:mxconfig_dart/testing.dart';

import 'fake_inputplumber.dart';

void main() {
  group('ControllerRepositoryImpl', () {
    test('saves the target and applies it', () async {
      final dir = Directory.systemTemp.createTempSync('controller-repo');
      addTearDown(() => dir.deleteSync(recursive: true));
      await useUserDir(dir.path);
      final settings = await InputSettings.open();

      final bus = DBusServer();
      final address = await bus.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      addTearDown(bus.close);
      final server = DBusClient(address);
      addTearDown(server.close);
      await server.requestName(InputPlumberService.busName);
      final device = FakeComposite('CompositeDevice0');
      await server.registerObject(device);

      final repo = ControllerRepositoryImpl(
        inputPlumber: InputPlumberService(client: DBusClient(address)),
        openSettings: () async => settings,
      );
      addTearDown(repo.close);

      expect(await repo.isAvailable(), isTrue);
      expect(await repo.getTarget(), GamepadTarget.xboxSeries);
      await repo.setTarget(GamepadTarget.ds5);
      expect(settings.gamepad.target, GamepadTarget.ds5);
      expect(device.sets.single.first, 'ds5');
    });
  });
}
