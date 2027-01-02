import 'package:equatable/equatable.dart';

enum VpnState { off, connecting, connected, disconnecting }

/// A saved WireGuard profile.
class VpnProfile extends Equatable {
  /// NetworkManager's object path for the profile.
  final String path;
  final String name;
  final String interfaceName;

  /// Seconds since the epoch it last connected; 0 for never.
  final int lastUsed;
  final VpnState state;

  /// The running connection's object path, while there is one.
  final String? activePath;

  const VpnProfile({
    required this.path,
    required this.name,
    this.interfaceName = '',
    this.lastUsed = 0,
    this.state = VpnState.off,
    this.activePath,
  });

  /// Counts as on from the moment it starts connecting.
  bool get on => state == VpnState.connecting || state == VpnState.connected;

  @override
  List<Object?> get props => [
    path,
    name,
    interfaceName,
    lastUsed,
    state,
    activePath,
  ];
}
