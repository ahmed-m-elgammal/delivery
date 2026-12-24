import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/balance_localizations.dart';
import '../../domain/balance_statement.dart';

/// The request itself: how much, and which wallet. Two fields and one button,
/// because everything else is already decided - the money is his, the promise
/// is 24 to 48 hours, and there is no minimum to explain.
class WithdrawSheet extends StatefulWidget {
  const WithdrawSheet({
    required this.balancePiasters,
    required this.onSubmit,
    required this.failure,
    super.key,
  });

  final int balancePiasters;

  /// Answers true when the request landed; the sheet closes on true.
  final Future<bool> Function(int amountPiasters, String number) onSubmit;

  /// The refusal to draw, if the last attempt was refused.
  final WithdrawalFailure? failure;

  @override
  State<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<WithdrawSheet> {
  late final TextEditingController _amount = TextEditingController(
    text: AppNumberFormat.egpFromPiasters(widget.balancePiasters, 'en'),
  );
  final _number = TextEditingController();
  bool _sending = false;
  bool _amountInvalid = false;

  @override
  void dispose() {
    _amount.dispose();
    _number.dispose();
    super.dispose();
  }

  /// What the customer typed, as piasters.
  ///
  /// Three things a phone does that a keyboard model does not: Arabic-Indic
  /// digits (٤٥ is forty-five, and double.tryParse answers null for it, which
  /// made the button do nothing at all), a pasted "1,000" where the comma is a
  /// thousands separator and not a decimal mark, and the Arabic decimal
  /// separator ٫. The app's one normaliser turns the digits into Western ones;
  /// the separators are handled here.
  int? _piasters() {
    final language = Localizations.localeOf(context).languageCode;
    var text = AppNumberFormat.digitsOf(_amount.text.trim(), language);
    // a comma between digits is a thousands separator in every place this app
    // is sold, so "1,000" is a thousand. The Arabic decimal separator becomes a
    // dot before that, so it survives.
    text = text.replaceAll('\u066B', '.').replaceAll(RegExp(r'[,\s]'), '');
    final value = double.tryParse(text);
    if (value == null || value <= 0) return null;
    return (value * 100).round();
  }

  String? _failureLine(BalanceLocalizations l10n) => switch (widget.failure) {
    WithdrawalFailure.tooMuch => l10n.withdrawTooMuch,
    WithdrawalFailure.badNumber => l10n.withdrawBadNumber,
    WithdrawalFailure.failed => l10n.withdrawFailed,
    null => null,
  };

  Future<void> _submit() async {
    if (_sending) return;
    final amount = _piasters();
    if (amount == null) {
      // an empty field, letters or punctuation is not a silent no-op: the
      // button answers, and says what it needs
      setState(() => _amountInvalid = true);
      return;
    }
    setState(() => _amountInvalid = false);
    setState(() => _sending = true);
    final ok = await widget.onSubmit(amount, _number.text.trim());
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BalanceLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    final failure = _failureLine(l10n);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.withdrawTitle, style: theme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _amount,
            label: l10n.withdrawAmountLabel,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _number,
            label: l10n.withdrawNumberLabel,
            hint: l10n.withdrawNumberHint,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.withdrawPromise,
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          if (_amountInvalid) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.withdrawBadAmount,
              style: theme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ],
          if (failure != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(failure, style: theme.bodySmall?.copyWith(color: AppColors.error)),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.withdrawSubmit,
            loading: _sending,
            onPressed: _sending ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: l10n.withdrawCancel,
            kind: AppButtonKind.text,
            onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          ),
          // the formatter is here so the amount field and the figure on the
          // card are the same formatter, never two spellings of one number
          Offstage(
            offstage: true,
            child: Text(AppNumberFormat.egpFromPiasters(0, language)),
          ),
        ],
      ),
    );
  }
}
