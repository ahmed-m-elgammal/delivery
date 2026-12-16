import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import 'rider_request_view_model.dart';

/// The access code field on the become-a-rider screen (0204): a code the team
/// gives out, with a number of uses and an expiry, for the case where nobody is
/// free to answer a request.
///
/// It owns its controller, because a text field owns its cursor; the value lives
/// in the view model, which is what sends it. A build with no backend draws
/// nothing at all, which is every build before this one.
class RiderCodeField extends StatefulWidget {
  const RiderCodeField({required this.viewModel, super.key});

  final RiderRequestViewModel viewModel;

  @override
  State<RiderCodeField> createState() => _RiderCodeFieldState();
}

class _RiderCodeFieldState extends State<RiderCodeField> {
  final _controller = TextEditingController();

  @override
  void didUpdateWidget(RiderCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // an accepted code is emptied in the model, and the field follows it
    if (widget.viewModel.code.isEmpty && _controller.text.isNotEmpty) {
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.viewModel.canUseCode) return const SizedBox.shrink();
    final l10n = RiderLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xl),
        Text(l10n.riderRequestCodeSection, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          label: l10n.riderRequestCodeLabel,
          controller: _controller,
          onChanged: widget.viewModel.setCode,
          // a code reads left to right inside an Arabic screen too
          textDirection: TextDirection.ltr,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.riderRequestCodeSubmit,
          kind: AppButtonKind.secondary,
          loading: widget.viewModel.redeeming,
          onPressed: widget.viewModel.canRedeem ? widget.viewModel.redeem : null,
        ),
      ],
    );
  }
}
