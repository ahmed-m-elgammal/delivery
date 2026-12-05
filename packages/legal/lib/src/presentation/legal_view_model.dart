import 'package:flutter/foundation.dart';

import '../data/legal_source.dart';
import '../domain/legal_block.dart';
import '../domain/legal_document.dart';
import '../domain/legal_language.dart';
import '../domain/legal_parser.dart';

/// Legal screen state: which document, which language, its parsed blocks.
/// The view renders this and forwards the language choice.
class LegalViewModel extends ChangeNotifier {
  LegalViewModel({
    required LegalSource source,
    required this.document,
    required LegalLanguage language,
  }) : _source = source,
       _language = language;

  final LegalSource _source;
  final LegalDocument document;

  LegalLanguage _language;
  List<LegalBlock> _blocks = const [];
  bool _loading = true;
  bool _failed = false;
  bool _disposed = false;
  int _generation = 0;

  LegalLanguage get language => _language;
  List<LegalBlock> get blocks => _blocks;
  bool get loading => _loading;
  bool get failed => _failed;

  /// The document's own title (its h1), in the shown language.
  String get title {
    for (final block in _blocks) {
      if (block.kind == LegalBlockKind.title) return block.text;
    }
    return '';
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final generation = ++_generation;
    _loading = true;
    _failed = false;
    _emit();
    try {
      final text = await _source.load(document, _language);
      if (generation != _generation) return;
      _blocks = parseLegal(text);
    } on Object {
      if (generation != _generation) return;
      _failed = true;
    }
    _loading = false;
    _emit();
  }

  Future<void> selectLanguage(LegalLanguage language) {
    if (language == _language && !_failed) return Future<void>.value();
    _language = language;
    return load();
  }
}
