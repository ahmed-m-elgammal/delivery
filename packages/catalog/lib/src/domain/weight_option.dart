import 'package:flutter/foundation.dart';

/// One amount a shop sells a weighed item in: 125 g, 500 g, 1 kg
/// (`weight_options`, 0004:51-59). The vendor sets them; the customer picks
/// one, and the server prices the line from the kilo price and the grams
/// (0369). Nothing in the app works a weighed price out itself.
@immutable
class WeightOption {
  const WeightOption({required this.id, required this.grams});

  /// `weight_options.id`. A line names this, never a number of grams, so a
  /// phone cannot invent an amount the shop does not sell.
  final String id;

  /// The amount in grams, as the vendor wrote it.
  final int grams;
}

/// An amount written the way both languages read it: whole kilos as kilos
/// ("1 kg", "1 كجم"), everything else in grams ("500 g", "500 جم"). The digits
/// stay Western in both languages (Ali's rule), which is the localization's job,
/// not this one's.
@immutable
class WeightAmount {
  const WeightAmount({required this.value, required this.isKilograms});

  final int value;
  final bool isKilograms;
}

/// The way to write [grams]: a whole number of kilos is said in kilos, so a
/// customer reads "1 kg" and not "1000 g". A weight that is not whole kilos
/// (1250 g) stays in grams rather than becoming "1.25 kg", because the shop
/// wrote grams and the app does not invent a decimal.
WeightAmount weightAmountFor(int grams) =>
    grams >= 1000 && grams % 1000 == 0
        ? WeightAmount(value: grams ~/ 1000, isKilograms: true)
        : WeightAmount(value: grams, isKilograms: false);
