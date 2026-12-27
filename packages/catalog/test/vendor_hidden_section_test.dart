import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// A section whose products never reach the page is not offered as a chip: it
/// would open an empty page. Moved here when the shop page stopped carrying a
/// phone number and its contact-row test went with it.
class _Repository extends FakeCatalogRepository {
  const _Repository({this.hideSection});

  final String? hideSection;

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await super.fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      sections: base.sections,
      products: hideSection == null
          ? base.products
          : [
              for (final product in base.products)
                if (product.sectionId != hideSection) product,
            ],
    );
  }
}

void main() {
  test('a section whose products are all hidden is not offered', () async {
    final vm = VendorViewModel(
      vendorId: 'abu-tarek',
      repository: const _Repository(hideSection: 'drinks'),
      cartRepository: InMemoryCartRepository.fixture(),
    );
    await vm.load();
    expect(vm.sections.map((section) => section.id), isNot(contains('drinks')));
    expect(vm.sections, hasLength(3));
  });
}
