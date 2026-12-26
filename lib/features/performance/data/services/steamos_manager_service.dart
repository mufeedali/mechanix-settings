import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';

/// SteamOS Manager on the session bus: the common interface handheld OSes
/// offer for performance (profiles, CPU governor and scheduler, GPU clock),
/// over whatever does the work on the device.
class SteamOsManagerService {
  static const String busName = 'com.steampowered.SteamOSManager1';
  static const String objectPath = '/com/steampowered/SteamOSManager1';
  static const String _prefix = 'com.steampowered.SteamOSManager1';
  static const String profileIface = '$_prefix.PerformanceProfile1';
  static const String cpuScalingIface = '$_prefix.CpuScaling1';
  static const String cpuSchedulerIface = '$_prefix.CpuScheduler1';
  static const String gpuIface = '$_prefix.GpuPerformanceLevel1';

  final DBusClient? _injectedClient;
  DBusClient? _client;
  DBusRemoteObject? _object;

  SteamOsManagerService({DBusClient? client}) : _injectedClient = client;

  DBusRemoteObject get _remote {
    _client ??= _injectedClient ?? DBusClient.session();
    return _object ??= DBusRemoteObject(
      _client!,
      name: busName,
      path: DBusObjectPath(objectPath),
    );
  }

  /// Everything the device offers; [Performance.none] without SteamOS Manager.
  Future<Performance> read() async {
    final Set<String> interfaces;
    try {
      final node = await _remote.introspect();
      interfaces = {for (final i in node.interfaces) i.name};
    } on DBusServiceUnknownException {
      return Performance.none;
    }
    Future<Map<String, DBusValue>> all(String iface) async =>
        interfaces.contains(iface) ? await _remote.getAllProperties(iface) : {};

    final profile = await all(profileIface);
    final cpu = await all(cpuScalingIface);
    final scheduler = await all(cpuSchedulerIface);
    final gpu = await all(gpuIface);
    return Performance(
      profile: _choice(
        profile,
        'AvailablePerformanceProfiles',
        'PerformanceProfile',
      ),
      cpuGovernor: _choice(
        cpu,
        'AvailableCpuScalingGovernors',
        'CpuScalingGovernor',
      ),
      cpuScheduler: _choice(
        scheduler,
        'AvailableCpuSchedulers',
        'CpuScheduler',
      ),
      gpu: _gpu(gpu),
    );
  }

  static Choice? _choice(
    Map<String, DBusValue> props,
    String available,
    String current,
  ) {
    final list = props[available];
    final value = props[current];
    if (list is! DBusArray || value is! DBusString) return null;
    return Choice(available: list.mapString().toList(), current: value.value);
  }

  static GpuPerformance? _gpu(Map<String, DBusValue> props) {
    final level = _choice(
      props,
      'AvailableGpuPerformanceLevels',
      'GpuPerformanceLevel',
    );
    if (level == null) return null;
    int u(String name) => (props[name] as DBusUint32?)?.value ?? 0;
    return GpuPerformance(
      level: level,
      manualClock: u('ManualGpuClock'),
      manualClockMin: u('ManualGpuClockMin'),
      manualClockMax: u('ManualGpuClockMax'),
    );
  }

  Future<void> setProfile(String value) => _remote.setProperty(
    profileIface,
    'PerformanceProfile',
    DBusString(value),
  );

  Future<void> setCpuGovernor(String value) => _remote.setProperty(
    cpuScalingIface,
    'CpuScalingGovernor',
    DBusString(value),
  );

  Future<void> setCpuScheduler(String value) =>
      _remote.setProperty(cpuSchedulerIface, 'CpuScheduler', DBusString(value));

  Future<void> setGpuLevel(String value) =>
      _remote.setProperty(gpuIface, 'GpuPerformanceLevel', DBusString(value));

  Future<void> setGpuClock(int mhz) =>
      _remote.setProperty(gpuIface, 'ManualGpuClock', DBusUint32(mhz));

  /// Fires when any of the properties above changes, here or elsewhere (Game
  /// Mode's quick access menu, say).
  Stream<void> changes() => _remote.propertiesChanged
      .where((s) => s.propertiesInterface.startsWith(_prefix))
      .map((_) {});

  Future<void> close() async {
    if (_injectedClient == null) await _client?.close();
    _client = null;
    _object = null;
  }
}
