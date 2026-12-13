import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/notifications_localizations.dart';
import '../domain/push_service.dart';
import 'push_prompt_view_model.dart';

/// Who is being asked. The rider is told about the bags he carries, the
/// customer about his order arriving; the mechanics are the same, and a rider
/// who only ever opened the rider side was never asked at all.
enum PushAudience { customer, rider }

/// Wraps the screen where push has an obvious use. The first time someone who
/// was never asked lands there, a short sheet explains why the app asks for
/// notifications; its one button goes on to the system prompt. With no
/// [service] (a demo build) it shows the child untouched.
///
/// The sheet is not a pre-permission pitch (App Store 5.1.1(iv)): it names the
/// reason, offers no reward, plays on nothing, and has no "not now" button that
/// makes saying yes the price of getting on with the order.
class PushPromptHost extends StatefulWidget {
  const PushPromptHost({
    required this.child,
    this.service,
    this.audience = PushAudience.customer,
    super.key,
  });

  final Widget child;
  final PushService? service;

  /// Whose words the sheet uses.
  final PushAudience audience;

  @override
  State<PushPromptHost> createState() => _PushPromptHostState();
}

class _PushPromptHostState extends State<PushPromptHost> {
  PushPromptViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    if (service == null) return;
    _viewModel = PushPromptViewModel(service);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAsk());
  }

  Future<void> _maybeAsk() async {
    final viewModel = _viewModel;
    if (viewModel == null || !await viewModel.shouldAsk() || !mounted) return;
    final allow = await AppBottomSheet.show<bool>(
      context,
      child: _PromptSheet(audience: widget.audience),
    );
    if (allow ?? false) await viewModel.accept();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PromptSheet extends StatelessWidget {
  const _PromptSheet({required this.audience});

  final PushAudience audience;

  @override
  Widget build(BuildContext context) {
    final l10n = NotificationsLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final rider = audience == PushAudience.rider;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rider ? l10n.riderPushPromptTitle : l10n.pushPromptTitle,
          style: text.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          rider ? l10n.riderPushPromptBody : l10n.pushPromptBody,
          style: text.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.pushPromptAllow,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
