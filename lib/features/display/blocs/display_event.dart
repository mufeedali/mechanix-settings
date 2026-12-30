import 'package:equatable/equatable.dart';

abstract class DisplayEvent extends Equatable {
  const DisplayEvent();

  @override
  List<Object?> get props => [];
}

class DisplayInit extends DisplayEvent {
  const DisplayInit();
}

class LoadDisplaySettings extends DisplayEvent {
  const LoadDisplaySettings();
}

class SetBrightness extends DisplayEvent {
  final double brightness;

  const SetBrightness(this.brightness);

  @override
  List<Object?> get props => [brightness];
}

class SetAutoBrightness extends DisplayEvent {
  final bool enabled;

  const SetAutoBrightness(this.enabled);

  @override
  List<Object?> get props => [enabled];
}

/// The panel at its highest refresh rate, or 60 Hz.
class SetSmoothMotion extends DisplayEvent {
  final bool on;

  const SetSmoothMotion(this.on);

  @override
  List<Object?> get props => [on];
}

class SetScreenTimeout extends DisplayEvent {
  final int timeoutSeconds;

  const SetScreenTimeout(this.timeoutSeconds);

  @override
  List<Object?> get props => [timeoutSeconds];
}
