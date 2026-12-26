import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/developer/data/repositories/developer_repository.dart';

sealed class DeveloperEvent extends Equatable {
  const DeveloperEvent();

  @override
  List<Object?> get props => [];
}

class DeveloperStarted extends DeveloperEvent {
  const DeveloperStarted();
}

class UsbModeSelected extends DeveloperEvent {
  final String mode;
  const UsbModeSelected(this.mode);

  @override
  List<Object?> get props => [mode];
}

class SshToggled extends DeveloperEvent {
  final bool on;
  const SshToggled(this.on);

  @override
  List<Object?> get props => [on];
}

class DeveloperState extends Equatable {
  final bool loaded;

  /// Null without usb_moded.
  final List<String>? usbModes;
  final String? usbMode;
  final bool sshAvailable;
  final bool sshEnabled;

  /// An SSH change is waiting on the password prompt.
  final bool sshBusy;
  final DeveloperError? error;

  const DeveloperState({
    this.loaded = false,
    this.usbModes,
    this.usbMode,
    this.sshAvailable = false,
    this.sshEnabled = false,
    this.sshBusy = false,
    this.error,
  });

  DeveloperState copyWith({
    bool? loaded,
    List<String>? usbModes,
    String? usbMode,
    bool? sshAvailable,
    bool? sshEnabled,
    bool? sshBusy,
    DeveloperError? error,
  }) => DeveloperState(
    loaded: loaded ?? this.loaded,
    usbModes: usbModes ?? this.usbModes,
    usbMode: usbMode ?? this.usbMode,
    sshAvailable: sshAvailable ?? this.sshAvailable,
    sshEnabled: sshEnabled ?? this.sshEnabled,
    sshBusy: sshBusy ?? this.sshBusy,
    error: error,
  );

  @override
  List<Object?> get props => [
    loaded,
    usbModes,
    usbMode,
    sshAvailable,
    sshEnabled,
    sshBusy,
    error,
  ];
}

class DeveloperBloc extends Bloc<DeveloperEvent, DeveloperState> {
  final DeveloperRepository _repository;

  DeveloperBloc(this._repository) : super(const DeveloperState()) {
    on<DeveloperStarted>(_onStarted);
    on<UsbModeSelected>(_onUsbMode);
    on<SshToggled>(_onSsh);
  }

  Future<void> _onStarted(
    DeveloperStarted event,
    Emitter<DeveloperState> emit,
  ) async {
    final modes = await _repository.usbModes();
    final sshAvailable = await _repository.sshAvailable();
    String? mode;
    bool ssh = false;
    try {
      if (modes != null) mode = await _repository.usbMode();
      if (sshAvailable) ssh = await _repository.sshEnabled();
    } on DeveloperException catch (e) {
      AppLogger.e("DeveloperBloc: reading state: ${e.error}");
    }
    emit(
      state.copyWith(
        loaded: true,
        usbModes: modes,
        usbMode: mode,
        sshAvailable: sshAvailable,
        sshEnabled: ssh,
      ),
    );
    if (modes == null) return;
    await emit.onEach<void>(
      _repository.usbChanges(),
      onData: (_) async {
        try {
          final mode = await _repository.usbMode();
          emit(state.copyWith(usbMode: mode));
        } on DeveloperException {
          // Keep what is shown; the next event retries.
        }
      },
      onError: (e, stack) =>
          AppLogger.e("DeveloperBloc: USB events", error: e, stack: stack),
    );
  }

  Future<void> _onUsbMode(
    UsbModeSelected event,
    Emitter<DeveloperState> emit,
  ) async {
    final before = state.usbMode;
    emit(state.copyWith(usbMode: event.mode));
    try {
      await _repository.setUsbMode(event.mode);
    } on DeveloperException catch (e) {
      emit(state.copyWith(usbMode: before, error: e.error));
    }
  }

  Future<void> _onSsh(SshToggled event, Emitter<DeveloperState> emit) async {
    emit(state.copyWith(sshBusy: true));
    try {
      await _repository.setSshEnabled(event.on);
      emit(state.copyWith(sshBusy: false, sshEnabled: event.on));
    } on DeveloperException catch (e) {
      emit(state.copyWith(sshBusy: false, error: e.error));
    }
  }
}
