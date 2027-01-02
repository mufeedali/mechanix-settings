import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/vpn/data/wireguard_config.dart';

// Test keys only: 32 bytes each, base64.
const privateKey = 'yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=';
const publicKey = 'xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=';
const presharedKey = 'FpCyhws9cxwWoV4xELtfJvjJN+zQVRPISllRWgeopVE=';

/// Shaped like the files Proton VPN's site hands out.
const proton =
    '''
[Interface]
# Key for handheld
# Bouncing = 3
# NetShield = 1
# Moderate NAT = off
# VPN Accelerator = on
PrivateKey = $privateKey
Address = 10.2.0.2/32
DNS = 10.2.0.1

[Peer]
# NL-FREE#42
PublicKey = $publicKey
AllowedIPs = 0.0.0.0/0, ::/0
Endpoint = 192.0.2.10:51820
''';

void main() {
  group('parse', () {
    test('reads a Proton VPN file', () {
      final c = WireGuardConfig.parse(proton);
      expect(c.privateKey, privateKey);
      expect(c.addresses.single.$1.address, '10.2.0.2');
      expect(c.addresses.single.$2, 32);
      expect(c.dns.single.address, '10.2.0.1');
      expect(c.dnsSearch, isEmpty);
      final peer = c.peers.single;
      expect(peer.publicKey, publicKey);
      expect(peer.allowedIps, ['0.0.0.0/0', '::/0']);
      expect(peer.endpoint, '192.0.2.10:51820');
      expect(peer.presharedKey, isEmpty);
      expect(peer.persistentKeepalive, isNull);
    });

    test('takes keys in any case, repeats, and everything optional', () {
      final c = WireGuardConfig.parse('''
[interface]
privatekey=$privateKey
address = 10.64.0.2/32
ADDRESS = fc00:bbbb::2/128
ListenPort = 51820
MTU = 1380
FwMark = 0xca6c
DNS = 10.64.0.1, fc00:bbbb::1, corp.example
PostUp = iptables -A something
Table = off

[Peer]
PublicKey = $publicKey
PresharedKey = $presharedKey
AllowedIPs = 10.0.0.0/8
AllowedIPs = 192.168.5.1
Endpoint = [2001:db8::1]:443
PersistentKeepalive = 25

[Peer]
PublicKey = $publicKey
Endpoint = vpn.example.com:51820
''');
      expect(c.addresses.map((a) => '${a.$1.address}/${a.$2}'), [
        '10.64.0.2/32',
        'fc00:bbbb::2/128',
      ]);
      expect(c.listenPort, 51820);
      expect(c.mtu, 1380);
      expect(c.fwmark, 0xca6c);
      expect(c.dns.map((d) => d.address), ['10.64.0.1', 'fc00:bbbb::1']);
      expect(c.dnsSearch, ['corp.example']);
      expect(c.peers, hasLength(2));
      expect(c.peers[0].allowedIps, ['10.0.0.0/8', '192.168.5.1/32']);
      expect(c.peers[0].endpoint, '[2001:db8::1]:443');
      expect(c.peers[0].presharedKey, presharedKey);
      expect(c.peers[0].persistentKeepalive, 25);
      expect(c.peers[1].endpoint, 'vpn.example.com:51820');
    });

    void rejects(String text, {int? line}) => expect(
      () => WireGuardConfig.parse(text),
      throwsA(
        isA<WireGuardFormatException>().having((e) => e.line, 'line', line),
      ),
    );

    test('rejects what is not a WireGuard file', () {
      rejects('');
      rejects('<html>Sign in</html>', line: 1);
      rejects('[Peer]\nPublicKey = $publicKey\n');
      rejects(
        '[Interface]\nAddress = 10.2.0.2/32\n[Peer]\nPublicKey = $publicKey\n',
        line: 1,
      );
      rejects('[Interface]\nPrivateKey = $privateKey\n');
    });

    test('points at the line at fault', () {
      rejects('[Interface]\nPrivateKey = short\n', line: 2);
      rejects(
        '[Interface]\nPrivateKey = $privateKey\nAddress = 10.2.0.300/32\n',
        line: 3,
      );
      rejects(
        '[Interface]\nPrivateKey = $privateKey\nAddress = 10.2.0.2/33\n',
        line: 3,
      );
      rejects(
        '[Interface]\nPrivateKey = $privateKey\nColour = blue\n',
        line: 3,
      );
      rejects(
        '[Interface]\nPrivateKey = $privateKey\n[Peer]\nPublicKey = $publicKey\nEndpoint = 192.0.2.10\n',
        line: 5,
      );
      rejects(
        '[Interface]\nPrivateKey = $privateKey\n[Peer]\nPublicKey = $publicKey\nEndpoint = 2001:db8::1:51820\n',
        line: 5,
      );
      rejects(
        '[Interface]\nPrivateKey = $privateKey\n[Peer]\nAllowedIPs = 0.0.0.0/0\n',
        line: 3,
      );
      rejects('[Interface]\nPrivateKey = $privateKey\n[Interface]\n', line: 3);
    });
  });

  group('toNetworkManager', () {
    test("matches nmcli's import, left off", () {
      final s = WireGuardConfig.parse(
        proton,
      ).toNetworkManager(name: 'NL-FREE#42', interfaceName: 'wg0', uuid: 'u');
      expect(s['connection'], {
        'id': const DBusString('NL-FREE#42'),
        'uuid': const DBusString('u'),
        'type': const DBusString('wireguard'),
        'interface-name': const DBusString('wg0'),
        'autoconnect': const DBusBoolean(false),
      });
      expect(s['wireguard']!['private-key'], const DBusString(privateKey));
      expect(s['wireguard']!['private-key-flags'], const DBusUint32(0));
      expect(
        s['wireguard']!['peers'],
        DBusArray(DBusSignature('a{sv}'), [
          DBusDict.stringVariant({
            'public-key': const DBusString(publicKey),
            'allowed-ips': DBusArray.string(['0.0.0.0/0', '::/0']),
            'endpoint': const DBusString('192.0.2.10:51820'),
          }),
        ]),
      );
      expect(s['ipv4']!['method'], const DBusString('manual'));
      expect(
        s['ipv4']!['address-data'],
        DBusArray(DBusSignature('a{sv}'), [
          DBusDict.stringVariant({
            'address': const DBusString('10.2.0.2'),
            'prefix': const DBusUint32(32),
          }),
        ]),
      );
      // 10.2.0.1 in network byte order, read as a little-endian integer.
      expect(
        s['ipv4']!['dns'],
        DBusArray.uint32([10 | 2 << 8 | 0 << 16 | 1 << 24]),
      );
      expect(s['ipv4']!['dns-search'], DBusArray.string(['~']));
      expect(s['ipv6'], {'method': const DBusString('disabled')});
    });

    test('carries IPv6, search domains and peer options', () {
      final s = WireGuardConfig.parse('''
[Interface]
PrivateKey = $privateKey
Address = fc00:bbbb::2/128
DNS = fc00:bbbb::1, corp.example
[Peer]
PublicKey = $publicKey
PresharedKey = $presharedKey
PersistentKeepalive = 25
AllowedIPs = ::/0
''').toNetworkManager(name: 'n', interfaceName: 'wg1', uuid: 'u');
      expect(s['ipv4'], {'method': const DBusString('disabled')});
      expect(s['ipv6']!['method'], const DBusString('manual'));
      expect(
        s['ipv6']!['dns'],
        DBusArray(DBusSignature('ay'), [
          DBusArray.byte(InternetAddress('fc00:bbbb::1').rawAddress),
        ]),
      );
      expect(s['ipv6']!['dns-search'], DBusArray.string(['corp.example']));
      final peer = (s['wireguard']!['peers'] as DBusArray).children.single
          .asStringVariantDict();
      expect(peer['preshared-key'], const DBusString(presharedKey));
      expect(peer['preshared-key-flags'], const DBusUint32(0));
      expect(peer['persistent-keepalive'], const DBusUint32(25));
      expect(peer.containsKey('endpoint'), isFalse);
    });
  });
}
