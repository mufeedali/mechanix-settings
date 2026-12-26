import 'package:equatable/equatable.dart';

sealed class LockScreenEvent extends Equatable {
  const LockScreenEvent();

  @override
  List<Object?> get props => [];
}

/// Load the PIN and settings, then follow changes made elsewhere.
class LockScreenStarted extends LockScreenEvent {
  const LockScreenStarted();
}

/// Set or change the PIN to [pin].
class PinSetRequested extends LockScreenEvent {
  final String pin;
  const PinSetRequested(this.pin);

  @override
  List<Object?> get props => [pin];
}

class PinRemoveRequested extends LockScreenEvent {
  const PinRemoveRequested();
}

class AutoSubmitToggled extends LockScreenEvent {
  final bool enabled;
  const AutoSubmitToggled(this.enabled);

  @override
  List<Object?> get props => [enabled];
}
