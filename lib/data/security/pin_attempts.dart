/// Escalating delay after repeated wrong PIN entries (review item 3-5).
///
/// The first [freeAttempts] failures are immediate so a typing slip is
/// not punished. From the fifth failure the wait doubles each time,
/// capped at [maxDelay], which makes guessing a 6-digit PIN through the
/// lock screen impractical without permanently locking the owner out.
class PinAttemptPolicy {
  PinAttemptPolicy._();

  static const int freeAttempts = 4;
  static const Duration firstDelay = Duration(seconds: 30);
  static const Duration maxDelay = Duration(minutes: 5);

  /// Wait imposed after [failedAttempts] consecutive failures.
  static Duration delayAfterFailures(int failedAttempts) {
    if (failedAttempts <= freeAttempts) return Duration.zero;
    final doublings = failedAttempts - freeAttempts - 1;
    // Cap the shift before computing so a huge counter cannot overflow.
    if (doublings >= 4) return maxDelay;
    final delay = firstDelay * (1 << doublings);
    return delay > maxDelay ? maxDelay : delay;
  }

  /// A new or changed PIN must be at least 6 digits. Existing shorter
  /// PINs keep working until the owner changes them; verification never
  /// applies this rule, so nobody is locked out by the upgrade.
  static bool isAcceptableNewPin(String pin) =>
      RegExp(r'^\d{6,}$').hasMatch(pin);
}
