import 'package:equatable/equatable.dart';

abstract class LightingEvent extends Equatable {
  const LightingEvent();

  @override
  List<Object?> get props => [];
}

/// Looks for the LED service, loads the settings and follows changes.
class LightingStarted extends LightingEvent {
  const LightingStarted();
}

/// The service reported a change.
class LightingRefreshed extends LightingEvent {
  const LightingRefreshed();
}

class LightingEnabledChanged extends LightingEvent {
  final bool enabled;

  const LightingEnabledChanged(this.enabled);

  @override
  List<Object?> get props => [enabled];
}

class LightingLinkedChanged extends LightingEvent {
  final bool linked;

  const LightingLinkedChanged(this.linked);

  @override
  List<Object?> get props => [linked];
}

class LightingFollowDisplayChanged extends LightingEvent {
  final bool follow;

  const LightingFollowDisplayChanged(this.follow);

  @override
  List<Object?> get props => [follow];
}

/// A zone's colour (0xRRGGBB) and/or brightness (0-255).
class LightingZoneChanged extends LightingEvent {
  final String zone;
  final int? color;
  final int? brightness;

  const LightingZoneChanged(this.zone, {this.color, this.brightness});

  @override
  List<Object?> get props => [zone, color, brightness];
}
