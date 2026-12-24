import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_shift.dart';
import 'rider_net_header.dart';
import 'rider_notice.dart';
import 'rider_refusal_text.dart';
import 'rider_skeleton.dart';
import 'rider_stacked_dialog.dart';
import 'rider_shift_view_model.dart';

/// "This shift": the period the rider is in, what it came to, and the one
/// action on it.
///
/// The period is the reason the row exists (spec 3.1: the cash ledger needs the
/// shift), so the screen leads with when it started and how long it has run,
/// then the three figures the ledger wrote inside it, then the balance in the
/// money tab's own words - the only figure a settlement uses - and the end.
///
/// Ending asks first and names the cash, because that is what the rider hands
/// in when the team settles with him. The end is never refused for that cash
/// (0188): only an unfinished delivery refuses it, exactly as going offline
/// does. When it lands, the same screen shows the closing state from the
/// payload the end returned, and the presence bar behind it goes back to "Not
/// on shift".
class RiderShiftScreen extends StatefulWidget {
  const RiderShiftScreen({required this.shifts, this.onOpenMoney, super.key});

  final RiderShiftRepository shifts;

  /// Opens the money tab. Null on a build with no statement reader: the button
  /// is then absent rather than a tap that goes nowhere.
  final VoidCallback? onOpenMoney;

  @override
  State<RiderShiftScreen> createState() => _RiderShiftScreenState();
}

