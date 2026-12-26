import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';

enum LockScreenStatus { loading, ready, unavailable }

enum LockScreenError {
  /// The password prompt was dismissed or refused.
  notAuthorized,
  invalidPin,
  pinChangeFailed,
  settingFailed,
}

class LockScreenState extends Equatable {
  final LockScreenStatus status;
  final PinStatus pin;
  final bool autoSubmit;

  /// A PIN change is waiting on the password prompt or mxpin.
  final bool busy;

  /// The last action's failure, shown once.
  final LockScreenError? error;

  const LockScreenState({
    this.status = LockScreenStatus.loading,
    this.pin = PinStatus.none,
    this.autoSubmit = false,
    this.busy = false,
    this.error,
  });

  LockScreenState copyWith({
    LockScreenStatus? status,
    PinStatus? pin,
    bool? autoSubmit,
    bool? busy,
    LockScreenError? error,
  }) => LockScreenState(
    status: status ?? this.status,
    pin: pin ?? this.pin,
    autoSubmit: autoSubmit ?? this.autoSubmit,
    busy: busy ?? this.busy,
    error: error,
  );

  @override
  List<Object?> get props => [status, pin, autoSubmit, busy, error];
}
