import '../domain/legal_document.dart';
import '../domain/legal_language.dart';

/// Where the legal text comes from. The app bundles it, so it is readable
/// offline (store review wants the policy inside the app).
abstract class LegalSource {
  Future<String> load(LegalDocument document, LegalLanguage language);
}
