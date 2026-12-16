import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A check build, never shipped: it opens the pin picker and nothing else, so
/// the CI emulator (.github/workflows/map-check.yml) can prove the map draws,
/// a tap places the pin, and the ODbL credit stays legible in both languages.
/// Built with `flutter build apk -t lib/map_check_main.dart`.
///
/// The language comes from the build (`--dart-define=MAP_CHECK_LOCALE=ar`) so
/// each run is a cold start in one language, which is what a customer's first
/// view actually is. A live switch would re-theme the map too (the composite
/// layer rebuilds when the theme id differs), but it tests a path nobody takes
/// on first open.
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
      home: const _CheckHome(),
    );
  }
}

/// The point the check build opens the map on, as "lat,lon" from the run
/// (--dart-define=MAP_CHECK_CENTRE=...). The build names no place itself: a
/// check that opened on a coordinate written into the code would prove the map
/// draws at a place nobody chose.
const _centreText = String.fromEnvironment('MAP_CHECK_CENTRE');

/// The check build has no device permission flow; the map and the credit are
/// what it is here to show.
class _NoFix implements LocationService {
  const _NoFix();

  @override
  Future<LocationFix?> currentFix() async => null;

  /// The position a phone would already know, which here is the run's own
  /// point: the picker asks for it on open, exactly as it does on a phone.
  @override
  Future<LocationFix?> lastKnownFix() async =>
      LocationFix.tryParse(_centreText);
}

/// Opens the picker once and then shows a flat screen for the point that came
/// back, so the emulator run can prove a confirm tap actually returned a point:
/// a map still fading its tiles changes pixels on its own, a flat screen does
/// not, so "the frame changed and then held still" is the assertion.
class _CheckHome extends StatefulWidget {
  const _CheckHome();

  @override
  State<_CheckHome> createState() => _CheckHomeState();
}

class _CheckHomeState extends State<_CheckHome> {
  LocationFix? _chosen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final fix = await Navigator.of(context).push<LocationFix>(
        MaterialPageRoute<LocationFix>(
          builder: (_) => const PinPickerScreen(locationService: _NoFix()),
        ),
      );
      if (mounted && fix != null) setState(() => _chosen = fix);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_chosen == null) return const ColoredBox(color: AppColors.surface);
    return const ColoredBox(color: AppColors.primary);
  }
}
