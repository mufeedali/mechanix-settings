import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/sleep/data/sleep_repository.dart';
import 'package:mechanix_settings/generated/power.dart';
import 'package:mxconfig_dart/testing.dart';

void main() {
  test('reads and writes mxpowerd\'s sleep keys', () async {
    final dir = Directory.systemTemp.createTempSync('sleep-repo');
    addTearDown(() => dir.deleteSync(recursive: true));
    await useUserDir(dir.path);
    final power = await PowerSettings.open();
    final repo = SleepRepositoryImpl(open: () async => power);
    addTearDown(repo.close);

    var s = await repo.read();
    expect(s.powerKey, SleepPowerKey.screenOff);
    expect(s.whenIdle, isTrue);
    expect(s.suspends, isFalse);

    final changed = repo.changes().first;
    await pumpEventQueue();
    await repo.setPowerKey(SleepPowerKey.sleep);
    await repo.setWhenIdle(false);
    await changed.timeout(const Duration(seconds: 5));
    s = await repo.read();
    expect(s.powerKey, SleepPowerKey.sleep);
    expect(s.whenIdle, isFalse);
  });
}
