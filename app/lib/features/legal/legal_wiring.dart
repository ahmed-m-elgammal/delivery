import 'package:core/core.dart';
import 'package:legal/legal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/l10n/app_localizations.dart';

/// Opens a legal document above the current screen. A normal push, so back
/// returns to the screen underneath with its state (what was typed) intact.
void openLegal(BuildContext context, LegalDocument document) {
  // read before the push: the builder runs in the new route's context, and the
  // label belongs to the app's language, not the document's
  final retryLabel = AppLocalizations.of(context).legalRetry;
  Navigator.of(context).push(
    AppPageRoute<void>(
      builder: (_) => LegalScreen(document: document, retryLabel: retryLabel),
    ),
  );
}
