import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether the hours heading names the branch. No golden can cover this: the
/// fixture vendor has one branch, so the heading is the plain one in every
/// frame. These four cases are the rule, plus the spelling fold.
/// The fixture vendor under another name, for the case the reviewer found.
Vendor _named(String nameEn, String nameAr) {
  final v = FakeCatalogRepository.fixtureVendor;
  return Vendor(
    id: v.id,
    nameEn: nameEn,
    nameAr: nameAr,
    typeEn: v.typeEn,
    typeAr: v.typeAr,
    etaMinMinutes: v.etaMinMinutes,
    etaMaxMinutes: v.etaMaxMinutes,
    deliveryFeePiasters: v.deliveryFeePiasters,
    status: v.status,
    hoursLineEn: v.hoursLineEn,
    hoursLineAr: v.hoursLineAr,
    categoriesEn: v.categoriesEn,
    categoriesAr: v.categoriesAr,
    fleet: v.fleet,
  );
}

VendorPageData _page({
  String branchEn = '',
  String branchAr = '',
  List<String> othersEn = const [],
  List<String> othersAr = const [],
  Vendor? vendor,
}) {
  final base = vendor ?? FakeCatalogRepository.fixtureVendor;
  return VendorPageData(
    vendor: base,
    addressEn: 'El Salam St',
    addressAr: 'شارع السلام',
    phones: const [],
    sections: const [],
    products: const [],
    showBranchName: true,
    branchNameEn: branchEn,
    branchNameAr: branchAr,
    otherBranchNamesEn: othersEn,
    otherBranchNamesAr: othersAr,
  );
}

void main() {
  test('two branches sharing a name: the heading says nothing extra', () {
    final page = _page(
      branchEn: 'Pizza Corner',
      othersEn: const ['Pizza Corner'],
    );
    expect(page.branchLabel('en'), isNull);
  });

  test('two branches each with their own name: both keep it', () {
    final page = _page(
      branchEn: 'Pizza Corner - Heliopolis',
      othersEn: const ['Pizza Corner - Maadi'],
    );
    expect(page.branchLabel('en'), 'Pizza Corner - Heliopolis');
  });

  test('a branch named after the vendor, with no named sibling, is dropped', () {
    expect(_page(branchEn: 'Abu Tarek Restaurant').branchLabel('en'), isNull);
  });

  test('the reviewer case: vendor name plus a distinct sibling is dropped', () {
    // "Pizza Corner" over a page titled Pizza Corner says it twice, whatever
    // the other branch is called
    final page = _page(
      vendor: _named('Pizza Corner', 'بيتزا كورنر'),
      branchEn: 'Pizza Corner',
      othersEn: const ['Maadi'],
    );
    expect(page.branchLabel('en'), isNull);
  });

  test('a name that differs only by a non-breaking space is the same name', () {
    final page = _page(
      branchEn: 'Pizza Corner',
      othersEn: const ['Pizza\u00a0Corner'],
    );
    expect(page.branchLabel('en'), isNull);
  });

  test('an Arabic name that differs only by an alef form is the same name', () {
    final page = _page(
      branchAr: 'مطعم\u00a0ابو طارق',
      othersAr: const ['مطعم أبو طارق'],
    );
    expect(page.branchLabel('ar'), isNull);
  });

  test('one branch only: no label, whatever the branch is called', () {
    final base = FakeCatalogRepository.fixtureVendor;
    final page = VendorPageData(
      vendor: base,
      addressEn: '',
      addressAr: '',
      phones: const [],
      sections: const [],
      products: const [],
      branchNameEn: 'Heliopolis',
    );
    expect(page.branchLabel('en'), isNull);
  });
}
