import 'package:core/core.dart';
import 'package:legal/legal.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a legal document above the current screen. A normal push, so back
/// returns to the screen underneath with its state (what was typed) intact.
void openLegal(BuildContext context, LegalDocument document) {
  Navigator.of(context).push(
    AppPageRoute<void>(builder: (_) => LegalScreen(document: document)),
  );
}
