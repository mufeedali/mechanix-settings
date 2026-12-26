/// Why a lock screen PIN change failed.
sealed class LockScreenException implements Exception {
  final String message;

  const LockScreenException(this.message);

  @override
  String toString() => message;
}

/// mxpind isn't there to ask (`org.mechanix.Pin1`).
class PinUnavailableException extends LockScreenException {
  const PinUnavailableException([
    super.message = 'The lock screen PIN service is not available.',
  ]);
}

/// The user didn't confirm with their password (polkit refused or was dismissed).
class PinNotAuthorizedException extends LockScreenException {
  const PinNotAuthorizedException([
    super.message = 'Not authorized to change the PIN.',
  ]);
}

/// The PIN isn't 4 or 6 digits.
class InvalidPinException extends LockScreenException {
  const InvalidPinException([super.message = 'A PIN is 4 or 6 digits.']);
}

class PinChangeException extends LockScreenException {
  const PinChangeException([super.message = 'Failed to change the PIN.']);
}

class LockScreenSettingException extends LockScreenException {
  const LockScreenSettingException([
    super.message = 'Failed to update the lock screen setting.',
  ]);
}
