// One frame, with both of the times that matter.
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

({int p50, int p95, int worst, int n}) percentiles(List<int> values) {
  if (values.isEmpty) return (p50: 0, p95: 0, worst: 0, n: 0);
  final sorted = <int>[...values]..sort();
  int at(double p) => sorted[((sorted.length - 1) * p).round()];
  return (p50: at(0.5), p95: at(0.95), worst: sorted.last, n: sorted.length);
}

double? rounded(double? value) =>
    value == null ? null : double.parse(value.toStringAsFixed(3));

Map<String, Object?> stats(List<int> values) {
  final p = percentiles(values);
  return <String, Object?>{
    'n': p.n,
    'p50_us': p.p50,
    'p95_us': p.p95,
    'worst_us': p.worst,
  };
}

