/// Public API of the notifications module. Other modules import only this file
/// (AGENTS.md rule 1).
library;

export 'l10n/notifications_localizations.dart';
export 'src/data/firebase_push_gateway.dart';
export 'src/data/supabase_device_token_registry.dart';
export 'src/domain/device_token_registry.dart';
export 'src/domain/push_gateway.dart';
export 'src/domain/push_message.dart';
export 'src/domain/push_permission.dart';
export 'src/domain/push_service.dart';
export 'src/presentation/push_host.dart';
export 'src/presentation/push_prompt_host.dart';
export 'src/presentation/push_prompt_view_model.dart';
export 'src/presentation/push_status_line.dart';
