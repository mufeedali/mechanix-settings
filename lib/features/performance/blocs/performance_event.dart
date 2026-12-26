import 'package:equatable/equatable.dart';

sealed class PerformanceEvent extends Equatable {
  const PerformanceEvent();

  @override
  List<Object?> get props => [];
}

/// Load what the device offers, then follow changes made elsewhere.
class PerformanceStarted extends PerformanceEvent {
  const PerformanceStarted();
}

class ProfileSelected extends PerformanceEvent {
  final String value;
  const ProfileSelected(this.value);

  @override
  List<Object?> get props => [value];
}

class CpuGovernorSelected extends PerformanceEvent {
  final String value;
  const CpuGovernorSelected(this.value);

  @override
  List<Object?> get props => [value];
}

class CpuSchedulerSelected extends PerformanceEvent {
  final String value;
  const CpuSchedulerSelected(this.value);

  @override
  List<Object?> get props => [value];
}

/// Manual GPU clock on (the clock below), or back to automatic.
class GpuManualToggled extends PerformanceEvent {
  final bool manual;
  const GpuManualToggled(this.manual);

  @override
  List<Object?> get props => [manual];
}

/// A GPU clock in MHz, applied once the slider is let go.
class GpuClockChanged extends PerformanceEvent {
  final int mhz;
  const GpuClockChanged(this.mhz);

  @override
  List<Object?> get props => [mhz];
}
