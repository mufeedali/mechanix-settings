import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/vpn/data/vpn.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_repository.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_service.dart';

sealed class VpnEvent extends Equatable {
  const VpnEvent();

  @override
  List<Object?> get props => [];
}

class VpnStarted extends VpnEvent {
  const VpnStarted();
}

class VpnToggled extends VpnEvent {
  final VpnProfile profile;
  final bool on;
  const VpnToggled(this.profile, this.on);

  @override
  List<Object?> get props => [profile, on];
}

class VpnImportRequested extends VpnEvent {
  /// The file chooser's title and button.
  final String title;
  final String acceptLabel;
  const VpnImportRequested({required this.title, required this.acceptLabel});

  @override
  List<Object?> get props => [title, acceptLabel];
}

class VpnRemoveRequested extends VpnEvent {
  final VpnProfile profile;
  const VpnRemoveRequested(this.profile);

  @override
  List<Object?> get props => [profile];
}

class VpnBlocState extends Equatable {
  final bool loaded;

  /// Null without NetworkManager.
  final List<VpnProfile>? profiles;

  /// Counts notices, so each one shows once.
  final int notice;
  final VpnError? error;
  final String errorMessage;
  final int? errorLine;

  /// The profile just imported.
  final String imported;

  const VpnBlocState({
    this.loaded = false,
    this.profiles,
    this.notice = 0,
    this.error,
    this.errorMessage = '',
    this.errorLine,
    this.imported = '',
  });

  VpnBlocState withProfiles(List<VpnProfile>? profiles) => VpnBlocState(
    loaded: true,
    profiles: profiles ?? this.profiles,
    notice: notice,
    error: error,
    errorMessage: errorMessage,
    errorLine: errorLine,
    imported: imported,
  );

  VpnBlocState withError(VpnException e) => VpnBlocState(
    loaded: loaded,
    profiles: profiles,
    notice: notice + 1,
    error: e.error,
    errorMessage: e.message,
    errorLine: e.line,
  );

  VpnBlocState withImported(String name) => VpnBlocState(
    loaded: loaded,
    profiles: profiles,
    notice: notice + 1,
    imported: name,
  );

  @override
  List<Object?> get props => [
    loaded,
    profiles,
    notice,
    error,
    errorMessage,
    errorLine,
    imported,
  ];
}

class VpnBloc extends Bloc<VpnEvent, VpnBlocState> {
  final VpnRepository _repository;

  VpnBloc(this._repository) : super(const VpnBlocState()) {
    on<VpnStarted>(_onStarted);
    on<VpnToggled>(
      (e, emit) => _act(emit, () => _repository.setOn(e.profile, e.on)),
    );
    on<VpnImportRequested>(_onImport);
    on<VpnRemoveRequested>(
      (e, emit) => _act(emit, () => _repository.remove(e.profile)),
    );
  }

  Future<void> _onStarted(VpnStarted event, Emitter<VpnBlocState> emit) async {
    final profiles = await _repository.read();
    emit(VpnBlocState(loaded: true, profiles: profiles));
    if (profiles == null) return;
    await emit.onEach<void>(
      _repository.changes(),
      onData: (_) async {
        // Await before reading state, which may change meanwhile.
        final profiles = await _repository.read();
        emit(state.withProfiles(profiles));
      },
      onError: (e, stack) =>
          AppLogger.e("VpnBloc: changes", error: e, stack: stack),
    );
  }

  Future<void> _onImport(
    VpnImportRequested event,
    Emitter<VpnBlocState> emit,
  ) async {
    try {
      final file = await _repository.pickFile(
        title: event.title,
        acceptLabel: event.acceptLabel,
      );
      if (file == null) return;
      final name = await _repository.import(file);
      emit(state.withImported(name));
    } on VpnException catch (e) {
      emit(state.withError(e));
    }
    emit(state.withProfiles(await _repository.read()));
  }

  Future<void> _act(
    Emitter<VpnBlocState> emit,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on VpnException catch (e) {
      emit(state.withError(e));
    }
    emit(state.withProfiles(await _repository.read()));
  }
}
