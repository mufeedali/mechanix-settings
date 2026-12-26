import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';

class PerformanceState extends Equatable {
  /// Done reading what the device offers.
  final bool loaded;
  final Performance performance;

  /// The last write failed; shown once.
  final bool failed;

  const PerformanceState({
    this.loaded = false,
    this.performance = Performance.none,
    this.failed = false,
  });

  /// Whether to offer the Performance page at all.
  bool get available => loaded && !performance.isEmpty;

  PerformanceState copyWith({
    bool? loaded,
    Performance? performance,
    bool failed = false,
  }) => PerformanceState(
    loaded: loaded ?? this.loaded,
    performance: performance ?? this.performance,
    failed: failed,
  );

  @override
  List<Object?> get props => [loaded, performance, failed];
}