class _RiderShiftScreenState extends State<RiderShiftScreen> {
  late final RiderShiftViewModel _viewModel = RiderShiftViewModel(
    shifts: widget.shifts,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// The cash figure a rider reads: the amount with its currency, formatted by
  /// the shared formatter, never built from the number here.
  String _cash(RiderLocalizations l10n, String locale, int piasters) =>
      l10n.riderAmountEgp(AppNumberFormat.egpFromPiasters(piasters, locale));

  Future<void> _end(RiderLocalizations l10n, String locale) async {
    final shift = _viewModel.shift;
    if (shift == null) return;
    final stay = await showRiderStackedDialog(
      context,
      title: l10n.riderShiftEndTitle,
      body: l10n.riderShiftEndBody(
        _cash(l10n, locale, shift.collectedPiasters),
      ),
      primaryLabel: l10n.riderShiftStay,
      secondaryLabel: l10n.riderShiftEnd,
    );
    // false is the outlined "End shift"; null (outside tap, back) changes
    // nothing, the same way the go-offline dialog reads
    if (stay == false) await _viewModel.end();
  }

  /// Back to the home, on the money tab: this screen has said what it can, and
  /// the balance it prints is the same figure the money tab leads with.
  void _openMoney() {
    final open = widget.onOpenMoney;
    if (open == null) return;
    Navigator.of(context).pop();
    open();
  }

  String? _notice(RiderLocalizations l10n) {
    final refusal = _viewModel.refusal;
    if (refusal != null) {
      // an unfinished order refuses the end here, and the end has its own
      // sentence: the go-offline one is about a break this screen does not take
      if (refusal == RiderRefusalCode.activePart) {
        return l10n.riderShiftEndActivePart;
      }
      return riderRefusalText(
        l10n,
        refusal,
        deletion: false,
        canCallSupport: false,
      );
    }
    return _viewModel.writeFailed ? l10n.riderWriteFailed : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppAppBar(title: l10n.riderShiftTitle),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => switch (_viewModel.status) {
          RiderShiftStatus.error => AppEmptyState(
            art: AppStateArt.error,
            title: l10n.riderShiftError,
            actionLabel: l10n.riderRetry,
            onAction: _viewModel.retry,
            primaryAction: true,
          ),
          RiderShiftStatus.loading => const RiderSkeleton(firstLines: 3),
          RiderShiftStatus.ready => _ready(l10n, locale),
        },
      ),
    );
  }

  Widget _ready(RiderLocalizations l10n, String locale) {
    final shift = _viewModel.shift;
    if (shift == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final started = shift.startedAt;
    final ended = shift.endedAt;
    // A payload read fresh says is_open false; the view model's own flag only
    // covers an end this screen performed. Both mean the same thing, and the
    // screen has to draw the closed state for either: a period the server has
    // closed is not a period that can be ended again.
    final closed = _viewModel.ended || !shift.isOpen;
    final notice = _notice(l10n);
    return AppContentWidth(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // the period: "9:12 AM to now, 6 hours" while it runs, and the
            // instant it closed once it has
            if (started != null)
              Text(
                closed && ended != null
                    ? l10n.riderShiftEndedAt(AppDateFormat.time(ended, locale))
                    : l10n.riderShiftRange(
                        AppDateFormat.time(started, locale),
                        shiftDurationText(
                          l10n,
                          shift.durationAsOf(DateTime.now()),
                        ),
                      ),
                key: const Key('rider_shift_period'),
                style: text.titleMedium,
              ),
            const SizedBox(height: AppSpacing.md),
            _ShiftFigures(shift: shift, locale: locale),
            const SizedBox(height: AppSpacing.lg),
            if (closed) ...[
              // 0237: a settled period says so here, at the amount the counter
              // recorded, instead of leaving him to find a hand-in row in the
              // ledger. A period not yet settled still says what it collected.
              Text(
                shift.isSettled
                    ? shift.settledAsPayout
                        ? l10n.riderShiftPaidOut(
                            _cash(l10n, locale, (shift.settledPiasters ?? 0).abs()),
                          )
                        : l10n.riderShiftSettled(
                            _cash(l10n, locale, shift.settledPiasters ?? 0),
                          )
                    : l10n.riderShiftEndedCash(
                        _cash(l10n, locale, shift.collectedPiasters),
                      ),
                key: Key(shift.isSettled ? 'rider_shift_settled' : 'rider_shift_closing'),
                style: text.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
            ] else ...[
              RiderNetHeader(
                balancePiasters: shift.balancePiasters,
                locale: locale,
              ),
              if (widget.onOpenMoney != null) ...[
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: l10n.riderShiftOpenMoney,
                  kind: AppButtonKind.secondary,
                  onPressed: _openMoney,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l10n.riderShiftEnd,
                loading: _viewModel.ending,
                onPressed: () => _end(l10n, locale),
              ),
            ],
            if (notice != null) ...[
              const SizedBox(height: AppSpacing.md),
              RiderNotice(message: notice),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: l10n.riderOk,
                kind: AppButtonKind.secondary,
                onPressed: _viewModel.clearNotice,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The period's three figures in the money tab's column shape: a small word
/// over the number it names, so a rider reads the same layout in both places.
/// Every figure is the server's (0188), and none is derived here.
class _ShiftFigures extends StatelessWidget {
  const _ShiftFigures({required this.shift, required this.locale});

  final RiderShift shift;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final label = text.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final figure = text.headlineSmall?.copyWith(
      fontWeight: AppFontWeights.emphasis,
    );
    Widget cell(String word, String value, Key key) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            word,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: label,
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, key: key, style: figure),
          ),
        ],
      ),
    );
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cell(
            l10n.riderShiftDeliveries,
            AppNumberFormat.integer(shift.orders, locale),
            const Key('rider_shift_orders'),
          ),
          const SizedBox(width: AppSpacing.sm),
          cell(
            l10n.riderShiftCollected,
            l10n.riderAmountEgp(
              AppNumberFormat.egpFromPiasters(shift.collectedPiasters, locale),
            ),
            const Key('rider_shift_collected'),
          ),
          const SizedBox(width: AppSpacing.sm),
          cell(
            l10n.riderShiftEarned,
            l10n.riderAmountEgp(
              AppNumberFormat.egpFromPiasters(shift.earnedPiasters, locale),
            ),
            const Key('rider_shift_earned'),
          ),
        ],
      ),
    );
  }
}

/// "6 hours 12 minutes", from the same duration words the ready line uses, so
/// a rider does not meet two ways of spelling a length of time in one app.
String shiftDurationText(RiderLocalizations l10n, Duration? duration) {
  final minutes = (duration ?? Duration.zero).inMinutes;
  if (minutes < 60) return l10n.riderDurationMinutes(minutes);
  final hours = l10n.riderDurationHours(minutes ~/ 60);
  final rest = minutes % 60;
  return rest == 0
      ? hours
      : l10n.riderDurationAnd(hours, l10n.riderDurationMinutes(rest));
}
