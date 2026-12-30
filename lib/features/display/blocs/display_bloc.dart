import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/exceptions/display_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/display/data/models/display_change.dart';
import 'package:mechanix_settings/features/display/data/models/display_enums.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository.dart';
import 'display_event.dart';
import 'display_state.dart';

class DisplayBloc extends Bloc<DisplayEvent, DisplayState> {
  final DisplayRepository _displayRepository;

  DisplayBloc(this._displayRepository) : super(const DisplayState()) {
    on<DisplayInit>(_onInit);
    on<LoadDisplaySettings>(_onLoadDisplaySettings);
    on<SetBrightness>(_onSetBrightness);
    on<SetAutoBrightness>(_onSetAutoBrightness);
    on<SetScreenTimeout>(_onSetScreenTimeout);
    on<SetSmoothMotion>(_onSetSmoothMotion);
  }

  Future<void> _onInit(DisplayInit event, Emitter<DisplayState> emit) async {
    emit(state.copyWith(status: DisplayStatus.loading));
    try {
      await _displayRepository.init();
      add(const LoadDisplaySettings());

      // Follow changes and write failures made elsewhere until the bloc closes.
      await Future.wait([
        emit.onEach<DisplayChange>(
          _displayRepository.changes(),
          onData: (change) {
            switch (change) {
              case BrightnessChange(:final value):
                emit(state.copyWith(brightness: value));
              case AutoBrightnessChange(:final value):
                emit(state.copyWith(isAutoBrightness: value));
              case AutoBrightnessAvailableChange(:final value):
                emit(state.copyWith(isAutoBrightnessAvailable: value));
              case ScreenTimeoutChange(:final value):
                emit(state.copyWith(screenTimeout: value));
              case SmoothMotionChange(:final value):
                emit(state.copyWith(isSmoothMotion: value));
            }
          },
          onError: (e, stack) => AppLogger.e(
            "DisplayBloc: Error watching display settings",
            error: e,
            stack: stack,
          ),
        ),
        emit.onEach<ScreenTimeoutChange>(
          _displayRepository.watchWriteFailed(),
          onData: (current) {
            AppLogger.e("DisplayBloc: Screen timeout write failed");
            emit(
              state.copyWith(
                status: DisplayStatus.error,
                error: DisplayError.setScreenTimeoutFailed,
                screenTimeout: current.value,
              ),
            );
          },
          onError: (e, stack) => AppLogger.e(
            "DisplayBloc: Error watching write failures",
            error: e,
            stack: stack,
          ),
        ),
      ]);
    } on DisplayInitializationException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error during initialization",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.initializationFailed,
        ),
      );
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error during initialization",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.unknown,
        ),
      );
    }
  }

  Future<void> _onLoadDisplaySettings(
    LoadDisplaySettings event,
    Emitter<DisplayState> emit,
  ) async {
    emit(state.copyWith(status: DisplayStatus.loading, error: null));

    DisplayError? loadError;
    double? brightness;
    bool? autoBrightness;
    final autoBrightnessAvailable = await _displayRepository
        .getAutoBrightnessAvailable();
    final smoothMotionAvailable = await _displayRepository
        .getSmoothMotionAvailable();
    final smoothMotion = await _displayRepository.getSmoothMotion();
    int? screenTimeout;

    // Brightness
    try {
      brightness = await _displayRepository.getBrightness();
    } on GetBrightnessException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error getting brightness",
        error: e,
        stack: stack,
      );
      loadError ??= DisplayError.getBrightnessFailed;
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error getting brightness",
        error: e,
        stack: stack,
      );
      loadError ??= DisplayError.unknown;
    }

    // Auto brightness
    try {
      autoBrightness = await _displayRepository.getAutoBrightness();
    } on GetAutoBrightnessException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error getting auto brightness",
        error: e,
        stack: stack,
      );
      loadError ??= DisplayError.getAutoBrightnessFailed;
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error getting auto brightness",
        error: e,
        stack: stack,
      );
      loadError ??= DisplayError.unknown;
    }

    // Screen timeout
    try {
      screenTimeout = await _displayRepository.getScreenTimeout();
    } on GetScreenTimeoutException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error getting screen timeout",
        error: e,
        stack: stack,
      );
      loadError ??= DisplayError.getScreenTimeoutFailed;
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error getting screen timeout",
        error: e,
        stack: stack,
      );
      loadError ??= DisplayError.unknown;
    }

    emit(
      state.copyWith(
        brightness: brightness,
        isAutoBrightness: autoBrightness,
        isAutoBrightnessAvailable: autoBrightnessAvailable,
        isSmoothMotionAvailable: smoothMotionAvailable,
        isSmoothMotion: smoothMotion,
        screenTimeout: screenTimeout,
        status: loadError == null ? DisplayStatus.loaded : DisplayStatus.error,
        error: loadError,
      ),
    );
  }

  Future<void> _onSetBrightness(
    SetBrightness event,
    Emitter<DisplayState> emit,
  ) async {
    try {
      await _displayRepository.setBrightness(event.brightness);
      emit(state.copyWith(brightness: event.brightness, error: null));
    } on SetBrightnessException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error setting brightness",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.setBrightnessFailed,
        ),
      );
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error setting brightness",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.unknown,
        ),
      );
    }
  }

  Future<void> _onSetAutoBrightness(
    SetAutoBrightness event,
    Emitter<DisplayState> emit,
  ) async {
    try {
      await _displayRepository.setAutoBrightness(event.enabled);
      emit(state.copyWith(isAutoBrightness: event.enabled, error: null));
    } on SetAutoBrightnessException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error setting auto brightness",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.setAutoBrightnessFailed,
        ),
      );
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error setting auto brightness",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.unknown,
        ),
      );
    }
  }

  Future<void> _onSetSmoothMotion(
    SetSmoothMotion event,
    Emitter<DisplayState> emit,
  ) async {
    final before = state.isSmoothMotion;
    emit(state.copyWith(isSmoothMotion: event.on));
    try {
      await _displayRepository.setSmoothMotion(event.on);
    } on SetSmoothMotionException {
      emit(
        state.copyWith(
          isSmoothMotion: before,
          status: DisplayStatus.error,
          error: DisplayError.setSmoothMotionFailed,
        ),
      );
    }
  }

  Future<void> _onSetScreenTimeout(
    SetScreenTimeout event,
    Emitter<DisplayState> emit,
  ) async {
    try {
      await _displayRepository.setScreenTimeout(event.timeoutSeconds);
      emit(state.copyWith(screenTimeout: event.timeoutSeconds, error: null));
    } on SetScreenTimeoutException catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Error setting screen timeout",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.setScreenTimeoutFailed,
        ),
      );
    } catch (e, stack) {
      AppLogger.e(
        "DisplayBloc: Unexpected error setting screen timeout",
        error: e,
        stack: stack,
      );
      emit(
        state.copyWith(
          status: DisplayStatus.error,
          error: DisplayError.unknown,
        ),
      );
    }
  }
}
