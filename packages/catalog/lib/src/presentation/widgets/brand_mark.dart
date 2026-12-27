import 'package:flutter/material.dart';
import 'package:shared_ui/shared_ui.dart';

/// The Speed M brand mark, tinted like any nav icon (Ali 52472429: the Home
/// tab is the brand mark, Talabat-style).
///
/// It is its own widget so the home screen's build does not carry an asset
/// loader twice, once for the selected tab and once for the rest.
class BrandMarkIcon extends StatelessWidget {
  const BrandMarkIcon({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/marketak_mark.png',
    package: 'shared_ui',
    width: AppIconSize.headerAction,
    height: AppIconSize.headerAction,
    color: color,
  );
}
