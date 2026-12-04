import '../domain/offer.dart';
import '../domain/offer_repository.dart';

/// Fixture for tests and previews: answers one offer, or none.
class FakeOfferRepository implements OfferRepository {
  const FakeOfferRepository([this.offer]);

  /// A launch-promo offer, for previews.
  const FakeOfferRepository.sample()
    : offer = const Offer(
        id: 'sample',
        titleEn: 'New offer: 10% off',
        titleAr: 'عرض جديد: خصم 10%',
        bodyEn: 'Use the code on your first order and save on your food.',
        bodyAr: 'استخدم الكود في أول طلب ووفّر في أكلك.',
        promoCode: 'WELCOME10',
      );

  final Offer? offer;

  @override
  Future<Offer?> newestLive() async => offer;
}
