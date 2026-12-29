part of 'pin_map.dart';

/// The camera and the point it stands for: where the map is allowed to move,
/// what a tap means, and what the caller is told when either lands on ground
/// the archive does not hold.
///
/// A part rather than its own library because all of it is the one state's
/// own plumbing - the controller it owns, the point it last reported, the
/// archive's box - and splitting it into a collaborator would mean passing
/// five private members through a constructor to say the same thing.
extension _PinMapCamera on _PinMapState {
  void _moveTo(LocationFix point) {
    // a point the archive cannot draw is not a place to put the camera: the
    // notice is what the caller gets instead, and moving there would report
    // the nearest edge back as though the customer had chosen it
    if (!_ground.holds(point)) return;
    final zoom = _mapReady ? _controller.camera.zoom : _pinZoom;
    _controller.move(LatLng(point.latitude, point.longitude), zoom);
  }

  /// Puts the map back on [point] once the frame that builds it is done.
  ///
  /// `initialCenter` is read only when the controller has no camera yet, and
  /// this one outlived the canvas taken away while the point was outside the
  /// archive: without this the map would come back at the old place while the
  /// pin claimed the new one.
  void _afterMount(LocationFix point) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _mapReady) _moveTo(point);
    });
  }

  void _onMapReady() {
    _mapReady = true;
  }

  /// Tapping the map brings that point to the middle, which is where the pin is.
  ///
  /// The point is reported here rather than left to [onPositionChanged], because
  /// a tap that lands on the pin itself resolves to the centre the map is
  /// already on: the camera does not move, no position change fires, and the
  /// first tap a customer makes, on the pin, would do nothing at all. A real
  /// move reports the same point again, which the guard below swallows.
  void _onTap(TapPosition _, LatLng point) {
    if (!_mapReady) return;
    final target = LocationFix(
      latitude: point.latitude,
      longitude: point.longitude,
    );
    // A tap on ground the archive does not hold is refused, never moved to the
    // nearest edge: at this zoom the edge can be hundreds of metres from where
    // the customer tapped, and that difference is the delivery point, the
    // distance fee and the rider's route. The caller says so instead.
    if (!_ground.holds(target)) {
      widget.onOutsideTap?.call();
      return;
    }
    _moveTo(target);
    if (!tapReportsPoint(target, _reported)) return;
    _reported = target;
    widget.onPinChanged(target);
  }

}
