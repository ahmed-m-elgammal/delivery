import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import 'rider_deletion_view_model.dart';
import 'rider_notice.dart';
import 'rider_refusal_text.dart';

/// Asking for the account to be deleted. A request, not a wipe: the account
/// keeps working until the team confirms. Pops true once a request is in.
class RiderDeletionScreen extends StatefulWidget {
  const RiderDeletionScreen({
    required this.account,
    required this.canCallSupport,
    this.phone,
    super.key,
  });

  final RiderAccountRepository account;
  final String? phone;
  final bool canCallSupport;

  @override
  State<RiderDeletionScreen> createState() => _RiderDeletionScreenState();
}

class _RiderDeletionScreenState extends State<RiderDeletionScreen> {
  late final RiderDeletionViewModel _viewModel = RiderDeletionViewModel(
    account: widget.account,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  String? _notice(RiderLocalizations l10n) {
    final vm = _viewModel;
    return switch (vm.status) {
      RiderDeletionStatus.refused => riderRefusalText(
        l10n,
        vm.refusal!,
        deletion: true,
        canCallSupport: widget.canCallSupport,
      ),
      RiderDeletionStatus.failed => l10n.riderWriteFailed,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final phone = widget.phone;
    return Scaffold(
      appBar: AppAppBar(title: l10n.riderDeleteTitle),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final sent = _viewModel.status == RiderDeletionStatus.sent;
          final notice = _notice(l10n);
          return AppContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (sent) ...[
                  RiderNotice(
                    tone: RiderNoticeTone.success,
                    message: phone == null
                        ? l10n.riderDeleteSentNoPhone
                        : l10n.riderDeleteSentPhone(isolateLtr(phone)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    height: AppSize.primaryAction,
                    child: AppButton(
                      label: l10n.riderOk,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ] else ...[
                  _Point(Icons.groups_rounded, l10n.riderDeleteBlockTeam),
                  _Point(Icons.local_shipping_rounded, l10n.riderDeleteBlockOrder),
                  _Point(Icons.payments_rounded, l10n.riderDeleteBlockCash),
                  if (notice != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    RiderNotice(message: notice),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    height: AppSize.primaryAction,
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        filledButtonTheme: FilledButtonThemeData(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                            foregroundColor: AppColors.onError,
                          ),
                        ),
                      ),
                      child: AppButton(
                        label: l10n.riderDeleteSend,
                        loading:
                            _viewModel.status == RiderDeletionStatus.sending,
                        onPressed: _viewModel.send,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: l10n.riderDeleteNo,
                    kind: AppButtonKind.text,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}
