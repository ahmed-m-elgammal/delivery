import 'package:balance/balance.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';

/// The balance row in the customer's Account section, above the doors to saved
/// addresses and order history, because it is the row about money.
///
/// The subtitle is the balance itself, read once when the profile tab opens:
/// a customer who has money sitting there should not have to open a screen to
/// find out. A read that has not come back, or failed, draws the row with no
/// figure rather than a zero, which would be a lie about his money.
class BalanceRow extends StatefulWidget {
  const BalanceRow({required this.repository, required this.onOpen, super.key});

  final BalanceRepository repository;

  /// Opens the balance screen. It answers when that screen closes, so the row
  /// can re-read: money spent or asked for there must not still be on the row
  /// behind it.
  final Future<void> Function() onOpen;

  @override
  State<BalanceRow> createState() => _BalanceRowState();
}

class _BalanceRowState extends State<BalanceRow> {
  late final BalanceViewModel _viewModel = BalanceViewModel(
    repository: widget.repository,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.load();
    // a push opens the balance screen without going through this row, so the
    // re-read cannot hang off the tap: the screen says it changed on its way
    // out and every watcher re-reads
    balanceRevision.addListener(_reload);
  }

  void _reload() => _viewModel.load();

  @override
  void dispose() {
    balanceRevision.removeListener(_reload);
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BalanceLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final statement = _viewModel.statement;
        return SettingsRow(
          leading: const SettingsIconBadge(
            icon: Icons.account_balance_wallet_rounded,
          ),
          title: l10n.profileRowTitle,
          hint: statement == null
              ? null
              : l10n.profileRowSubtitle(
                  l10n.moneyAmount(
                    AppNumberFormat.egpFromPiasters(
                      statement.balancePiasters,
                      language,
                    ),
                    l10n.currencyLabel,
                  ),
                ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            await widget.onOpen();
            await _viewModel.load();
          },
        );
      },
    );
  }
}
