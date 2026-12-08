import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

enum RiderNoticeTone { warning, success }

/// One line with an icon: the shape every refusal, warning and confirmation on
/// the rider's screens takes, so the rule reads the same on each. The icon
/// carries the state next to the words, never colour alone.
class RiderNotice extends StatelessWidget {
  const RiderNotice({
    required this.message,
    this.tone = RiderNoticeTone.warning,
    super.key,
  });

  final String message;
  final RiderNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final warning = tone == RiderNoticeTone.warning;
    final fill = warning ? AppColors.warningSoft : AppColors.successSoft;
    final ink = warning ? AppColors.onWarningSoft : AppColors.onSuccessSoft;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.fieldBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              warning ? Icons.warning_amber_rounded : Icons.check_circle,
              color: ink,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
