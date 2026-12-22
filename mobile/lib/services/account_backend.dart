import 'sync_rules.dart';

/// What [AccountService] needs from the account server. One real version
/// ([SupabaseBackend]); tests use a fake.
abstract class AccountBackend {
  /// The signed-in person's email address, or null.
  String? get currentEmail;

  /// The email address each time someone signs in or out.
  Stream<String?> get emailChanges;

  /// Emails a one-time sign-in code. Creates the account the first time.
  Future<void> sendCode(String email);

  /// Signs in with the emailed code. Throws [AccountError] when it's wrong.
  Future<void> verifyCode(String email, String code);

  Future<void> signOut();

  /// Deletes the account and everything in it, then signs out.
  Future<void> deleteAccount();

  /// The account's rows with a rev above [since], oldest first, at most
  /// [limit] of them. The server may send fewer than [limit] even when more
  /// follow; only an empty page means that nothing newer is there.
  Future<SyncPage> pullChanges(int since, {required int limit});

  /// Writes [changes] in one request, and folds the carts and scans of past
  /// years. Returns the stored rows for the changed keys. With no changes it
  /// only folds past years.
  Future<List<SyncEntry>> pushChanges(List<SyncChange> changes);

  /// Marks the rows of the account that [scope] covers as deleted, in one
  /// step, rows this app version can't read included. Returns those rows,
  /// with their new revs.
  Future<List<SyncEntry>> clearAccount(ClearScope scope);
}

/// Signing out now would lose changes that only this device has.
class UnsavedChanges implements Exception {
  const UnsavedChanges();
}

/// Why signing in didn't work, in words for the person.
class AccountError implements Exception {
  const AccountError(this.message);
  final String message;

  @override
  String toString() => message;
}
