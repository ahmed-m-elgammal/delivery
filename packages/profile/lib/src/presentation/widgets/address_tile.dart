import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/profile_localizations.dart';
import '../../domain/saved_address.dart';

/// One saved address: label, line, phone, a Default badge, and the actions.
class AddressTile extends StatelessWidget {
  const AddressTile({
    required this.address,
    required this.enabled,
    required this.onMakeDefault,
    required this.onDelete,
    super.key,
  });

  final SavedAddress address;
  final bool enabled;
  final VoidCallback onMakeDefault;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = ProfileLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final phone = address.phone;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  address.label ?? l10n.addressNoLabel,
                  style: textTheme.titleMedium,
                ),
              ),
              if (address.isDefault)
                AppStatusPill(
                  label: l10n.defaultBadge,
                  tone: AppStatusTone.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          AppBidiText(address.line, style: textTheme.bodyMedium),
          if (phone != null && phone.isNotEmpty)
            Text(
              phone,
              textDirection: TextDirection.ltr,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (!address.isDefault)
                TextButton(
                  onPressed: enabled ? onMakeDefault : null,
                  child: Text(l10n.makeDefault),
                ),
              const Spacer(),
              TextButton(
                onPressed: enabled ? onDelete : null,
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(l10n.deleteAddress),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
