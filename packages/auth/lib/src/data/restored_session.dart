/// A sign-in kept from an earlier launch.
class RestoredSession {
  const RestoredSession({required this.isGuest});

  /// True for an anonymous (guest) backend user.
  final bool isGuest;
}
