import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import 'widgets/address_picker_sheet.dart';

/// The answer that means "add a new address", next to an address id in the
/// sheet's return value. Never shown to the customer.
const String addNewAddressAnswer = AddressPickerSheet.addNew;

/// Opens the saved-address sheet over [context].
///
/// Answers the id of the address the customer picked, [addNewAddressAnswer]
/// when they asked for a new one, or null when they dismissed the sheet. The
/// home header and checkout open the same sheet, so both offer the same list
/// and the same pick.
Future<String?> showAddressPickerSheet(
  BuildContext context, {
  required List<CustomerAddress> addresses,
  String? selectedId,
  bool canAddNew = true,
}) => AppBottomSheet.show<String>(
  context,
  isScrollControlled: true,
  child: AddressPickerSheet(
    addresses: addresses,
    selectedId: selectedId,
    canAddNew: canAddNew,
  ),
);
