import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/exceptions/controller_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/controller/data/repositories/controller_repository.dart';
import 'package:mechanix_settings/generated/input.dart';

sealed class ControllerEvent extends Equatable {
  const ControllerEvent();

  @override
  List<Object?> get props => [];
}

class ControllerStarted extends ControllerEvent {
  const ControllerStarted();
}

class ControllerTargetSelected extends ControllerEvent {
  final GamepadTarget target;
  const ControllerTargetSelected(this.target);

  @override
  List<Object?> get props => [target];
}

class ControllerState extends Equatable {
  final bool available;
  final GamepadTarget target;

  /// The last change failed; shown once.
  final bool failed;

  const ControllerState({
    this.available = false,
    this.target = GamepadTarget.xboxSeries,
    this.failed = false,
  });

  ControllerState copyWith({
    bool? available,
    GamepadTarget? target,
    bool failed = false,
  }) => ControllerState(
    available: available ?? this.available,
    target: target ?? this.target,
    failed: failed,
  );

  @override
  List<Object?> get props => [available, target, failed];
}

class ControllerBloc extends Bloc<ControllerEvent, ControllerState> {
  final ControllerRepository _repository;

  ControllerBloc(this._repository) : super(const ControllerState()) {
    on<ControllerStarted>(_onStarted);
    on<ControllerTargetSelected>(_onSelected);
  }

  Future<void> _onStarted(
    ControllerStarted event,
    Emitter<ControllerState> emit,
  ) async {
    if (!await _repository.isAvailable()) return;
    try {
      final target = await _repository.getTarget();
      emit(state.copyWith(available: true, target: target));
    } catch (e, stack) {
      AppLogger.e("ControllerBloc: reading the target", error: e, stack: stack);
      return;
    }
    await emit.onEach<GamepadTarget>(
      _repository.targetChanges(),
      onData: (target) => emit(state.copyWith(target: target)),
      onError: (e, stack) =>
          AppLogger.e("ControllerBloc: changes", error: e, stack: stack),
    );
  }

  Future<void> _onSelected(
    ControllerTargetSelected event,
    Emitter<ControllerState> emit,
  ) async {
    final before = state.target;
    emit(state.copyWith(target: event.target));
    try {
      await _repository.setTarget(event.target);
    } on SetControllerTargetException {
      emit(state.copyWith(target: before, failed: true));
    }
  }
}
