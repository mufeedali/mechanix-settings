class SetControllerTargetException implements Exception {
  const SetControllerTargetException();

  @override
  String toString() => 'Failed to change the controller type.';
}
