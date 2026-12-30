import 'dart:io';

/// Whether a connected panel offers more than one refresh rate: its mode
/// list (`/sys/class/drm/<card>-<connector>/modes`, preferred first) names
/// its main resolution more than once.
Future<bool> panelHasRefreshChoice({String drm = '/sys/class/drm'}) async {
  try {
    await for (final entry in Directory(drm).list()) {
      final status = File('${entry.path}/status');
      if (!await status.exists() ||
          (await status.readAsString()).trim() != 'connected') {
        continue;
      }
      final modes = (await File(
        '${entry.path}/modes',
      ).readAsLines()).where((l) => l.trim().isNotEmpty).toList();
      if (modes.isNotEmpty && modes.where((m) => m == modes.first).length > 1) {
        return true;
      }
    }
  } on FileSystemException {
    // No DRM here (a nested session, tests): no choice.
  }
  return false;
}
