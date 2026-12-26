import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/exceptions/lighting_exceptions.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/repositories/lighting_repository.dart';
import 'lighting_event.dart';
import 'lighting_state.dart';

class LightingBloc extends Bloc<LightingEvent, LightingState> {
  final LightingRepository _repository;
  StreamSubscription<void>? _changes;

  /// Updates sent but not yet answered. Change signals that arrive meanwhile are our own
  /// echoes and would drag the controls back mid-gesture, so the refresh waits for the last.
  int _inFlight = 0;

  LightingBloc(this._repository) : super(const LightingState()) {
    on<LightingStarted>(_onStarted);
    on<LightingRefreshed>(_onRefreshed);
    on<LightingEnabledChanged>(
      (e, emit) => _update(
        emit,
        state.settings.copyWith(enabled: e.enabled),
        () => _repository.setEnabled(e.enabled),
      ),
    );
    on<LightingLinkedChanged>(
      (e, emit) => _update(
        emit,
        _linked(state.settings, e.linked),
        () => _repository.setLinked(e.linked),
      ),
    );
    on<LightingFollowDisplayChanged>(
      (e, emit) => _update(
        emit,
        state.settings.copyWith(followDisplay: e.follow),
        () => _repository.setFollowDisplay(e.follow),
      ),
    );
    on<LightingEffectChanged>(_onEffectChanged);
    on<LightingBrightnessChanged>(_onBrightnessChanged);
  }

  Future<void> _onStarted(
    LightingStarted event,
    Emitter<LightingState> emit,
  ) async {
    if (!await _repository.isAvailable()) {
      emit(state.copyWith(status: LightingStatus.unavailable));
      return;
    }
    emit(state.copyWith(status: LightingStatus.loading));
    await _changes?.cancel();
    _changes = _repository.changes.listen((_) {
      if (_inFlight == 0) add(const LightingRefreshed());
    });
    await _load(emit);
  }

  Future<void> _onRefreshed(
    LightingRefreshed event,
    Emitter<LightingState> emit,
  ) => _load(emit);

  Future<void> _load(Emitter<LightingState> emit) async {
    try {
      final settings = await _repository.load();
      emit(
        state.copyWith(
          status: settings.available
              ? LightingStatus.loaded
              : LightingStatus.unavailable,
          settings: settings,
        ),
      );
    } on LightingException catch (e, stack) {
      AppLogger.e('LightingBloc: load failed', error: e, stack: stack);
      emit(
        state.copyWith(
          status: LightingStatus.error,
          error: LightingError.loadFailed,
        ),
      );
    }
  }

  Future<void> _onEffectChanged(
    LightingEffectChanged event,
    Emitter<LightingState> emit,
  ) {
    if (!state.settings.zones.any((z) => z.id == event.zone)) {
      return Future.value();
    }
    return _update(
      emit,
      state.settings.withZone(event.zone, effect: event.effect),
      () => _repository.setEffect(event.zone, event.effect),
    );
  }

  Future<void> _onBrightnessChanged(
    LightingBrightnessChanged event,
    Emitter<LightingState> emit,
  ) {
    if (!state.settings.zones.any((z) => z.id == event.zone)) {
      return Future.value();
    }
    final brightness = event.brightness.clamp(0, 255);
    return _update(
      emit,
      state.settings.withZone(event.zone, brightness: brightness),
      () => _repository.setBrightness(event.zone, brightness),
    );
  }

  /// Shows the change at once, sends it, and puts the service's view back if it failed.
  Future<void> _update(
    Emitter<LightingState> emit,
    LightingSettings optimistic,
    Future<void> Function() send,
  ) async {
    emit(state.copyWith(settings: optimistic));
    _inFlight++;
    LightingError? error;
    try {
      await send();
    } on LightingNotAllowedException {
      error = LightingError.notAllowed;
    } on LightingException catch (e, stack) {
      AppLogger.e('LightingBloc: update failed', error: e, stack: stack);
      error = LightingError.updateFailed;
    } finally {
      _inFlight--;
    }
    if (error != null) {
      emit(state.copyWith(status: LightingStatus.error, error: error));
    }
    if (_inFlight == 0) await _load(emit);
  }

  /// Linking makes every zone take the first zone's settings (as the service does).
  static LightingSettings _linked(LightingSettings settings, bool linked) {
    if (!linked || settings.zones.isEmpty) {
      return settings.copyWith(linked: linked);
    }
    final first = settings.zones.first;
    return settings.copyWith(
      linked: true,
      zones: [
        for (final zone in settings.zones)
          zone.copyWith(effect: first.effect, brightness: first.brightness),
      ],
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
