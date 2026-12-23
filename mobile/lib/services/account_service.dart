import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'account_backend.dart';
import 'basket_store.dart';
import 'sync_rules.dart';

/// Whether the account is up to date with this device.
enum SyncStatus { idle, syncing, synced, failed }

/// The optional account: signing in by emailed code, and keeping the
/// account and this device's [BasketStore] the same.
///
/// Sync works row by row (see sync_rules.dart). Each round fetches the rows
/// that changed in the account since the last round, when needed, and then
/// sends the rows that changed here. One round runs at a time. A failed
/// round is tried again by itself, sooner after a change here.
///
/// Without a backend (no Supabase settings in the build) [available] is
/// false and the app works without accounts, as before.
class AccountService extends ChangeNotifier {
  AccountService(this._store, this._backend);

  final BasketStore _store;
  final AccountBackend? _backend;
  StreamSubscription<String?>? _authChanges;
  Timer? _pushTimer;
  Timer? _retryTimer;
  Duration? _nextRetry;
  bool _listening = false;

  /// The round in progress, and whether another must follow it.
  Future<void>? _running;
  bool _again = false;

  /// Whether the next round fetches the account's changes first: after
  /// signing in, at start, and until a fetch succeeds.
  bool _needsPull = true;

  /// Counts up when someone signs out, so work that was still running for them
  /// leaves this device alone.
  int _session = 0;

  /// The account's data being put on this device.
  Future<void>? _applying;

  bool get available => _backend != null;

  String? get email => _backend?.currentEmail;

  bool get signedIn => email != null;

  SyncStatus _status = SyncStatus.idle;
  SyncStatus get status => _status;

  /// How long to wait after a change before saving it to the account, so a
  /// few quick taps are sent together.
  @visibleForTesting
  static Duration pushDelay = const Duration(milliseconds: 800);

  /// How long to wait before the first try again after a failed sync. Each
  /// further failure doubles it, up to [_maxRetryDelay].
  @visibleForTesting
  static Duration retryDelay = const Duration(seconds: 2);
  static const _maxRetryDelay = Duration(minutes: 1);

  /// Rows asked for per request. PostgREST sends at most 1000.
  static const pageSize = 1000;

  /// The date, for folding past years; replaceable in tests.
  @visibleForTesting
  DateTime Function() now = DateTime.now;

  /// Call once at start: syncs when a session from an earlier visit exists.
  Future<void> start() async {
    final backend = _backend;
    if (backend == null) return;
    _authChanges = backend.emailChanges.listen((_) => notifyListeners());
    if (signedIn) await _beginSync();
  }

  Future<void> sendCode(String email) => _backend!.sendCode(email.trim());

  Future<void> verifyCode(String email, String code) async {
    await _backend!.verifyCode(email.trim(), code.trim());
    notifyListeners();
    await _beginSync();
  }

  /// Tries again after a failed sync.
  Future<void> retry() {
    _needsPull = true;
    return _sync();
  }

  Future<void> _beginSync() {
    _needsPull = true;
    _startListening();
    return _sync();
  }

  /// How long signing out waits for the last changes to be saved.
  static const _saveTimeout = Duration(seconds: 10);

  /// Signs out and removes the account's data from this device, so the
  /// next person using it doesn't see it. It stays in the account.
  ///
  /// Throws [UnsavedChanges], still signed in and with everything in place,
  /// when this device has changes that couldn't be saved. With
  /// [discardUnsaved] those are lost.
  Future<void> signOut({bool discardUnsaved = false}) async {
    if (!discardUnsaved) {
      _pushTimer?.cancel();
      if (_store.hasUnsavedChanges) {
        await _sync().timeout(_saveTimeout, onTimeout: () {});
      }
      if (_store.hasUnsavedChanges) throw const UnsavedChanges();
    }
    _stopTimers();
    _stopListening();
    await _backend!.signOut();
    await _leaveDevice();
  }

  /// Empties this device after its person has signed out.
  Future<void> _leaveDevice() async {
    _session++;
    // If that failed, there is nothing to wait for.
    await _applying?.catchError((_) {});
    await _store.clearAll(forgetAccount: true);
    _status = SyncStatus.idle;
    notifyListeners();
  }

  /// "Clear my data": empties this device and, when signed in, the account.
  /// Without a connection, the account is emptied at a later sync.
  Future<void> clearData() => _store.clearAll(inAccount: signedIn);

