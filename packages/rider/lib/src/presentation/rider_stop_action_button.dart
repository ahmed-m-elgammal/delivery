import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// One quiet affordance under the line it acts on: an icon, a word and a 48px
/// target.
class StopActionButton extends StatelessWidget {
  const StopActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    // A quiet affordance under the name it acts on: an outlined pill here was
    // as loud as the screen's one action, and two of them sat on the same
    // screen. The icon plus the words plus a 48px target keep it findable.
    // Start-aligned, not centred: a button that floats in the middle of a
    // 320-wide block reads as decoration, and in Arabic it has to sit on the
    // right edge with the text it acts on.
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppButton(
        label: label,
        kind: AppButtonKind.text,
        leading: Icon(icon, size: AppIconSize.meta),
        onPressed: onPressed,
      ),
    ),
  );
}
