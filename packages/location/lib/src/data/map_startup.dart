import 'map_tile_log.dart';

/// The two futures the picker waits on before it can draw a map at all.
///
/// Both already start in the picker; what this adds is a mark before and after
/// each one, on the bench's own clock, so the window that ends when the map
/// appears can be split into the terms it is made of instead of being reported
/// as one number. In production no mark is installed, so each call is one null
/// check and nothing else.
abstract final class MapStartup {
  /// Marks [name]-start, then [name]-done or [name]-failed around [future].
  ///
  /// The marks are not durations of its own: the bench stamps each one with
  /// the clock it also stamps MAPSHOWN and the frames with, so the marks and
  /// the window are on one clock and subtract cleanly.
  static Future<T> track<T>(String name, Future<T> future) async {
    MapTileLog.mark?.call('$name-start');
    try {
      final value = await future;
      MapTileLog.mark?.call('$name-done');
      return value;
    } on Object {
      MapTileLog.mark?.call('$name-failed');
      rethrow;
    }
  }
}
