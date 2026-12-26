import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/performance/data/services/steamos_manager_service.dart';

/// SteamOS Manager with a profile, a CPU governor and a GPU, but no scheduler.
class FakeManager extends DBusObject {
  FakeManager() : super(DBusObjectPath(SteamOsManagerService.objectPath));

  final props = <String, Map<String, DBusValue>>{
    SteamOsManagerService.profileIface: {
      'AvailablePerformanceProfiles': DBusArray.string([
        'Eco',
        'Balanced',
        'Performance',
      ]),
      'PerformanceProfile': const DBusString('Balanced'),
    },
    SteamOsManagerService.cpuScalingIface: {
      'AvailableCpuScalingGovernors': DBusArray.string([
        'schedutil',
        'performance',
      ]),
      'CpuScalingGovernor': const DBusString('schedutil'),
    },
    SteamOsManagerService.gpuIface: {
      'AvailableGpuPerformanceLevels': DBusArray.string(['auto', 'manual']),
      'GpuPerformanceLevel': const DBusString('auto'),
      'ManualGpuClock': const DBusUint32(680),
      'ManualGpuClockMin': const DBusUint32(220),
      'ManualGpuClockMax': const DBusUint32(680),
    },
  };

  @override
  List<DBusIntrospectInterface> introspect() => [
    for (final iface in props.keys) DBusIntrospectInterface(iface),
  ];

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async =>
      DBusGetAllPropertiesResponse(props[interface] ?? {});

  @override
  Future<DBusMethodResponse> setProperty(
    String interface,
    String name,
    DBusValue value,
  ) async {
    props[interface]![name] = value;
    await emitPropertiesChanged(interface, changedProperties: {name: value});
    return DBusMethodSuccessResponse();
  }
}

void main() {
  late DBusClient server;
  late FakeManager manager;
  late SteamOsManagerService service;
  late DBusAddress address;

  setUp(() async {
    final bus = DBusServer();
    address = await bus.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
    addTearDown(bus.close);
    server = DBusClient(address);
    addTearDown(server.close);
    await server.requestName(SteamOsManagerService.busName);
    manager = FakeManager();
    await server.registerObject(manager);
    service = SteamOsManagerService(client: DBusClient(address));
    addTearDown(service.close);
  });

  test('reads what the device offers, and only that', () async {
    final p = await service.read();
    expect(p.profile!.available, ['Eco', 'Balanced', 'Performance']);
    expect(p.profile!.current, 'Balanced');
    expect(p.cpuGovernor!.current, 'schedutil');
    expect(p.cpuScheduler, isNull);
    expect(p.gpu!.isManual, isFalse);
    expect((p.gpu!.manualClockMin, p.gpu!.manualClockMax), (220, 680));
  });

  test('writes and hears its own changes', () async {
    final changed = service.changes().first;
    await service.setProfile('Eco');
    await changed.timeout(const Duration(seconds: 5));
    await service.setGpuClock(400);
    final p = await service.read();
    expect(p.profile!.current, 'Eco');
    expect(p.gpu!.manualClock, 400);
  });

  test('offers nothing without SteamOS Manager', () async {
    final lone = DBusClient(address);
    await server.releaseName(SteamOsManagerService.busName);
    final empty = await SteamOsManagerService(client: lone).read();
    expect(empty.isEmpty, isTrue);
    await lone.close();
  });
}
