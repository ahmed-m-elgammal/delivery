import '../domain/offer.dart';

/// Reads one offer_popups row. Null for a row missing a field the popup
/// needs, so a bad row is skipped instead of crashing the home screen.
Offer? offerFromRow(Map<String, dynamic> row) {
  final title = row['title'];
  final body = row['body'];
  final id = row['id'];
  if (id is! String || title is! Map || body is! Map) return null;
  final titleEn = title['en'];
  final titleAr = title['ar'];
  final bodyEn = body['en'];
  final bodyAr = body['ar'];
  if (titleEn is! String ||
      titleAr is! String ||
      bodyEn is! String ||
      bodyAr is! String) {
    return null;
  }
  final code = row['promo_code'];
  return Offer(
    id: id,
    titleEn: titleEn,
    titleAr: titleAr,
    bodyEn: bodyEn,
    bodyAr: bodyAr,
    promoCode: code is String && code.isNotEmpty ? code : null,
  );
}
