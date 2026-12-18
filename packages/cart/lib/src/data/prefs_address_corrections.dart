import 'package:location/location.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/address_corrections.dart';
import '../domain/address_fill.dart';

/// The corrections, on the device, keyed by the coarse cell the pin landed in.
///
/// Small on purpose: one string per cell, written only when the customer
/// corrects a line the form proposed. It is the customer's own words about
/// their own door, so it stays on their phone and is never sent anywhere; the
/// address they save is the one the server stores.
///
/// Two things this deliberately does not do, so nobody has to rediscover them:
/// the cell is a coarse hundred-metre square, so a correction written at one
/// door is offered for any tap inside that square, including a neighbouring
/// building in a dense street; and the key carries no account, so two accounts
/// on the same phone share cells. Both are acceptable for a hint the customer
/// can type over, and both would cost a per-door or per-account key to remove.
class PrefsAddressCorrections implements AddressCorrections {
  static const _prefix = 'address_correction:';

  @override
  Future<String?> lineAt(LocationFix point) async {
    final prefs = await SharedPreferences.getInstance();
    final line = prefs.getString('$_prefix${addressCell(point)}')?.trim();
    return line == null || line.isEmpty ? null : line;
  }

  @override
  Future<void> remember(LocationFix point, String line) async {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix${addressCell(point)}', trimmed);
  }
}
