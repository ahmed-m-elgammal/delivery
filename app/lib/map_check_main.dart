import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:location/location.dart';

/// A check build, never shipped: it opens the map and nothing else, so the CI
/// emulator (.github/workflows/map-check.yml) can prove the map draws and a tap
/// drops the pin. Built with `flutter build apk -t lib/map_check_main.dart`.
void main() => runApp(const _MapCheckApp());

class _MapCheckApp extends StatefulWidget {
  const _MapCheckApp();

  @override
  State<_MapCheckApp> createState() => _MapCheckAppState();
}

class _MapCheckAppState extends State<_MapCheckApp> {
  LocationFix? _pin;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: Scaffold(
        body: PinMap(
          pin: _pin,
          onPinChanged: (fix) => setState(() => _pin = fix),
          unavailable: const Center(child: Icon(Icons.map_outlined)),
        ),
      ),
    );
  }
}
