import 'location_fix.dart';

/// Whether a tap on the map has to report the point itself.
///
/// The pin is the camera centre, so a tap that resolves to the centre the map is
/// already on moves nothing: no camera change, no position change, and the
/// confirm button would stay disarmed. The first tap a customer makes is on the
/// pin, so that case has to report the point directly. A tap that moves the
/// camera reports the same point through the position change instead, and this
/// rule keeps the two from reporting twice.
bool tapReportsPoint(LocationFix target, LocationFix? reported) =>
    target != reported;
