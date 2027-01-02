import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dbus/dbus.dart';

/// Why a WireGuard file could not be read.
class WireGuardFormatException implements Exception {
  /// The 1-based line at fault; null when the file as a whole is wrong.
  final int? line;
  final String message;

  const WireGuardFormatException(this.message, [this.line]);

  @override
  String toString() => line == null ? message : 'line $line: $message';
}

class WireGuardPeer {
  final String publicKey;
  final String presharedKey;
  final String endpoint;

  /// CIDR blocks routed to this peer, each with its prefix.
  final List<String> allowedIps;
  final int? persistentKeepalive;

  const WireGuardPeer({
    required this.publicKey,
    this.presharedKey = '',
    this.endpoint = '',
    this.allowedIps = const [],
    this.persistentKeepalive,
  });
}

/// A wg-quick configuration file, as VPN providers hand them out.
class WireGuardConfig {
  final String privateKey;
  final int? listenPort;
  final int? mtu;
  final int? fwmark;
  final List<(InternetAddress, int)> addresses;
  final List<InternetAddress> dns;

  /// DNS entries that are not addresses, which wg-quick takes as search domains.
  final List<String> dnsSearch;
  final List<WireGuardPeer> peers;

  const WireGuardConfig({
    required this.privateKey,
    this.listenPort,
    this.mtu,
    this.fwmark,
    this.addresses = const [],
    this.dns = const [],
    this.dnsSearch = const [],
    this.peers = const [],
  });

  // wg-quick's own keys: scripts and routing that NetworkManager does itself.
  static const _ignored = {
    'table',
    'preup',
    'postup',
    'predown',
    'postdown',
    'saveconfig',
  };

  static WireGuardConfig parse(String text) {
    String? section;
    int? interfaceLine;
    String? privateKey;
    int? listenPort, mtu, fwmark;
    final addresses = <(InternetAddress, int)>[];
    final dns = <InternetAddress>[];
    final dnsSearch = <String>[];
    final peers = <Map<String, Object?>>[];

    final lines = const LineSplitter().convert(text);
    for (var i = 0; i < lines.length; i++) {
      final n = i + 1;
      final line = lines[i].split('#').first.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('[') && line.endsWith(']')) {
        section = line.substring(1, line.length - 1).trim().toLowerCase();
        if (section == 'interface') {
          if (interfaceLine != null) {
            throw WireGuardFormatException('a second [Interface]', n);
          }
          interfaceLine = n;
        } else if (section == 'peer') {
          peers.add({'line': n});
        } else {
          throw WireGuardFormatException('unknown section $line', n);
        }
        continue;
      }
      final eq = line.indexOf('=');
      if (eq <= 0) throw WireGuardFormatException('expected key = value', n);
      final key = line.substring(0, eq).trim().toLowerCase();
      final value = line.substring(eq + 1).trim();
      List<String> list() => [
        for (final v in value.split(','))
          if (v.trim().isNotEmpty) v.trim(),
      ];

      if (section == 'interface') {
        switch (key) {
          case 'privatekey':
            privateKey = _key(value, n);
          case 'listenport':
            listenPort = _int(value, n, max: 65535);
          case 'mtu':
            mtu = _int(value, n, min: 576, max: 65535);
          case 'fwmark':
            fwmark = value == 'off' ? null : _int(value, n, max: 0xffffffff);
          case 'address':
            addresses.addAll([for (final a in list()) _cidr(a, n)]);
          case 'dns':
            for (final d in list()) {
              final ip = InternetAddress.tryParse(d);
              ip == null ? dnsSearch.add(d) : dns.add(ip);
            }
          default:
            if (!_ignored.contains(key)) {
              throw WireGuardFormatException('unknown key $key', n);
            }
        }
      } else if (section == 'peer') {
        final peer = peers.last;
        switch (key) {
          case 'publickey':
            peer['publicKey'] = _key(value, n);
          case 'presharedkey':
            peer['presharedKey'] = _key(value, n);
          case 'allowedips':
            final ips = (peer['allowedIps'] ??= <String>[]) as List<String>;
            for (final a in list()) {
              final (ip, prefix) = _cidr(a, n);
              ips.add('${ip.address}/$prefix');
            }
          case 'endpoint':
            peer['endpoint'] = _endpoint(value, n);
          case 'persistentkeepalive':
            peer['keepalive'] = value == 'off'
                ? null
                : _int(value, n, max: 65535);
          default:
            throw WireGuardFormatException('unknown key $key', n);
        }
      } else {
        throw WireGuardFormatException('a key outside any section', n);
      }
    }

