import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../data/asset_legal_source.dart';
import '../data/legal_source.dart';
import '../domain/legal_document.dart';
import '../domain/legal_language.dart';
import 'legal_view_model.dart';
import 'widgets/legal_block_view.dart';

/// Shows one bundled legal document (Terms of Service or Privacy Policy).
/// Opens in the app's language and switches between Arabic and English
/// without leaving the screen. The title is the document's own heading,
/// so the screen needs no translation keys. The text is selectable.
class LegalScreen extends StatefulWidget {
  const LegalScreen({
    required this.document,
    required this.retryLabel,
    this.source = const AssetLegalSource(),
    this.viewModel,
    super.key,
  });

  final LegalDocument document;

  /// Names the refresh button on the failed state, for a screen reader and on
  /// a long press. The document's own text is already in the customer's
  /// language, but this one control is the app's word, so the caller that
  /// knows the app's language passes it (the module has no strings of its
  /// own).
  final String retryLabel;

  /// Where the text is read from; the bundled assets by default.
  final LegalSource source;

  /// Test hook; null creates the real view model.
  final LegalViewModel? viewModel;

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  LegalViewModel? _viewModel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_viewModel != null) return;
    final code = Localizations.localeOf(context).languageCode;
    _viewModel =
        widget.viewModel ??
        LegalViewModel(
          source: widget.source,
          document: widget.document,
          language: LegalLanguage.fromCode(code),
        );
    _viewModel!.load();
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = _viewModel!;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(viewModel.title)),
        body: SafeArea(
          child: Column(
            children: [
              _LanguageSwitch(viewModel: viewModel),
              Expanded(
                child: _Body(
                  viewModel: viewModel,
                  retryLabel: widget.retryLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch({required this.viewModel});

  final LegalViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          for (final language in LegalLanguage.values) ...[
            AppChip(
              label: language.nativeLabel,
              selected: viewModel.language == language,
              onSelected: (_) => viewModel.selectLanguage(language),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.viewModel, required this.retryLabel});

  final LegalViewModel viewModel;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    if (viewModel.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.failed) {
      return Center(
        child: IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: retryLabel,
          onPressed: viewModel.load,
        ),
      );
    }
    final blocks = viewModel.blocks;
    return Directionality(
      textDirection: viewModel.language.direction,
      child: SelectionArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          itemCount: blocks.length,
          itemBuilder: (context, index) =>
              LegalBlockView(block: blocks[index]),
        ),
      ),
    );
  }
}
