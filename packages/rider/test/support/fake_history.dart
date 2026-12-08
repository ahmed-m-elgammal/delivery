import 'package:rider/rider.dart';

/// A history from a script: [first] answers the opening call, [more] answers
/// any call that carries a cursor. [failFirst] fails the opening call,
/// [failRefresh] fails every opening call after the first, and [more] being
/// null fails a page.
class FakeHistory implements RiderHistoryRepository {
  FakeHistory({
    required this.first,
    this.more,
    this.failFirst = false,
    this.failRefresh = false,
  });

  RiderHistoryPage first;
  RiderHistoryPage? more;
  bool failFirst;
  bool failRefresh;

  int _opens = 0;
  final calls = <int?>[];

  @override
  Future<RiderHistoryPage> load({int limit = 20, int? before}) async {
    calls.add(before);
    if (before == null) {
      _opens++;
      if (failFirst) throw Exception('offline');
      if (failRefresh && _opens > 1) throw Exception('offline');
      return first;
    }
    final page = more;
    if (page == null) throw Exception('offline');
    return page;
  }
}

RiderHistoryEntry entry({
  int id = 1,
  String status = 'delivered',
  String? code = 'MK-4471',
  DateTime? at,
}) => RiderHistoryEntry(
  id: id,
  status: status,
  orderCode: code,
  at: at ?? DateTime(2026, 12, 5, 18, 40),
);

RiderHistoryPage page(List<RiderHistoryEntry> rows) =>
    RiderHistoryPage(rows: rows);

/// [count] delivered rows, newest first, an hour apart, ids from [topId] down.
List<RiderHistoryEntry> entries(int count, {int topId = 100}) => [
  for (var i = 0; i < count; i++)
    entry(
      id: topId - i,
      code: 'MK-${4400 + i}',
      at: DateTime(2026, 12, 5, 20, 30).subtract(Duration(hours: i)),
    ),
];
