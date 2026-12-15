import 'rider_order.dart';

/// What the server answered when a rider reported a position (0176).
///
/// A refused fix is an answer, not an exception: the rider tapped Offline, or
/// the fix arrived under a bridge, and neither is a failure worth a banner. The
/// exceptions are kept for the two things that mean the loop should stop for
/// good: not signed in, not an approved rider.
class RiderLocationReport {
  const RiderLocationReport({
    required this.stored,
    this.reason,
    this.intervalS,
    this.maxAccuracyM,
  });

  factory RiderLocationReport.fromJson(Map<String, dynamic> json) =>
      RiderLocationReport(
        stored: json['stored'] == true,
        reason: _reasonOf(json['reason']),
        intervalS: (json['interval_s'] as num?)?.toInt(),
        maxAccuracyM: (json['max_accuracy_m'] as num?)?.toDouble(),
      );

  /// True when the row was written. False always comes with a [reason].
  final bool stored;

  /// Why it was not written, or null when it was.
  final RiderLocationReason? reason;

  /// The cadence the server wants, in seconds, already clamped to the bounds
  /// the admin screen enforces. Null when no interval is configured.
  final int? intervalS;

  /// The worst accuracy, in metres, the server will store. The app skips a fix
  /// worse than this without a round trip.
  final double? maxAccuracyM;

  static RiderLocationReason? _reasonOf(Object? raw) => switch (raw) {
        null => null,
        'offline' => RiderLocationReason.offline,
        'not_configured' => RiderLocationReason.notConfigured,
        'bad_point' => RiderLocationReason.badPoint,
        'poor_accuracy' => RiderLocationReason.poorAccuracy,
        'stale' => RiderLocationReason.stale,
        // a code this build does not know: the loop keeps going, and learns
        // nothing from it, which is the safe direction
        _ => RiderLocationReason.unknown,
      };
}

/// The reasons the server gives for not storing a position.
enum RiderLocationReason {
  /// The rider is not online. The last position stays where it was.
  offline,

  /// `rider_location_interval_s` has no value yet, so there is no cadence to
  /// send at. Nothing is written and nothing is guessed.
  notConfigured,

  /// The coordinates are out of range, or the (0, 0) a phone reports before it
  /// has a fix.
  badPoint,

  /// The fix was worse than the accuracy the server stores.
  poorAccuracy,

  /// The fix was taken too long ago to be a position.
  stale,

  /// A code this build does not know.
  unknown,
}

/// Where a rider's position goes.
abstract interface class RiderLocationRepository {
  /// Reports one position. Throws [NotARiderException] or
  /// [NotSignedInException] when the account may not report at all; a refused
  /// fix comes back as a [RiderLocationReport] with `stored: false`.
  Future<RiderLocationReport> report({
    required double latitude,
    required double longitude,
    double? accuracyM,
    DateTime? takenAt,
  });
}
