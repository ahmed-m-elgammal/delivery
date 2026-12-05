import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/legal_block.dart';

/// One block of a legal document, styled from the theme.
class LegalBlockView extends StatelessWidget {
  const LegalBlockView({required this.block, super.key});

  final LegalBlock block;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    switch (block.kind) {
      case LegalBlockKind.title:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            block.text,
            style: textTheme.headlineSmall?.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        );
      case LegalBlockKind.meta:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Text(
            block.text,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        );
      case LegalBlockKind.heading:
        return Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.lg,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            block.text,
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.primaryDeep,
            ),
          ),
        );
      case LegalBlockKind.bullet:
        return Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.md,
            bottom: AppSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_bullet, style: textTheme.bodyMedium),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(block.text, style: textTheme.bodyMedium)),
            ],
          ),
        );
      case LegalBlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(block.text, style: textTheme.bodyMedium),
        );
    }
  }
}

/// Bullet glyph (a symbol, never translated text).
const String _bullet = '\u2022';
