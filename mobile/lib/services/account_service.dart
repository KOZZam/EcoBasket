import 'dart:async';

import 'package:flutter/foundation.dart';

import 'account_backend.dart';
import 'basket_store.dart';

/// Whether the account is up to date with this device.
enum SyncStatus { idle, syncing, synced, failed }

/// The optional account: signing in by emailed code, and keeping the
/// account and this device's [BasketStore] the same.
///
/// Without a backend (no Supabase settings in the build) [available] is
/// false and the app works without accounts, as before.
class AccountService extends ChangeNotifier {
  AccountService(this._store, this._backend);

  final BasketStore _store;
  final AccountBackend? _backend;
  StreamSubscription<String?>? _authChanges;
  Timer? _pushTimer;
  Future<void>? _pushing;
  bool _listening = false;

  /// Counts up when someone signs out, so work that was still running for them
  /// leaves this device alone.
  int _session = 0;

  /// The account's data being put on this device.
  Future<void>? _applying;

  /// Cart ids the account has, as far as this device knows.
  Set<String> _known = {};

  bool get available => _backend != null;

  String? get email => _backend?.currentEmail;

  bool get signedIn => email != null;

  SyncStatus _status = SyncStatus.idle;
  SyncStatus get status => _status;

  /// How long to wait after a change before saving it to the account, so a
  /// few quick taps are sent together.
  @visibleForTesting
  static Duration pushDelay = const Duration(milliseconds: 800);

  /// Call once at start: syncs when a session from an earlier visit exists.
  Future<void> start() async {
    final backend = _backend;
    if (backend == null) return;
    _authChanges = backend.emailChanges.listen((_) => notifyListeners());
    if (signedIn) await _syncAfterSignIn();
  }

  Future<void> sendCode(String email) => _backend!.sendCode(email.trim());

  Future<void> verifyCode(String email, String code) async {
    await _backend!.verifyCode(email.trim(), code.trim());
    notifyListeners();
    await _syncAfterSignIn();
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
      await _saveEverything().timeout(_saveTimeout, onTimeout: () {});
      if (_store.hasUnsavedChanges) throw const UnsavedChanges();
    }
    _pushTimer?.cancel();
    _stopListening();
    await _backend!.signOut();
    await _leaveDevice();
  }

  /// Sends what the account doesn't have yet, also after a failed save.
  Future<void> _saveEverything() async {
    await _flush();
    if (_store.hasUnsavedChanges && _listening) await _push();
  }

  /// Empties this device after its person has signed out.
  Future<void> _leaveDevice() async {
    _session++;
    // If that failed, there is nothing to wait for.
    await _applying?.catchError((_) {});
    await _store.clearAll(forgetAccount: true);
    _known = {};
    _status = SyncStatus.idle;
    notifyListeners();
  }

  /// Deletes the account with everything in it, and this device's data.
  Future<void> deleteAccount() async {
    final wasListening = _listening;
    _stopListening();
    _pushTimer?.cancel();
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

  /// Tries again after a failed sync.
  Future<void> retry() => _syncAfterSignIn();

  Future<void> _syncAfterSignIn() async {
    final backend = _backend!;
    final session = _session;
    _setStatus(SyncStatus.syncing);
    try {
      // A session can end by itself and leave the last person's data here.
      final email = backend.currentEmail!;
      if (_store.owner != null && _store.owner != email) {
        await _store.clearAll(forgetAccount: true);
      }
      if (session != _session) return;
      await _store.setOwner(email);
      final remote = await backend.pull();
      if (session != _session) return;
      _known = {for (final c in remote.savedCarts) c.id};
      await (_applying = _store.applyRemote(remote));
      if (session != _session) return;
      _startListening();
      await _push();
    } catch (e) {
      if (session != _session) return;
      debugPrint('Account sync failed: $e');
      _setStatus(SyncStatus.failed);
    }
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

  void _onStoreChanged() {
    _pushTimer?.cancel();
    _pushTimer = Timer(pushDelay, () => _push());
  }

  /// Sends any change waiting to go out now.
  Future<void> _flush() async {
    if (_pushTimer?.isActive ?? false) {
      _pushTimer!.cancel();
      await _push();
    }
    await _pushing;
  }

  /// Makes the account match this device.
  Future<void> _push() async {
    // One at a time; a change during a push is sent right after it.
    while (_pushing != null) {
      await _pushing;
    }
    final session = _session;
    final done = Completer<void>();
    _pushing = done.future;
    try {
      final backend = _backend!;
      final data = _store.cloudData;
      final ids = {for (final c in data.savedCarts) c.id};
      _setStatus(SyncStatus.syncing);
      await backend.pushState(data);
      await backend.upsertCarts([
        for (final c in data.savedCarts)
          if (!_known.contains(c.id)) c
      ]);
      await backend.deleteCarts([
        for (final id in _known)
          if (!ids.contains(id)) id
      ]);
      if (session != _session) return;
      _known = ids;
      await _store.markSaved(ids, data.changedAt);
      _setStatus(SyncStatus.synced);
    } catch (e) {
      if (session != _session) return;
      debugPrint('Saving to the account failed: $e');
      _setStatus(SyncStatus.failed);
    } finally {
      _pushing = null;
      done.complete();
    }
  }

  void _setStatus(SyncStatus status) {
    if (_status == status) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _pushTimer?.cancel();
    _authChanges?.cancel();
    _stopListening();
    super.dispose();
  }
}
