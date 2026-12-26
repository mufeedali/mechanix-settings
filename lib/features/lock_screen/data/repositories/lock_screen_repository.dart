import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';

abstract class LockScreenRepository {
  /// The user's PIN; throws a LockScreenException when it can't be asked.
  Future<PinStatus> getPinStatus();

  /// Sets (or changes) the PIN, after polkit asks for the user's password.
  Future<void> setPin(String pin);

  /// Removes the PIN, so the lock screen asks for the password.
  Future<void> removePin();

  /// Fires when a PIN is set or removed, here or elsewhere.
  Stream<void> pinChanges();

  /// Whether the lock screen checks the PIN once its last digit is typed.
  Future<bool> getAutoSubmit();
  Future<void> setAutoSubmit(bool enabled);
  Stream<bool> autoSubmitChanges();

  Future<void> close();
}
