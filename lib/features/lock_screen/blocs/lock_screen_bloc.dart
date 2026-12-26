import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/exceptions/lock_screen_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/lock_screen/data/repositories/lock_screen_repository.dart';
import 'lock_screen_event.dart';
import 'lock_screen_state.dart';

class LockScreenBloc extends Bloc<LockScreenEvent, LockScreenState> {
  final LockScreenRepository _repository;

  LockScreenBloc(this._repository) : super(const LockScreenState()) {
    on<LockScreenStarted>(_onStarted);
    on<PinSetRequested>(_onSet);
    on<PinRemoveRequested>(_onRemove);
    on<AutoSubmitToggled>(_onAutoSubmit);
  }

  Future<void> _onStarted(
    LockScreenStarted event,
    Emitter<LockScreenState> emit,
  ) async {
    try {
      final pin = await _repository.getPinStatus();
      final autoSubmit = await _repository.getAutoSubmit();
      emit(
        state.copyWith(
          status: LockScreenStatus.ready,
          pin: pin,
          autoSubmit: autoSubmit,
        ),
      );
    } on LockScreenException catch (e) {
      AppLogger.e("LockScreenBloc: no PIN service: $e");
      emit(state.copyWith(status: LockScreenStatus.unavailable));
      return;
    }
    await Future.wait([
      emit.onEach<void>(
        _repository.pinChanges(),
        onData: (_) async {
          try {
            // Await before reading state, which may change meanwhile.
            final pin = await _repository.getPinStatus();
            emit(state.copyWith(pin: pin));
          } on LockScreenException catch (e) {
            AppLogger.e("LockScreenBloc: reloading the PIN: $e");
          }
        },
        onError: (e, stack) =>
            AppLogger.e("LockScreenBloc: PIN changes", error: e, stack: stack),
      ),
      emit.onEach<bool>(
        _repository.autoSubmitChanges(),
        onData: (value) => emit(state.copyWith(autoSubmit: value)),
        onError: (e, stack) => AppLogger.e(
          "LockScreenBloc: lock screen settings",
          error: e,
          stack: stack,
        ),
      ),
    ]);
  }

  Future<void> _change(
    Emitter<LockScreenState> emit,
    Future<void> Function() action,
  ) async {
    emit(state.copyWith(busy: true));
    try {
      await action();
      final pin = await _repository.getPinStatus();
      emit(state.copyWith(busy: false, pin: pin));
    } on LockScreenException catch (e) {
      emit(state.copyWith(busy: false, error: _errorFor(e)));
    }
  }

  static LockScreenError _errorFor(LockScreenException e) => switch (e) {
    PinNotAuthorizedException() => LockScreenError.notAuthorized,
    InvalidPinException() => LockScreenError.invalidPin,
    LockScreenSettingException() => LockScreenError.settingFailed,
    _ => LockScreenError.pinChangeFailed,
  };

  Future<void> _onSet(PinSetRequested event, Emitter<LockScreenState> emit) =>
      _change(emit, () => _repository.setPin(event.pin));

  Future<void> _onRemove(
    PinRemoveRequested event,
    Emitter<LockScreenState> emit,
  ) => _change(emit, _repository.removePin);

  Future<void> _onAutoSubmit(
    AutoSubmitToggled event,
    Emitter<LockScreenState> emit,
  ) async {
    final previous = state.autoSubmit;
    emit(state.copyWith(autoSubmit: event.enabled));
    try {
      await _repository.setAutoSubmit(event.enabled);
    } on LockScreenException {
      emit(
        state.copyWith(
          autoSubmit: previous,
          error: LockScreenError.settingFailed,
        ),
      );
    }
  }
}
