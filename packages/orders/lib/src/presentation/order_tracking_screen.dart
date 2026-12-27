import 'package:core/core.dart';
import 'package:help/help.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/orders_localizations.dart';
import '../domain/order_live_updates.dart';
import '../domain/orders_repository.dart';
import 'order_tracking_body.dart';
import 'order_tracking_view_model.dart';

/// Order tracking screen (wireframe 4-tracking, tasks 5.12): big
/// status line, meta, estimate, one card per vendor part, vendor tabs
/// and the step timeline, all drawn from the status config. Help and Call
/// (tasks 5.13) reach Ali's own number with the order number in the message,
/// by call or WhatsApp, from the `help_whatsapp_number` setting (rules-v1
/// 6.2). A build whose dashboard has no number draws neither control rather
/// than a dead one.
class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({
    required this.repository,
    this.viewModel,
    this.onOpenLink,
    super.key,
  });

  /// The orders seam from the composition root (single-instance rule).
  final OrdersRepository repository;

  /// Test hook; null creates the real view model.
  final OrderTrackingViewModel? viewModel;

  /// Opens an external link (WhatsApp); the composition root owns the
  /// launcher. Null keeps Help disabled.
  final void Function(Uri link)? onOpenLink;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  late final OrderTrackingViewModel _viewModel;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        OrderTrackingViewModel(
          repository: widget.repository,
          // the repository pushes live order changes when it can
          live: widget.repository is LiveOrderSource
              ? widget.repository as LiveOrderSource
              : null,
        );
    _viewModel.addListener(_onStepChanged);
    _viewModel.load();
  }

  /// The last step shown, so a status change buzzes once (tasks 5.21).
  String? _lastStepCode;

  /// Plays the impact haptic when the headline part moves to a new step; a
  /// refresh that changed nothing stays silent.
  void _onStepChanged() {
    final detail = _viewModel.detail;
    if (detail == null || detail.parts.isEmpty) return;
    final code = detail.headlinePart.currentStep.code;
    final previous = _lastStepCode;
    _lastStepCode = code;
    if (previous != null && previous != code) AppHaptic.impact.fire();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onStepChanged);
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _confirmCancel(OrdersLocalizations l10n) async {
    final confirmed = await AppDialog.show<bool>(
      context,
      title: l10n.cancelConfirmTitle,
      body: l10n.cancelConfirmBody,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancelConfirmNo),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.cancelConfirmYes),
        ),
      ],
    );
    if (confirmed ?? false) await _viewModel.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    // the whole scaffold listens: the app-bar title needs the order id
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final detail = _viewModel.detail;
        final actions = supportActions(
          contacts: detail?.support ?? const SupportContacts.none(),
          message: detail == null
              ? ''
              : l10n.helpWhatsAppMessage(detail.displayId),
          open: widget.onOpenLink,
        );
        final call = actions.call;
        final help = actions.whatsApp;
        return Scaffold(
          appBar: AppAppBar(
            title: detail == null
                ? l10n.ordersTitle
                : l10n.trackingTitle(detail.displayId),
            actions: [
              // the app bar is the one place a customer can reach without
              // scrolling, so both controls are here and in the body
              if (call != null)
                AppIconButton(
                  icon: Icons.call_rounded,
                  label: l10n.supportCall,
                  onTap: call,
                ),
              if (help != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                  child: AppButton(
                    label: l10n.helpLabel,
                    kind: AppButtonKind.secondary,
                    onPressed: help,
                  ),
                ),
            ],
          ),
          body: OrderTrackingBody(
            detail: detail,
            viewModel: _viewModel,
            call: call,
            help: help,
            onCancel: () => _confirmCancel(l10n),
          ),
        );
      },
    );
  }
}
