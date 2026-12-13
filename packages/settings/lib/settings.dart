/// Public API of the settings module. Other modules import only this file
/// (AGENTS.md rule 1).
library;

export 'l10n/settings_localizations.dart';
export 'src/data/supabase_settings_repository.dart';
export 'src/domain/account_profile.dart';
export 'src/domain/last_order_info.dart';
export 'src/domain/profile_save_failure.dart';
export 'src/domain/settings_data.dart';
export 'src/domain/settings_repository.dart';
export 'src/presentation/profile_edit_screen.dart';
export 'src/presentation/profile_edit_view_model.dart';
export 'src/presentation/settings_screen.dart';
export 'src/presentation/settings_view_model.dart';
export 'src/presentation/widgets/settings_footer.dart';
export 'src/presentation/widgets/settings_icon_badge.dart';
export 'src/presentation/widgets/settings_legal_section.dart';
export 'src/presentation/widgets/settings_row.dart';
