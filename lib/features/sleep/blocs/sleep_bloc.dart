import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/sleep/data/sleep_repository.dart';
import 'package:mechanix_settings/generated/power.dart';

sealed class SleepEvent extends Equatable {
  const SleepEvent();

  @override
  List<Object?> get props => [];
}

class SleepStarted extends SleepEvent {
  const SleepStarted();
}

class PowerKeySelected extends SleepEvent {
  final SleepPowerKey value;
  const PowerKeySelected(this.value);

  @override
  List<Object?> get props => [value];
}

class SleepWhenIdleToggled extends SleepEvent {
  final bool on;
  const SleepWhenIdleToggled(this.on);

  @override
  List<Object?> get props => [on];
}

class SleepState extends Equatable {
  final bool loaded;
  final SleepPowerKey powerKey;
  final bool whenIdle;
  final bool suspends;

  /// The last write failed; shown once.
  final bool failed;

  const SleepState({
    this.loaded = false,
    this.powerKey = SleepPowerKey.screenOff,
    this.whenIdle = true,
    this.suspends = false,
    this.failed = false,
  });

  SleepState copyWith({
    bool? loaded,
    SleepPowerKey? powerKey,
    bool? whenIdle,
    bool? suspends,
    bool failed = false,
  }) => SleepState(
    loaded: loaded ?? this.loaded,
    powerKey: powerKey ?? this.powerKey,
    whenIdle: whenIdle ?? this.whenIdle,
    suspends: suspends ?? this.suspends,
    failed: failed,
  );

  SleepState withSettings(SleepSettings s) => copyWith(
    loaded: true,
    powerKey: s.powerKey,
    whenIdle: s.whenIdle,
    suspends: s.suspends,
  );

  @override
  List<Object?> get props => [loaded, powerKey, whenIdle, suspends, failed];
}

class SleepBloc extends Bloc<SleepEvent, SleepState> {
  final SleepRepository _repository;

  SleepBloc(this._repository) : super(const SleepState()) {
    on<SleepStarted>(_onStarted);
    on<PowerKeySelected>(
      (e, emit) => _write(
        emit,
        state.copyWith(powerKey: e.value),
        () => _repository.setPowerKey(e.value),
      ),
    );
    on<SleepWhenIdleToggled>(
      (e, emit) => _write(
        emit,
        state.copyWith(whenIdle: e.on),
        () => _repository.setWhenIdle(e.on),
      ),
    );
  }

  Future<void> _onStarted(SleepStarted event, Emitter<SleepState> emit) async {
    try {
      emit(state.withSettings(await _repository.read()));
    } catch (e, stack) {
      AppLogger.e("SleepBloc: reading", error: e, stack: stack);
      return;
    }
    Future<void> reload({bool failed = false}) async {
      final settings = await _repository.read();
      emit(state.withSettings(settings).copyWith(failed: failed));
    }

    await Future.wait([
      emit.onEach<void>(
        _repository.changes(),
        onData: (_) => reload(),
        onError: (e, stack) =>
            AppLogger.e("SleepBloc: changes", error: e, stack: stack),
      ),
      emit.onEach<void>(
        _repository.writeFailures(),
        onData: (_) => reload(failed: true),
        onError: (e, stack) =>
            AppLogger.e("SleepBloc: write failures", error: e, stack: stack),
      ),
    ]);
  }

  Future<void> _write(
    Emitter<SleepState> emit,
    SleepState next,
    Future<void> Function() write,
  ) async {
    final before = state;
    emit(next);
    try {
      await write();
    } on SleepWriteException {
      emit(before.copyWith(failed: true));
    }
  }
}
