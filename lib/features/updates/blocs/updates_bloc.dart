import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/updates/data/update_service.dart';
import 'package:mechanix_settings/features/updates/data/updates.dart';
import 'package:mechanix_settings/features/updates/data/updates_repository.dart';

sealed class UpdatesEvent extends Equatable {
  const UpdatesEvent();

  @override
  List<Object?> get props => [];
}

class UpdatesStarted extends UpdatesEvent {
  const UpdatesStarted();
}

class UpdatesCheckRequested extends UpdatesEvent {
  const UpdatesCheckRequested();
}

class UpdatesInstallRequested extends UpdatesEvent {
  const UpdatesInstallRequested();
}

class UpdatesCancelRequested extends UpdatesEvent {
  const UpdatesCancelRequested();
}

class UpdatesChannelSelected extends UpdatesEvent {
  final String tag;
  const UpdatesChannelSelected(this.tag);

  @override
  List<Object?> get props => [tag];
}

class UpdatesRollbackRequested extends UpdatesEvent {
  const UpdatesRollbackRequested();
}

class UpdatesRestartRequested extends UpdatesEvent {
  const UpdatesRestartRequested();
}

class UpdatesState extends Equatable {
  final bool loaded;

  /// Null without an update service.
  final Updates? updates;

  /// The last action's failure, shown once.
  final UpdateError? error;
  final String errorMessage;

  const UpdatesState({
    this.loaded = false,
    this.updates,
    this.error,
    this.errorMessage = '',
  });

  bool get available => loaded && updates != null;

  UpdatesState copyWith({
    bool? loaded,
    Updates? updates,
    UpdateError? error,
    String errorMessage = '',
  }) => UpdatesState(
    loaded: loaded ?? this.loaded,
    updates: updates ?? this.updates,
    error: error,
    errorMessage: errorMessage,
  );

  @override
  List<Object?> get props => [loaded, updates, error, errorMessage];
}

class UpdatesBloc extends Bloc<UpdatesEvent, UpdatesState> {
  final UpdatesRepository _repository;

  UpdatesBloc(this._repository) : super(const UpdatesState()) {
    on<UpdatesStarted>(_onStarted);
    on<UpdatesCheckRequested>((e, emit) => _act(emit, _repository.check));
    on<UpdatesInstallRequested>((e, emit) => _act(emit, _repository.update));
    on<UpdatesCancelRequested>((e, emit) => _act(emit, _repository.cancel));
    on<UpdatesChannelSelected>(
      (e, emit) => _act(emit, () => _repository.setChannel(e.tag)),
    );
    on<UpdatesRollbackRequested>((e, emit) => _act(emit, _repository.rollback));
    on<UpdatesRestartRequested>((e, emit) => _act(emit, _repository.restart));
  }

  Future<void> _onStarted(
    UpdatesStarted event,
    Emitter<UpdatesState> emit,
  ) async {
    final updates = await _repository.read();
    emit(UpdatesState(loaded: true, updates: updates));
    if (updates == null) return;
    await emit.onEach<void>(
      _repository.changes(),
      onData: (_) async {
        // Await before reading state, which may change meanwhile.
        final updates = await _repository.read();
        if (updates != null) emit(state.copyWith(updates: updates));
      },
      onError: (e, stack) =>
          AppLogger.e("UpdatesBloc: changes", error: e, stack: stack),
    );
  }

  Future<void> _act(
    Emitter<UpdatesState> emit,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on UpdateException catch (e) {
      emit(state.copyWith(error: e.error, errorMessage: e.message));
    }
    final updates = await _repository.read();
    if (updates != null) emit(state.copyWith(updates: updates));
  }
}
