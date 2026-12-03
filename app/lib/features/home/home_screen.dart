import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/app_localizations.dart';

/// Placeholder home until the real home screen lands (screen order per
/// Telegram 52201666). Kept minimal on purpose.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appName)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(l10n.welcome),
            AppButton(label: l10n.appName, onPressed: () {}),
          ],
        ),
      ),
    );
  }
}
