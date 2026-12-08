import 'dart:async';

import 'package:cart/cart.dart';
import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// A check build, never shipped: it opens the pin picker and nothing else, so
/// the CI emulator (.github/workflows/map-check.yml) can prove the map draws,
/// a tap places the pin, and the ODbL credit stays legible in both languages.
/// Built with `flutter build apk -t lib/map_check_main.dart`.
///
/// The language flips on its own after [switchAfter] because the emulator run
/// drives taps and screenshots, not menus: the same run has to end with an
/// Arabic frame without a second emulator boot.
void main() => runApp(const _MapCheckApp());

class _MapCheckApp extends StatefulWidget {
  const _MapCheckApp();

  @override
  State<_MapCheckApp> createState() => _MapCheckAppState();
}

class _MapCheckAppState extends State<_MapCheckApp> {
  static const switchAfter = AppDuration.mapCheckLocaleSwitch;
  Locale _locale = const Locale('en');
  Timer? _switch;

  @override
  void initState() {
    super.initState();
    _switch = Timer(switchAfter, () {
      if (mounted) setState(() => _locale = const Locale('ar'));
    });
  }

  @override
  void dispose() {
    _switch?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: _locale,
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
