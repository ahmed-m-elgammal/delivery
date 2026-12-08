import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A check build, never shipped: it opens the pin picker and nothing else, so
/// the CI emulator (.github/workflows/map-check.yml) can prove the map draws,
/// a tap places the pin, and the ODbL credit stays legible in both languages.
/// Built with `flutter build apk -t lib/map_check_main.dart`.
///
/// The language comes from the build (`--dart-define=MAP_CHECK_LOCALE=ar`), not
/// from a switch while the map is live: VectorTileLayer reads its theme when it
/// is created and has no didUpdateWidget, so flipping the locale in a running
/// map would leave the tiles of the previous language on screen and prove
/// nothing either way. One process per language.
const _locale = String.fromEnvironment(
  'MAP_CHECK_LOCALE',
  defaultValue: 'en',
);

void main() => runApp(const _MapCheckApp());

class _MapCheckApp extends StatefulWidget {
  const _MapCheckApp();

  @override
  State<_MapCheckApp> createState() => _MapCheckAppState();
}

class _MapCheckAppState extends State<_MapCheckApp> {

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: Locale(_locale),
      localizationsDelegates: const [
        ...CartLocalizations.localizationsDelegates,
        ...LocationLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CartLocalizations.supportedLocales,
      home: const PinPickerScreen(locationService: _NoFix()),
    );
  }
}

/// The check build has no device permission flow; the map and the credit are
/// what it is here to show.
class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;
}