    if (interfaceLine == null) {
      throw const WireGuardFormatException('no [Interface] section');
    }
    if (privateKey == null) {
      throw WireGuardFormatException('no PrivateKey', interfaceLine);
    }
    if (peers.isEmpty) throw const WireGuardFormatException('no [Peer]');
    return WireGuardConfig(
      privateKey: privateKey,
      listenPort: listenPort,
      mtu: mtu,
      fwmark: fwmark,
      addresses: addresses,
      dns: dns,
      dnsSearch: dnsSearch,
      peers: [
        for (final p in peers)
          if (p['publicKey'] == null)
            throw WireGuardFormatException('no PublicKey', p['line'] as int)
          else
            WireGuardPeer(
              publicKey: p['publicKey'] as String,
              presharedKey: (p['presharedKey'] as String?) ?? '',
              endpoint: (p['endpoint'] as String?) ?? '',
              allowedIps: (p['allowedIps'] as List<String>?) ?? const [],
              persistentKeepalive: p['keepalive'] as int?,
            ),
      ],
    );
  }

  static String _key(String value, int line) {
    try {
      if (base64.decode(value).length == 32) return value;
    } on FormatException {
      // Reported below.
    }
    throw WireGuardFormatException('not a WireGuard key', line);
  }

  static int _int(String value, int line, {int min = 0, required int max}) {
    final v = value.startsWith('0x')
        ? int.tryParse(value.substring(2), radix: 16)
        : int.tryParse(value);
    if (v == null || v < min || v > max) {
      throw WireGuardFormatException('not a number in range: $value', line);
    }
    return v;
  }

  static (InternetAddress, int) _cidr(String value, int line) {
    final parts = value.split('/');
    final ip = InternetAddress.tryParse(parts.first);
    if (ip == null || parts.length > 2) {
      throw WireGuardFormatException('not an address: $value', line);
    }
    final max = ip.type == InternetAddressType.IPv4 ? 32 : 128;
    final prefix = parts.length == 2 ? int.tryParse(parts[1]) : max;
    if (prefix == null || prefix < 0 || prefix > max) {
      throw WireGuardFormatException('not an address: $value', line);
    }
    return (ip, prefix);
  }

  static String _endpoint(String value, int line) {
    final colon = value.lastIndexOf(':');
    final port = colon < 0 ? null : int.tryParse(value.substring(colon + 1));
    var host = colon < 0 ? '' : value.substring(0, colon);
    if (host.startsWith('[') && host.endsWith(']')) {
      host = host.substring(1, host.length - 1);
      if (InternetAddress.tryParse(host)?.type != InternetAddressType.IPv6) {
        host = '';
      }
    } else if (host.contains(':')) {
      host = '';
    }
    if (host.isEmpty || port == null || port < 1 || port > 65535) {
      throw WireGuardFormatException('not a host:port endpoint: $value', line);
    }
    return value;
  }

  List<(InternetAddress, int)> _addresses(InternetAddressType type) => [
    for (final a in addresses)
      if (a.$1.type == type) a,
  ];

  /// NetworkManager settings for this tunnel, shaped as `nmcli connection
  /// import` would make them, but left off until it is switched on.
  Map<String, Map<String, DBusValue>> toNetworkManager({
    required String name,
    required String interfaceName,
    required String uuid,
  }) {
    final v4 = _addresses(InternetAddressType.IPv4);
    final v6 = _addresses(InternetAddressType.IPv6);
    final dns4 = [
      for (final d in dns)
        if (d.type == InternetAddressType.IPv4) d,
    ];
    final dns6 = [
      for (final d in dns)
        if (d.type == InternetAddressType.IPv6) d,
    ];
    // "~" sends every lookup to the tunnel's DNS, as nmcli's import does.
    final search = DBusArray.string(dnsSearch.isEmpty ? ['~'] : dnsSearch);
    DBusArray addressData(List<(InternetAddress, int)> list) =>
        DBusArray(DBusSignature('a{sv}'), [
          for (final (ip, prefix) in list)
            DBusDict.stringVariant({
              'address': DBusString(ip.address),
              'prefix': DBusUint32(prefix),
            }),
        ]);

    return {
      'connection': {
        'id': DBusString(name),
        'uuid': DBusString(uuid),
        'type': const DBusString('wireguard'),
        'interface-name': DBusString(interfaceName),
        'autoconnect': const DBusBoolean(false),
      },
      'wireguard': {
        'private-key': DBusString(privateKey),
        'private-key-flags': const DBusUint32(0),
        if (listenPort != null) 'listen-port': DBusUint32(listenPort!),
        if (mtu != null) 'mtu': DBusUint32(mtu!),
        if (fwmark != null) 'fwmark': DBusUint32(fwmark!),
        'peers': DBusArray(DBusSignature('a{sv}'), [
          for (final p in peers)
            DBusDict.stringVariant({
              'public-key': DBusString(p.publicKey),
              'allowed-ips': DBusArray.string(p.allowedIps),
              if (p.endpoint.isNotEmpty) 'endpoint': DBusString(p.endpoint),
              if (p.presharedKey.isNotEmpty) ...{
                'preshared-key': DBusString(p.presharedKey),
                'preshared-key-flags': const DBusUint32(0),
              },
              if (p.persistentKeepalive != null)
                'persistent-keepalive': DBusUint32(p.persistentKeepalive!),
            }),
        ]),
      },
      'ipv4': v4.isEmpty
          ? {'method': const DBusString('disabled')}
          : {
              'method': const DBusString('manual'),
              'address-data': addressData(v4),
              if (dns4.isNotEmpty) ...{
                // NetworkManager wants IPv4 DNS as network-order integers.
                'dns': DBusArray.uint32([
                  for (final d in dns4)
                    ByteData.sublistView(
                      Uint8List.fromList(d.rawAddress),
                    ).getUint32(0, Endian.little),
                ]),
                'dns-search': search,
              },
            },
      'ipv6': v6.isEmpty
          ? {'method': const DBusString('disabled')}
          : {
              'method': const DBusString('manual'),
              'address-data': addressData(v6),
              if (dns6.isNotEmpty) ...{
                'dns': DBusArray(DBusSignature('ay'), [
                  for (final d in dns6) DBusArray.byte(d.rawAddress),
                ]),
                if (dns4.isEmpty) 'dns-search': search,
              },
            },
    };
  }
}
