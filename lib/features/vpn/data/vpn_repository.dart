import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/vpn/data/file_chooser.dart';
import 'package:mechanix_settings/features/vpn/data/vpn.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_service.dart';
import 'package:mechanix_settings/features/vpn/data/wireguard_config.dart';

abstract class VpnRepository {
  /// Null without NetworkManager.
  Future<List<VpnProfile>?> read();
  Stream<void> changes();
  Future<void> setOn(VpnProfile profile, bool on);

  /// Null if the user picked nothing.
  Future<Uri?> pickFile({required String title, required String acceptLabel});

  /// Saves the WireGuard file at [file] as a profile; returns its name.
  Future<String> import(Uri file);
  Future<void> remove(VpnProfile profile);
  Future<void> close();
}

class VpnRepositoryImpl implements VpnRepository {
  // Real configurations are a few hundred bytes.
  static const _maxFileSize = 64 * 1024;

  final DBusClient _system;
  final DBusClient _session;
  final VpnService _service;
  final FileChooser _chooser;

  /// Names of network interfaces already on the system.
  final Future<Set<String>> Function() _interfaces;

  VpnRepositoryImpl({
    DBusClient? system,
    DBusClient? session,
    Future<Set<String>> Function()? interfaces,
  }) : this._(
         system ?? DBusClient.system(),
         session ?? DBusClient.session(),
         interfaces,
       );

  VpnRepositoryImpl._(
    this._system,
    this._session,
    Future<Set<String>> Function()? interfaces,
  ) : _service = VpnService(_system),
      _chooser = FileChooser(_session),
      _interfaces = interfaces ?? _systemInterfaces;

  static Future<Set<String>> _systemInterfaces() async => {
    for (final i in await NetworkInterface.list(includeLoopback: true)) i.name,
  };

  @override
  Future<List<VpnProfile>?> read() async {
    final profiles = await _service.read();
    profiles?.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return profiles;
  }

  @override
  Stream<void> changes() => _service.changes();

  @override
  Future<void> setOn(VpnProfile profile, bool on) async {
    if (!on) {
      if (profile.activePath != null) {
        await _service.deactivate(profile.activePath!);
      }
      return;
    }
    // Two full tunnels would fight over the default route.
    for (final other in await _service.read() ?? const <VpnProfile>[]) {
      if (other.path != profile.path && other.activePath != null) {
        await _service.deactivate(other.activePath!);
      }
    }
    await _service.activate(profile.path);
  }

  @override
  Future<Uri?> pickFile({
    required String title,
    required String acceptLabel,
  }) async {
    try {
      return await _chooser.openFile(
        title: title,
        acceptLabel: acceptLabel,
        filterName: 'WireGuard',
        patterns: const ['*.conf'],
      );
    } on DBusMethodResponseException catch (e) {
      throw VpnException(VpnError.failed, e.errorName);
    }
  }

  @override
  Future<String> import(Uri file) async {
    final WireGuardConfig config;
    try {
      final f = File.fromUri(file);
      if (await f.length() > _maxFileSize) {
        throw const WireGuardFormatException('too large');
      }
      config = WireGuardConfig.parse(utf8.decode(await f.readAsBytes()));
    } on WireGuardFormatException catch (e) {
      throw VpnException(VpnError.invalidFile, e.message, e.line);
    } on FormatException catch (e) {
      throw VpnException(VpnError.invalidFile, e.message);
    } on FileSystemException catch (e) {
      throw VpnException(VpnError.failed, e.message);
    }

    final existing = await _service.read() ?? const <VpnProfile>[];
    final name = uniqueName(profileName(file), {
      for (final p in existing) p.name,
    });
    final interfaceName = freeInterfaceName({
      for (final p in existing) p.interfaceName,
      ...await _interfaces(),
    });
    await _service.add(
      config.toNetworkManager(
        name: name,
        interfaceName: interfaceName,
        uuid: _uuid(),
      ),
    );
    return name;
  }

  @override
  Future<void> remove(VpnProfile profile) async {
    if (profile.activePath != null) {
      await _service.deactivate(profile.activePath!);
    }
    await _service.delete(profile.path);
  }

  @override
  Future<void> close() async {
    await _system.close();
    await _session.close();
  }

  /// The file's name without `.conf`, as providers name their servers.
  static String profileName(Uri file) {
    final base = file.pathSegments.lastOrNull ?? '';
    final stem = base.toLowerCase().endsWith('.conf')
        ? base.substring(0, base.length - 5)
        : base;
    return stem.trim().isEmpty ? 'WireGuard' : stem.trim();
  }

  static String uniqueName(String name, Set<String> taken) {
    if (!taken.contains(name)) return name;
    for (var i = 2; ; i++) {
      final candidate = '$name ($i)';
      if (!taken.contains(candidate)) return candidate;
    }
  }

  /// Interface names are capped at 15 characters, shorter than most
  /// providers' file names, so tunnels get wg0, wg1, ...
  static String freeInterfaceName(Set<String> taken) {
    for (var i = 0; ; i++) {
      if (!taken.contains('wg$i')) return 'wg$i';
    }
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }
}
