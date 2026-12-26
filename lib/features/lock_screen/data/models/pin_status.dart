import 'package:equatable/equatable.dart';

/// The user's lock screen PIN, as mxpind's `Status` reports it.
class PinStatus extends Equatable {
  /// The PIN's length; 0 when none is set.
  final int digits;

  /// Wrong tries left before one starts a wait.
  final int attemptsLeft;

  /// What is left of a running wait.
  final Duration wait;

  const PinStatus({
    required this.digits,
    this.attemptsLeft = 3,
    this.wait = Duration.zero,
  });

  static const none = PinStatus(digits: 0);

  bool get isSet => digits != 0;

  /// The lengths mxpin takes.
  static const lengths = [4, 6];

  static bool isValid(String pin) =>
      lengths.contains(pin.length) && RegExp(r'^[0-9]+$').hasMatch(pin);

  @override
  List<Object?> get props => [digits, attemptsLeft, wait];
}
