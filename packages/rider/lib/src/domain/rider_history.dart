import 'package:core/core.dart';

/// One finished delivery, as `rider_order_history` returns it (0148): the order
/// it was, the status it ended in, and when it ended.
///
/// There is no amount here on purpose. What a delivery was worth is the money
/// tab's question, and a figure in the history list would be the same fact said
/// twice in the place a rider reads for something else.
class RiderHistoryEntry {
  const RiderHistoryEntry({
    required this.id,
    required this.status,
    this.orderCode,
    this.at,
  });

  factory RiderHistoryEntry.fromJson(Map<String, dynamic> json) =>
      RiderHistoryEntry(
        id: (json['id'] as num?)?.toInt() ?? 0,
        orderCode: _text(json['order_code']),
        status: (json['status_code'] as String?) ?? '',
        at: AppInstant.parse(json['at']),
      );

  /// The cursor the next page asks for: the order_events id that finished the
  /// delivery. Monotonic with time, so the list pages by walking it back.
  final int id;

  /// The order the rider carried, when the server named it.
  final String? orderCode;

  /// The terminal status it ended in: delivered, cancelled or rejected.
  final String status;

  /// When it ended, from the server's own clock.
  final DateTime? at;
}

/// One page of history, newest first.
class RiderHistoryPage {
  const RiderHistoryPage({required this.rows});

  factory RiderHistoryPage.fromJson(Map<String, dynamic> json) =>
      RiderHistoryPage(
        rows: [
          for (final row in (json['rows'] as List? ?? const []))
            RiderHistoryEntry.fromJson(
              (row! as Map<Object?, Object?>).cast(),
            ),
        ],
      );

  final List<RiderHistoryEntry> rows;
}

/// Reads the rider's finished deliveries, one page at a time. [before] is the
/// id of the last row already shown; the function scopes itself to the caller,
/// so there is no account to pass.
abstract interface class RiderHistoryRepository {
  Future<RiderHistoryPage> load({int limit = 20, int? before});
}

String? _text(Object? value) {
  final text = value is String ? value.trim() : null;
  return text == null || text.isEmpty ? null : text;
}
