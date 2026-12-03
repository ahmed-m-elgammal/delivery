import 'package:auth/auth.dart';
import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

import 'features/splash/splash_screen.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MarketakApp());
}

/// Login/signup; both outcomes land on the customer home.
Widget _login() {
  return LoginScreen(
    onContinue: (context, _) => Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        // fixture repository until the backend lands (perf audit 6:
        // injected at the composition root, never a hidden default)
        builder: (_) => const HomeScreen(
          repository: FakeCatalogRepository(),
          ordersRepository: FakeCatalogRepository(),
        ),
      ),
    ),
  );
}

class MarketakApp extends StatelessWidget {
  const MarketakApp({super.key, this.locale, this.theme});

  /// Test hook; null uses the device locale.
  final Locale? locale;

  /// Test hook so previews render with real brand fonts; null uses the
  /// brand light theme.
  final ThemeData? theme;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: locale,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: theme ?? AppTheme.light(),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...AuthLocalizations.localizationsDelegates,
        ...CatalogLocalizations.localizationsDelegates,
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: SplashScreen(destination: _login()),
    );
  }
}
