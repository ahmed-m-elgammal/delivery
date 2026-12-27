import '../domain/home_cache.dart';
import '../domain/home_data.dart';

/// The last home read, kept on the phone, behind one object the view model
/// holds instead of the store itself (AGENTS.md rule 4: this file and the view
/// model together were over the 350-line cap).
///
/// A cache that cannot be read or written is not a home that failed: both
/// methods swallow the error, which leaves the screen exactly as it was.
class HomeCacheKeeper {
  const HomeCacheKeeper(this._store);

  final HomeCache? _store;

  /// Keeps this read as the newest one. A phone that cannot write loses
  /// nothing it had: the customer still has the live screen.
  Future<void> keep(
    HomeData home,
    DateTime readAt, {
    String? addressLine,
  }) async {
    final store = _store;
    if (store == null) return;
    try {
      await store.write(home, readAt, addressLine: addressLine);
    } on Object {
      // a cache that cannot be written is not a home that failed
    }
  }

  /// The kept read, or null when nothing was kept or it cannot be read.
  Future<CachedHome?> read() async {
    final store = _store;
    if (store == null) return null;
    try {
      return await store.read();
    } on Object {
      // an unreadable cache is the same as no cache
      return null;
    }
  }
}
