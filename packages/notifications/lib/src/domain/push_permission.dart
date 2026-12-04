/// Where the phone's notification permission stands.
enum PushPermission {
  /// The customer was never asked, so asking can still show the system prompt.
  notAsked,
  granted,

  /// Refused (or switched off in system settings): asking again shows nothing.
  denied,
}
