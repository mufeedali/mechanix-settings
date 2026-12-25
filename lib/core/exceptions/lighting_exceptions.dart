abstract class LightingException implements Exception {
  final String message;

  const LightingException(this.message);

  @override
  String toString() => message;
}

class LightingLoadException extends LightingException {
  const LightingLoadException([
    super.message = 'Failed to read the lighting settings.',
  ]);
}

class LightingUpdateException extends LightingException {
  const LightingUpdateException([
    super.message = 'Failed to update the lighting.',
  ]);
}

class LightingNotAllowedException extends LightingException {
  const LightingNotAllowedException([
    super.message = 'Not allowed to change the lighting.',
  ]);
}
