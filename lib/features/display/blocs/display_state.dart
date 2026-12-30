import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/display/data/models/display_enums.dart';

class DisplayState extends Equatable {
  final double brightness;
  final bool isAutoBrightness;

  /// Whether there is a light sensor; without one the page offers no automatic mode.
  final bool isAutoBrightnessAvailable;
  final int screenTimeout;

  /// Whether the panel has a refresh rate to choose.
  final bool isSmoothMotionAvailable;

  /// The panel at its highest refresh rate (on) or 60 Hz (off).
  final bool isSmoothMotion;
  final DisplayStatus status;
  final DisplayError? error;

  const DisplayState({
    this.brightness = 0.5,
    this.isAutoBrightness = true,
    this.isAutoBrightnessAvailable = true,
    this.screenTimeout = 60,
    this.isSmoothMotionAvailable = false,
    this.isSmoothMotion = true,
    this.status = DisplayStatus.initial,
    this.error,
  });

  DisplayState copyWith({
    double? brightness,
    bool? isAutoBrightness,
    bool? isAutoBrightnessAvailable,
    int? screenTimeout,
    bool? isSmoothMotionAvailable,
    bool? isSmoothMotion,
    DisplayStatus? status,
    DisplayError? error,
  }) {
    return DisplayState(
      brightness: brightness ?? this.brightness,
      isAutoBrightness: isAutoBrightness ?? this.isAutoBrightness,
      isAutoBrightnessAvailable:
          isAutoBrightnessAvailable ?? this.isAutoBrightnessAvailable,
      screenTimeout: screenTimeout ?? this.screenTimeout,
      isSmoothMotionAvailable:
          isSmoothMotionAvailable ?? this.isSmoothMotionAvailable,
      isSmoothMotion: isSmoothMotion ?? this.isSmoothMotion,
      status: status ?? this.status,
      error: error,
    );
  }

  @override
  List<Object?> get props => [
    brightness,
    isAutoBrightness,
    isAutoBrightnessAvailable,
    screenTimeout,
    isSmoothMotionAvailable,
    isSmoothMotion,
    status,
    error,
  ];
}
