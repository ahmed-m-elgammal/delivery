import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/notifications_localizations.dart';
import '../domain/push_service.dart';
import 'push_prompt_view_model.dart';

/// Wraps the order tracking screen. The first time a customer who was never
/// asked lands there, a short sheet explains what push is for; "Turn on" then
/// shows the system prompt. With no [service] (a demo build) it shows the
/// child untouched.
class PushPromptHost extends StatefulWidget {
  const PushPromptHost({required this.child, this.service, super.key});

  final Widget child;
  final PushService? service;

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
      child: const _PromptSheet(),
    );
    if (allow ?? false) await viewModel.accept();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PromptSheet extends StatelessWidget {
  const _PromptSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = NotificationsLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.pushPromptTitle, style: text.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(l10n.pushPromptBody, style: text.bodyMedium),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.pushPromptAllow,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        AppButton(
          label: l10n.pushPromptLater,
          kind: AppButtonKind.text,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
