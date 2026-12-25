import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';

class LightingState extends Equatable {
  final LightingStatus status;
  final LightingSettings settings;
  final LightingError? error;

  const LightingState({
    this.status = LightingStatus.initial,
    this.settings = const LightingSettings(),
    this.error,
  });

  /// Whether to offer the Lighting page at all.
  bool get hasLights =>
      status != LightingStatus.initial &&
      status != LightingStatus.unavailable &&
      settings.available;

  LightingState copyWith({
    LightingStatus? status,
    LightingSettings? settings,
    LightingError? error,
  }) => LightingState(
    status: status ?? this.status,
    settings: settings ?? this.settings,
    error: error,
  );

  @override
  List<Object?> get props => [status, settings, error];
}
