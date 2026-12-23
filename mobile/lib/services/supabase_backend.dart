import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_backend.dart';
import 'sync_rules.dart';

/// Accounts with Supabase: sign-in by emailed code, data in the
/// sync_entries table of supabase/sync-v2.sql. Row level security keeps each
/// person to their rows.
class SupabaseBackend implements AccountBackend {
  /// People sign in with a code only. Without this, a link made by a stranger
  /// could sign them in to the stranger's account, and the app would save
  /// their basket and history there.
  static const authOptions =
      FlutterAuthClientOptions(detectSessionInUri: false);

  SupabaseClient get _client => Supabase.instance.client;
  GoTrueClient get _auth => _client.auth;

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
  Future<SyncPage> pullChanges(int since, {required int limit}) async {
    final rows = await _client
        .from('sync_entries')
        .select('kind,key,value,rev,writer,folded')
        .gt('rev', since)
        .order('rev', ascending: true)
        .limit(limit);
    return SyncPage([
      for (final r in rows)
        if (_entry(r) case final e?) e
    ], rows.isEmpty ? null : (rows.last['rev'] as num).toInt());
  }

  @override
  Future<List<SyncEntry>> pushChanges(List<SyncChange> changes) async {
    final rows = await _client.rpc<List<dynamic>>('sync_push', params: {
      'changes': [for (final c in changes) c.toJson()]
    });
    return [
      for (final r in rows)
        if (_entry(r as Map<String, dynamic>) case final e?) e
    ];
  }

  @override
  Future<List<SyncEntry>> clearAccount(ClearScope scope) async {
    final rows = await _client.rpc<List<dynamic>>('sync_clear', params: {
      'seen': scope.seen,
      'age': scope.age.inMicroseconds / Duration.microsecondsPerSecond,
      'device': scope.device,
    });
    return [
      for (final r in rows)
        if (_entry(r as Map<String, dynamic>) case final e?) e
    ];
  }

  /// One row as the server sends it. Null, and left out, when its kind or
  /// value isn't one this app version knows.
  static SyncEntry? _entry(Map<String, dynamic> row) {
    final kind = SyncKind.values.asNameMap()[row['kind']];
    final value = row['value'];
    if (kind == null || (value != null && value is! Map<String, dynamic>)) {
      debugPrint('Skipped an account row: ${row['kind']} ${row['key']}');
      return null;
    }
    return SyncEntry(kind, row['key'] as String, value as Map<String, dynamic>?,
        (row['rev'] as num).toInt(),
        writer: row['writer'] as String?, folded: row['folded'] != null);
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
