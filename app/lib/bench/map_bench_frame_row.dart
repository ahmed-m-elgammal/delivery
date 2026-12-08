/// One frame, with both of the times that matter.

class FrameRow {
  const FrameRow({
    required this.startUs,
    required this.buildUs,
    required this.rasterUs,
    required this.spanUs,
    required this.atMs,
  });

  final int startUs;
  final int buildUs;
  final int rasterUs;
  final int spanUs;

  /// When this frame was recorded, on the bench's clock. A paint probe blocks
  /// the raster thread for up to two seconds on software GL, so a frame whose
  /// time falls inside a probe is a frame that waited on the bench and is not a
  /// clean measurement of the app.
  final int atMs;
}
