/// Pure auto-lock decision extracted from the app widget (PRD Phase 3).
class AppSessionCoordinator {
  const AppSessionCoordinator();
  bool shouldLock({
    required bool lockEnabled,
    required bool hasPin,
    required bool alreadyLocked,
    required DateTime? backgroundedAt,
    required DateTime now,
    required int autoLockMinutes,
  }) {
    if (!lockEnabled || !hasPin || alreadyLocked) return false;
    final away = backgroundedAt == null
        ? Duration.zero
        : now.difference(backgroundedAt);
    return away.inMinutes >= autoLockMinutes;
  }
}
