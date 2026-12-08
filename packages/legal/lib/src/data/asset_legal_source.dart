import 'package:flutter/services.dart' show rootBundle;

import '../domain/legal_document.dart';
import '../domain/legal_language.dart';
import 'legal_source.dart';

/// Reads the documents bundled in this package's assets/legal folder.
class AssetLegalSource implements LegalSource {
  const AssetLegalSource();

  @override
  Future<String> load(LegalDocument document, LegalLanguage language) {
    final stem = document.assetStem;
    final code = language.code;
    return rootBundle.loadString('packages/legal/assets/legal/$stem.$code.md');
  }
}
