import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/basket.dart';
import 'account_backend.dart';
import 'basket_store.dart';

/// Accounts with Supabase: sign-in by emailed code, data in the tables of
/// supabase/schema.sql. Row level security keeps each person to their rows.
class SupabaseBackend implements AccountBackend {
  /// People sign in with a code only. Without this, a link made by a stranger
  /// could sign them in to the stranger's account, and the app would save
  /// their basket and history there.
  static const authOptions =
      FlutterAuthClientOptions(detectSessionInUri: false);

  SupabaseClient get _client => Supabase.instance.client;
  GoTrueClient get _auth => _client.auth;

  String get _userId => _auth.currentUser!.id;

  @override
  String? get currentEmail => _auth.currentUser?.email;

  @override
  Stream<String?> get emailChanges =>
      _auth.onAuthStateChange.map((state) => state.session?.user.email);

  @override
  Future<void> sendCode(String email) =>
      _guard(() => _auth.signInWithOtp(email: email, shouldCreateUser: true));

  @override
  Future<void> verifyCode(String email, String code) => _guard(
      () => _auth.verifyOTP(email: email, token: code, type: OtpType.email));

  /// Supabase removes the session from this device first and then tells the
  /// server. Without a connection only the second part fails, and the person
  /// is signed out here all the same.
  @override
  Future<void> signOut() async {
    try {
      await _auth
          .signOut(scope: SignOutScope.local)
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      if (_auth.currentSession != null) rethrow;
      debugPrint('The server was not told about the sign-out: $e');
    }
  }

  @override
  Future<void> deleteAccount() async {
    await _client.rpc<void>('delete_my_account');
    await signOut();
  }

  @override
  Future<CloudData> pull() async {
    final state = await _client.from('user_state').select().maybeSingle();
    final carts = await _client.from('saved_carts').select();
    return CloudData(
      basket: [
        for (final i in (state?['basket'] as List?) ?? const [])
          BasketItem.fromJson(i as Map<String, dynamic>)
      ],
      history: [
        for (final r in (state?['history'] as List?) ?? const [])
          ScanRecord.fromJson(r as Map<String, dynamic>)
      ],
      country: state?['country'] as String?,
      changedAt: DateTime.tryParse(state?['updated_at'] as String? ?? ''),
      savedCarts: [for (final c in carts) SavedCart.fromJson(c)],
    );
  }

  @override
  Future<void> pushState(CloudData data) => _client.from('user_state').upsert({
        'user_id': _userId,
        'basket': [for (final i in data.basket) i.toJson()],
        'history': [for (final r in data.history) r.toJson()],
        'country': data.country,
        'updated_at':
            (data.changedAt ?? DateTime.now()).toUtc().toIso8601String(),
      });

  @override
  Future<void> upsertCarts(List<SavedCart> carts) async {
    if (carts.isEmpty) return;
    await _client.from('saved_carts').upsert([
      for (final c in carts) {...c.toJson(), 'user_id': _userId}
    ]);
  }

  @override
  Future<void> deleteCarts(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client.from('saved_carts').delete().inFilter('id', ids);
  }

  /// Turns Supabase's errors into short messages.
  static Future<void> _guard(Future<Object?> Function() action) async {
    try {
      await action();
    } on AuthRetryableFetchException catch (e) {
      debugPrint('Sign-in failed: ${e.message} (${e.statusCode})');
      // gotrue uses this both for no connection (no status) and for errors
      // on Supabase's side (5xx), such as the email not being sent.
      if (e.statusCode != null) {
        throw const AccountError(
            'Something went wrong on our side, so we couldn\'t send or check '
            'your code. Please try again in a few minutes.');
      }
      throw const AccountError(
          'Couldn\'t reach the server. Check your connection and try again.');
    } on AuthException catch (e) {
      final code = e.code ?? '';
      if (e.statusCode == '429' || code.contains('rate_limit')) {
        throw const AccountError(
            'Too many tries. Please wait a minute and try again.');
      }
      if (code == 'otp_expired' || code.contains('invalid')) {
        throw const AccountError(
            'That code is wrong or has expired. Check it, or ask for a new '
            'one.');
      }
      debugPrint('Sign-in failed: ${e.message} (${e.code})');
      throw const AccountError('Couldn\'t sign in. Please try again.');
    } catch (e) {
      if (e is AccountError) rethrow;
      throw const AccountError(
          'Couldn\'t reach the server. Check your connection and try again.');
    }
  }
}
