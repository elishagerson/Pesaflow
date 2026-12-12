/// Whether the app-lock overlay may cover the current frame.
///
/// The splash always wins the first frame: even with the lock enabled and no
/// authenticated session yet, the overlay stays hidden until the splash has
/// handed off.
bool shouldShowLockOverlay({
  required bool splashDismissed,
  required bool lockEnabled,
  required bool authenticated,
}) => splashDismissed && lockEnabled && !authenticated;
