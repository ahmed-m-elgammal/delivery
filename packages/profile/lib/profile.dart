/// Public API of the profile module. Other modules import only this file
/// (AGENTS.md rule 1).
library;

export 'l10n/profile_localizations.dart';
export 'src/data/supabase_address_repository.dart';
export 'src/domain/address_repository.dart';
export 'src/domain/address_write_failure.dart';
export 'src/domain/saved_address.dart';
export 'src/presentation/address_write_failure_text.dart';
export 'src/presentation/saved_addresses_screen.dart';
export 'src/presentation/saved_addresses_view_model.dart';