  /// Deletes the account with everything in it, and this device's data.
  Future<void> deleteAccount() async {
    final wasListening = _listening;
    _stopListening();
    _stopTimers();
    try {
      await _backend!.deleteAccount();
    } catch (_) {
      // The account is still there, so keep saving to it.
      if (wasListening) {
        _startListening();
        _onStoreChanged();
      }
      rethrow;
    }
    await _leaveDevice();
  }

  /// Runs a round, or, while one runs, asks for another after it.
  Future<void> _sync() {
    if (_running case final running?) {
      _again = true;
      return running;
    }
    late final Future<void> run;
    run = () async {
      try {
        do {
          _again = false;
          await _round();
        } while (_again);
      } finally {
        if (identical(_running, run)) _running = null;
      }
    }();
    return _running = run;
  }

  Future<void> _round() async {
    final backend = _backend!;
    final session = _session;
    if (!signedIn) return;
    _retryTimer?.cancel();
    _setStatus(SyncStatus.syncing);
    try {
      if (_needsPull) {
        // A session can end by itself and leave the last person's data here.
        final email = backend.currentEmail!;
        if (_store.owner != null && _store.owner != email) {
          await _store.clearAll(forgetAccount: true);
        }
        if (session != _session) return;
        await _store.setOwner(email);
      }
      // Before any fetch, and only once the rows here are this person's.
      if (_store.clearScope case final scope?) {
        final cleared = await backend.clearAccount(scope);
        if (session != _session) return;
        await (_applying = _store.applyCleared(cleared));
        if (session != _session) return;
      }
      final fetch = _needsPull;
      if (fetch) {
        if (!await _pull(backend, session)) return;
        _needsPull = false;
      }
      // Cleared during this round: the next one clears the account before it
      // sends anything.
      if (_store.clearPending) _again = true;
      final changes = _store.clearPending
          ? const <SyncChange>[]
          : await _store.pendingChanges();
      if (changes.isNotEmpty) {
        final stored = await backend.pushChanges(changes);
        if (session != _session) return;
        final applied = _applying = _store.applyPushed(changes, stored);
        final differed = await applied;
        if (session != _session) return;
        // The server kept other values, so fetch what else changed with
        // them, such as a past year's total. Deleting a cart that the server
        // had folded changes that total too.
        final deletedCart =
            changes.any((c) => c.kind == SyncKind.cart && c.value == null);
        if ((differed || deletedCart) && !await _pull(backend, session)) {
          return;
        }
        // Changed again meanwhile.
        if (_store.hasPendingChanges) _again = true;
      }
      // Only after the changes here were sent: a cart deleted here must not
      // be counted in its year's total.
      final today = now();
      if (fetch && !_store.clearPending && _store.shouldAskArchive(today)) {
        // Folds the past years' carts and scans in the account.
        await backend.pushChanges(const []);
        if (session != _session) return;
        await _store.markArchiveAsked(today);
        if (!await _pull(backend, session)) return;
      }
      _nextRetry = null;
      _setStatus(SyncStatus.synced);
    } catch (e) {
      if (session != _session) return;
      debugPrint('Account sync failed: $e');
      _again = false;
      _setStatus(SyncStatus.failed);
      _scheduleRetry();
    }
  }

  /// Fetches the rows that changed in the account, all pages, and puts them
  /// on this device. False when the person signed out meanwhile.
  Future<bool> _pull(AccountBackend backend, int session) async {
    var since = _store.syncCursor;
    final entries = <SyncEntry>[];
    while (true) {
      final page = await backend.pullChanges(since, limit: pageSize);
      if (session != _session) return false;
      final last = page.lastRev;
      if (last == null) break;
      entries.addAll(page.entries);
      since = last;
    }
    await (_applying = _store.applyPulled(entries, since));
    return session == _session;
  }

  void _scheduleRetry() {
    if (!signedIn) return;
    final delay = _nextRetry ?? retryDelay;
    _nextRetry = Duration(
        microseconds:
            min(delay.inMicroseconds * 2, _maxRetryDelay.inMicroseconds));
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, retry);
  }

  void _startListening() {
    if (_listening) return;
    _store.addListener(_onStoreChanged);
    _listening = true;
  }

  void _stopListening() {
    if (!_listening) return;
    _store.removeListener(_onStoreChanged);
    _listening = false;
  }

  void _stopTimers() {
    _pushTimer?.cancel();
    _retryTimer?.cancel();
    _nextRetry = null;
  }

  void _onStoreChanged() {
    if (!_store.hasPendingChanges) return;
    _pushTimer?.cancel();
    _pushTimer = Timer(pushDelay, _sync);
  }

  void _setStatus(SyncStatus status) {
    if (_status == status) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopTimers();
    _authChanges?.cancel();
    _stopListening();
    super.dispose();
  }
}
