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

  /// A row rule refused the write: one of the four constraints on `addresses`
  /// (0086, 0156, 0173, 0175), so support has to repair the row.
  static const blocked = 'blocked';

  /// The address was deleted and choosing a new default behind it was not, so
  /// the customer is told which half happened instead of "that did not go
  /// through" over a list that no longer holds the address.
  static const defaultAfterDelete = 'default_after_delete';

  /// The delete landed and the session ended before a new default was picked,
  /// so the customer has to sign in before the advice can be followed.
  static const deleteSignedOut = 'delete_signed_out';

  /// Anything else: offline, or a refusal this build cannot name.
  static const failed = 'failed';

  @override
  String toString() => 'AddressWriteFailure($code)';
}
