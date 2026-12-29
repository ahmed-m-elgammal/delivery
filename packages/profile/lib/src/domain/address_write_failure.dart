/// Why a saved address could not be deleted or made the default, in the
/// backend's own terms rather than as prose.
///
/// The repository used to let the raw exception through and the screen answered
/// every cause with "That did not go through. Try again.", which told the
/// customer nothing about a session that had ended, a default another phone set
/// at the same moment, or a row the line rule (0086) will not let the database
/// update.
class AddressWriteFailure implements Exception {
  const AddressWriteFailure(this.code);

  /// One of the constants below.
  final String code;

  /// The session ended, or the row is not this customer's any more.
  static const notSignedIn = 'not_signed_in';

  /// Another phone set a different default between this write's two statements
  /// (`addresses_one_default`, 0037).
  static const conflict = 'conflict';

  /// The row cannot be written at all: the database refuses it on a row rule
  /// (0086 `addresses_line_is_an_address`), so support has to repair it.
  static const blocked = 'blocked';

  /// Anything else: offline, or a refusal this build cannot name.
  static const failed = 'failed';

  @override
  String toString() => 'AddressWriteFailure($code)';
}
