import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/exceptions/performance_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';
import 'package:mechanix_settings/features/performance/data/repositories/performance_repository.dart';
import 'performance_event.dart';
import 'performance_state.dart';

class PerformanceBloc extends Bloc<PerformanceEvent, PerformanceState> {
  final PerformanceRepository _repository;

  PerformanceBloc(this._repository) : super(const PerformanceState()) {
    on<PerformanceStarted>(_onStarted);
    on<ProfileSelected>(
      (e, emit) => _apply(
        emit,
        (p) => p.copyWith(profile: p.profile?.withCurrent(e.value)),
        () => _repository.setProfile(e.value),
      ),
    );
    on<CpuGovernorSelected>(
      (e, emit) => _apply(
        emit,
        (p) => p.copyWith(cpuGovernor: p.cpuGovernor?.withCurrent(e.value)),
        () => _repository.setCpuGovernor(e.value),
      ),
    );
    on<CpuSchedulerSelected>(
      (e, emit) => _apply(
        emit,
        (p) => p.copyWith(cpuScheduler: p.cpuScheduler?.withCurrent(e.value)),
        () => _repository.setCpuScheduler(e.value),
      ),
    );
    on<GpuManualToggled>(_onGpuManual);
    on<GpuClockChanged>(
      (e, emit) => _apply(
        emit,
        (p) => p.copyWith(gpu: p.gpu?.copyWith(manualClock: e.mhz)),
        () => _repository.setGpuClock(e.mhz),
      ),
    );
  }

  Future<void> _onStarted(
    PerformanceStarted event,
    Emitter<PerformanceState> emit,
  ) async {
    emit(state.copyWith(loaded: true, performance: await _repository.read()));
    await emit.onEach<void>(
      _repository.changes(),
      onData: (_) async {
        // Await before reading state, which may change meanwhile.
        final performance = await _repository.read();
        emit(state.copyWith(performance: performance));
      },
      onError: (e, stack) =>
          AppLogger.e("PerformanceBloc: changes", error: e, stack: stack),
    );
  }

  /// Shows [change] at once; on a failed [write], goes back and says so.
  Future<void> _apply(
    Emitter<PerformanceState> emit,
    Performance Function(Performance) change,
    Future<void> Function() write,
  ) async {
    final before = state.performance;
    emit(state.copyWith(performance: change(before)));
    try {
      await write();
    } on SetPerformanceException {
      emit(state.copyWith(performance: before, failed: true));
    }
  }

  Future<void> _onGpuManual(
    GpuManualToggled event,
    Emitter<PerformanceState> emit,
  ) {
    final gpu = state.performance.gpu;
    if (gpu == null) return Future.value();
    final level = event.manual
        ? GpuPerformance.manual
        : (gpu.level.available.contains('auto')
              ? 'auto'
              : gpu.level.available.first);
    return _apply(
      emit,
      (p) => p.copyWith(gpu: gpu.copyWith(level: gpu.level.withCurrent(level))),
      () => _repository.setGpuLevel(level),
    );
  }
}
