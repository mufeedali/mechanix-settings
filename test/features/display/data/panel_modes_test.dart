import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/display/data/services/panel_modes.dart';

void main() {
  late Directory drm;

  setUp(() => drm = Directory.systemTemp.createTempSync('drm'));
  tearDown(() => drm.deleteSync(recursive: true));

  void connector(String name, String status, List<String> modes) {
    final dir = Directory('${drm.path}/$name')..createSync();
    File('${dir.path}/status').writeAsStringSync('$status\n');
    File(
      '${dir.path}/modes',
    ).writeAsStringSync(modes.map((m) => '$m\n').join());
  }

  test('two rates at the main resolution give a choice', () async {
    connector('card1-DP-1', 'disconnected', []);
    connector('card1-DSI-1', 'connected', ['1080x1920', '1080x1920']);
    expect(await panelHasRefreshChoice(drm: drm.path), isTrue);
  });

  test('one rate, or other resolutions only, give none', () async {
    connector('card1-DSI-1', 'connected', ['1080x1920', '720x1280']);
    expect(await panelHasRefreshChoice(drm: drm.path), isFalse);
  });

  test('no DRM gives none', () async {
    expect(await panelHasRefreshChoice(drm: '${drm.path}/missing'), isFalse);
  });
}
