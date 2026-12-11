@TestOn('vm')
library;

import 'package:sembast/sembast.dart';
import 'package:sembast/timestamp.dart';
import 'package:sembast_sqflite/sembast_sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'base64_codec.dart';
import 'ffi_setup.dart';

Future main() async {
  await testSetup();
  // await databaseFactoryFfi.debugSetLogLevel(sqfliteLogLevelVerbose);
  var factory = getDatabaseFactorySqflite(databaseFactoryFfi);

  group('sembast_sqflite', () {
    test('open', () async {
      var store = StoreRef<String, String>.main();
      var record = store.record('key');
      await factory.deleteDatabase('test');
      var db = await factory.openDatabase('test');
      await record.put(db, 'value');
      expect(await record.get(db), 'value');
      await db.close();

      // Persisted: read back after reopening, without a new put.
      db = await factory.openDatabase('test');
      expect(await record.get(db), 'value');
      await db.close();
    });

    test('2 records imported one by one from sqlite', () async {
      // await databaseFactoryFfi.debugSetLogLevel(sqfliteLogLevelVerbose);
      var importPageSize = factory.sqfliteImportPageSize;
      try {
        // Change import page size (default is 1000)
        // to use less memory
        factory.sqfliteImportPageSize = 100;
        var store = StoreRef<String, String>.main();
        var record1 = store.record('key1');
        var record2 = store.record('key2');
        await factory.deleteDatabase('test');
        var db = await factory.openDatabase('test');
        await record1.put(db, 'value1');
        await record2.put(db, 'value2');
        await db.close();

        db = await factory.openDatabase('test');
        expect(await record1.get(db), 'value1');
        expect(await record2.get(db), 'value2');
        await db.close();

        // Change import page size (default is 1000)
        // to speed up loading
        factory.sqfliteImportPageSize = 100000;
      } finally {
        factory.sqfliteImportPageSize = importPageSize;
      }
    });

    test('exists', () async {
      var store = StoreRef<String, String>.main();
      var record = store.record('key');

      var dbName = 'exists.db';
      await factory.deleteDatabase(dbName);
      // create an empty db
      var sqfliteDb = await databaseFactoryFfi.openDatabase(dbName);
      expect(await sqfliteDb.getVersion(), 0);
      await sqfliteDb.close();

      var db = await factory.openDatabase(dbName);
      await record.put(db, 'value');
      expect(await record.get(db), 'value');
      await db.close();
    });

    test('format', () async {
      var store = StoreRef<String, String>.main();
      var record = store.record('key');
      await factory.deleteDatabase('test');
      var db = await factory.openDatabase('test');
      await record.put(db, 'value');
      expect(await record.get(db), 'value');
      await db.close();

      var sqfliteDb = await databaseFactoryFfi.openDatabase('test');
      expect(await sqfliteDb.query('entry'), [
        {
          'id': 1,
          'store': '_main',
          'key': 'key',
          'value': '"value"',
          'deleted': null,
        },
      ]);
      await sqfliteDb.close();

      db = await factory.openDatabase('test');
      await record.delete(db);
      // Closed before sqflite opens the same file (single instance per path).
      await db.close();

      sqfliteDb = await databaseFactoryFfi.openDatabase('test');
      expect(await sqfliteDb.query('entry'), [
        {'id': 2, 'store': '_main', 'key': 'key', 'value': null, 'deleted': 1},
      ]);
      await sqfliteDb.close();
    });

    test('format custom type', () async {
      var store = StoreRef<String, Object>.main();
      var record = store.record('key');
      await factory.deleteDatabase('test');
      var db = await factory.openDatabase('test');
      await record.put(db, Timestamp(1, 2));
      expect(await record.get(db), Timestamp(1, 2));
      await db.close();

      var sqfliteDb = await databaseFactoryFfi.openDatabase('test');
      expect(await sqfliteDb.query('entry'), [
        {
          'id': 1,
          'store': '_main',
          'key': 'key',
          'value': '{"@Timestamp":"1970-01-01T00:00:01.000000002Z"}',
          'deleted': null,
        },
      ]);
      await sqfliteDb.close();
    });

    test('format custom type with codec', () async {
      var codec = SembastCodec(
        signature: 'base64',
        codec: SembaseBase64Codec(),
      );
      var store = StoreRef<String, Object>.main();
      var record = store.record('key');
      await factory.deleteDatabase('test');
      var db = await factory.openDatabase('test', codec: codec);
      await record.put(db, Timestamp(1, 2));
      expect(await record.get(db), Timestamp(1, 2));
      await db.close();

      var sqfliteDb = await databaseFactoryFfi.openDatabase('test');
      expect(await sqfliteDb.query('entry'), [
        {
          'id': 1,
          'store': '_main',
          'key': 'key',
          'value':
              'eyJAVGltZXN0YW1wIjoiMTk3MC0wMS0wMVQwMDowMDowMS4wMDAwMDAwMDJaIn0=',
          'deleted': null,
        },
      ]);
      await sqfliteDb.close();

      // Persisted: read back after reopening, without a new put.
      db = await factory.openDatabase('test', codec: codec);
      expect(await record.get(db), Timestamp(1, 2));
      await db.close();

      /*
      try {
        db = await factory.openDatabase('test');
        fail('should fail');
      } catch (e) {
        expect(e, isNot(const TypeMatcher<TestFailure>()));
      }
       */
    });

    // The settings of the SQLite file come from the sqflite factory given
    // (README, 'WAL mode and SQLite settings').
    group('sqflite factory settings', () {
      var record = StoreRef<String, String>.main().record('key');

      /// The journal mode kept in the file [dbName].
      Future<Object?> journalMode(String dbName) async {
        var sqfliteDb = await databaseFactoryFfi.openDatabase(dbName);
        try {
          return (await sqfliteDb.rawQuery(
            'PRAGMA journal_mode',
          )).first.values.first;
        } finally {
          await sqfliteDb.close();
        }
      }

      test('databaseFactoryFfiWal', () async {
        var walFactory = getDatabaseFactorySqflite(databaseFactoryFfiWal);
        const dbName = 'wal_factory.db';
        await walFactory.deleteDatabase(dbName);
        var db = await walFactory.openDatabase(dbName);
        await record.put(db, 'value');
        await db.close();

        db = await walFactory.openDatabase(dbName);
        expect(await record.get(db), 'value');
        await db.close();
        expect(await journalMode(dbName), 'wal');
      });

      test('withDefaultOpenOptions, at each open', () async {
        var calls = 0;
        var configured = getDatabaseFactorySqflite(
          databaseFactoryFfi.withDefaultOpenOptions(
            DefaultOpenDatabaseOptions(
              onConfigure: (db) async {
                calls++;
                await db.setJournalMode('WAL');
                await db.execute('PRAGMA synchronous = NORMAL');
              },
            ),
          ),
        );
        const dbName = 'default_open_options.db';
        await configured.deleteDatabase(dbName);
        var db = await configured.openDatabase(dbName);
        expect(calls, 1);
        await record.put(db, 'value');
        await db.close();

        db = await configured.openDatabase(dbName);
        expect(calls, 2);
        expect(await record.get(db), 'value');
        await db.close();
        expect(await journalMode(dbName), 'wal');
      });

      test('default, no WAL', () async {
        const dbName = 'no_wal.db';
        await factory.deleteDatabase(dbName);
        var db = await factory.openDatabase(dbName);
        await record.put(db, 'value');
        await db.close();
        expect(await journalMode(dbName), 'delete');
      });
    });
  });
}
