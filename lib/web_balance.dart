import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import 'balance_store.dart';

export 'balance_store.dart';

BalanceStore createBalanceStore() => _BrowserBalance();

class _BrowserBalance implements BalanceStore {
  static const _store = 'register';
  static const _key = 'balance';
  Future<web.IDBDatabase>? _database;

  Future<web.IDBDatabase> _open() async {
    try {
      return await (_database ??= _connect());
    } catch (_) {
      _database = null;
      rethrow;
    }
  }

  Future<web.IDBDatabase> _connect() {
    final opened = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open('fruit_shop', 1);
    request.onupgradeneeded = ((web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(_store);
    }).toJS;
    request.onsuccess = ((web.Event _) {
      opened.complete(request.result as web.IDBDatabase);
    }).toJS;
    request.onerror = ((web.Event _) {
      opened.completeError(StateError('Cannot open the browser register.'));
    }).toJS;
    return opened.future;
  }

  @override
  Future<int> read() => _transaction();

  @override
  Future<int> apply(int delta) => _transaction(delta);

  Future<int> _transaction([int? delta]) async {
    final db = await _open();
    final result = Completer<int>();
    final transaction = db.transaction(
      _store.toJS,
      delta == null ? 'readonly' : 'readwrite',
    );
    final store = transaction.objectStore(_store);
    final request = store.get(_key.toJS);
    var balance = 0;
    request.onsuccess = ((web.Event _) {
      balance = (request.result as JSNumber?)?.toDartInt ?? 0;
      if (delta != null) {
        balance = math.max(0, balance + delta);
        store.put(balance.toJS, _key.toJS);
      }
    }).toJS;
    transaction.oncomplete = ((web.Event _) => result.complete(balance)).toJS;
    transaction.onabort = ((web.Event _) {
      result.completeError(StateError('Browser register transaction aborted.'));
    }).toJS;
    return result.future;
  }
}
