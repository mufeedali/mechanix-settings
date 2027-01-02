import 'package:equatable/equatable.dart';

/// What the update service reports.
class Updates extends Equatable {
  /// `idle`, `checking`, `updating` or `rolling-back`.
  final String state;
  final double progress;

  /// `downloading`, `importing` or `staging`, during an update.
  final String phase;

  /// Whether the running update can still be cancelled: until it stages.
  final bool canCancel;
  final String channel;

  /// Tag and name of each channel offered.
  final List<(String, String)> channels;
  final String bootedVersion;

  /// Downloaded, taking over at the next restart; empty if none.
  final String stagedVersion;
  final String rollbackVersion;
  final bool rollbackQueued;
  final bool updateAvailable;
  final String availableVersion;

  /// The last check; null for never.
  final DateTime? lastChecked;
  final String lastError;

  const Updates({
    this.state = 'idle',
    this.progress = 0,
    this.phase = '',
    this.canCancel = false,
    this.channel = '',
    this.channels = const [],
    this.bootedVersion = '',
    this.stagedVersion = '',
    this.rollbackVersion = '',
    this.rollbackQueued = false,
    this.updateAvailable = false,
    this.availableVersion = '',
    this.lastChecked,
    this.lastError = '',
  });

  bool get busy => state != 'idle';

  /// A restart applies something: a staged update or a queued rollback.
  bool get restartPending => stagedVersion.isNotEmpty || rollbackQueued;

  @override
  List<Object?> get props => [
    state,
    progress,
    phase,
    canCancel,
    channel,
    channels,
    bootedVersion,
    stagedVersion,
    rollbackVersion,
    rollbackQueued,
    updateAvailable,
    availableVersion,
    lastChecked,
    lastError,
  ];
}
