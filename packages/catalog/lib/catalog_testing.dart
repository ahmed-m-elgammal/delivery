/// Test and fixture entry points, kept out of the public barrel
/// (MVVM audit A15): the composition root and previews import this
/// file, so app code never pulls the fake in by accident.
library;

export 'src/data/fake_catalog_repository.dart';
export 'src/data/preview_fixtures.dart';
export 'src/data/in_memory_cart_repository.dart';
export 'src/data/fake_offer_repository.dart';
export 'src/data/fake_dish_search_repository.dart';
