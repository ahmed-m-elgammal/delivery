import 'package:material_ui/material_ui.dart';

/// Shadow tokens for floating surfaces that need a subtle lift off the map.
abstract final class AppShadow {
  static const List<BoxShadow> mapLabel = [
    BoxShadow(color: Color(0x1F1C1917), blurRadius: 6, offset: Offset(0, 2)),
  ];
}
