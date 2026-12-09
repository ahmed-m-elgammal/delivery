/// What an order screen can open: the dialler, and the device's maps app.
///
/// One object rather than two parameters, because a build either has a launcher
/// or it does not: a side that is null hides that control, so no button is
/// drawn that opens nothing.
class RiderOrderLinks {
  const RiderOrderLinks({this.call, this.open});

  /// Dials a phone number.
  final void Function(String phone)? call;

  /// Opens a link in the device's maps app.
  final void Function(Uri link)? open;
}
