/// A performance setting SteamOS Manager refused or couldn't apply.
class SetPerformanceException implements Exception {
  /// What was being set, for the log.
  final String what;

  const SetPerformanceException(this.what);

  @override
  String toString() => 'Failed to set the $what.';
}
