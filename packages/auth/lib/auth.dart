/// Marketak auth feature module (AGENTS.md rule 1): login/signup.
library;

export 'l10n/auth_localizations.dart';
export 'src/data/apple_id_token_exchange.dart';
export 'src/data/apple_id_token_source.dart';
export 'src/data/auth_backend.dart';
export 'src/data/auth_config.dart';
export 'src/data/google_id_token_source.dart';
export 'src/data/provider_availability.dart';
export 'src/data/restored_session.dart';
export 'src/data/unavailable_auth_gateway.dart';
export 'src/data/supabase_auth_backend.dart';
export 'src/data/supabase_auth_gateway.dart';
export 'src/domain/auth_exceptions.dart';
export 'src/domain/auth_gateway.dart';
export 'src/presentation/login_screen.dart';
export 'src/presentation/login_view_model.dart';
