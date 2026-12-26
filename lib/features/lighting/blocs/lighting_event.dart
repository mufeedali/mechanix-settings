import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';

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

/// A zone's effect (every zone's while linked).
class LightingEffectChanged extends LightingEvent {
  final String zone;
  final LightingEffect effect;

  const LightingEffectChanged(this.zone, this.effect);

  @override
  List<Object?> get props => [zone, effect];
}

/// A zone's brightness, 0-255 (every zone's while linked).
class LightingBrightnessChanged extends LightingEvent {
  final String zone;
  final int brightness;

  const LightingBrightnessChanged(this.zone, this.brightness);

  @override
  List<Object?> get props => [zone, brightness];
}
