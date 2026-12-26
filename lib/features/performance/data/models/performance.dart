import 'package:equatable/equatable.dart';

/// A choice among the values a SteamOS Manager property accepts.
class Choice extends Equatable {
  final List<String> available;
  final String current;

  const Choice({required this.available, required this.current});

  Choice withCurrent(String value) =>
      Choice(available: available, current: value);

  @override
  List<Object?> get props => [available, current];
}

/// The GPU's performance level, and its clock when manual.
class GpuPerformance extends Equatable {
  final Choice level;

  /// MHz.
  final int manualClock;
  final int manualClockMin;
  final int manualClockMax;

  const GpuPerformance({
    required this.level,
    required this.manualClock,
    required this.manualClockMin,
    required this.manualClockMax,
  });

  static const manual = 'manual';

  bool get isManual => level.current == manual;
  bool get canBeManual => level.available.contains(manual);

  GpuPerformance copyWith({Choice? level, int? manualClock}) => GpuPerformance(
    level: level ?? this.level,
    manualClock: manualClock ?? this.manualClock,
    manualClockMin: manualClockMin,
    manualClockMax: manualClockMax,
  );

  @override
  List<Object?> get props => [
    level,
    manualClock,
    manualClockMin,
    manualClockMax,
  ];
}

/// What the device's SteamOS Manager offers. A null part is an interface
/// the device doesn't have.
class Performance extends Equatable {
  final Choice? profile;
  final Choice? cpuGovernor;
  final Choice? cpuScheduler;
  final GpuPerformance? gpu;

  const Performance({
    this.profile,
    this.cpuGovernor,
    this.cpuScheduler,
    this.gpu,
  });

  static const none = Performance();

  bool get isEmpty =>
      profile == null &&
      cpuGovernor == null &&
      cpuScheduler == null &&
      gpu == null;

  Performance copyWith({
    Choice? profile,
    Choice? cpuGovernor,
    Choice? cpuScheduler,
    GpuPerformance? gpu,
  }) => Performance(
    profile: profile ?? this.profile,
    cpuGovernor: cpuGovernor ?? this.cpuGovernor,
    cpuScheduler: cpuScheduler ?? this.cpuScheduler,
    gpu: gpu ?? this.gpu,
  );

  @override
  List<Object?> get props => [profile, cpuGovernor, cpuScheduler, gpu];
}
