import '../models/basket.dart';
import 'basket_store.dart';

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

  Future<CloudData> pull();
  Future<void> pushState(CloudData data);
  Future<void> upsertCarts(List<SavedCart> carts);
  Future<void> deleteCarts(List<String> ids);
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
