import 'package:sqflite/sqflite.dart';

import 'balance_store.dart';

export 'balance_store.dart';

BalanceStore createBalanceStore() => LocalBalance();

class LocalBalance implements BalanceStore {
  Future<Database>? _database;

  Future<Database> _open() async {
    try {
      return await (_database ??= _create());
    } catch (_) {
      _database = null;
      rethrow;
    }
  }

  Future<Database> _create() async => openDatabase(
    '${await getDatabasesPath()}/fruit_shop.sqlite',
    version: 1,
    onCreate: (db, version) async {
      await db.execute(
        'CREATE TABLE register (id INTEGER PRIMARY KEY, balance INTEGER NOT NULL CHECK (balance >= 0))',
      );
      await db.insert('register', {'id': 1, 'balance': 0});
    },
  );

  Future<int> _read(DatabaseExecutor executor) async {
    final entries = await executor.query('register', where: 'id = 1');
    return entries.single['balance'] as int;
  }

  @override
  Future<int> read() async => _read(await _open());

  @override
  Future<int> apply(int delta) async {
    final db = await _open();
    return db.transaction((transaction) async {
      await transaction.rawUpdate(
        'UPDATE register SET balance = MAX(0, balance + ?) WHERE id = 1',
        [delta],
      );
      return _read(transaction);
    });
  }
}
