/// sembast on top of sqflite: a sembast database stored in a SQLite file,
/// cross process safe.
///
/// [getDatabaseFactorySqflite] turns a sqflite factory into a sembast
/// `DatabaseFactory`. This library does not export sembast: also import
/// `package:sembast/sembast.dart` for `StoreRef`, `Database`, `Finder`...
///
/// ```dart
/// import 'package:sembast/sembast.dart';
/// import 'package:sembast_sqflite/sembast_sqflite.dart';
/// import 'package:sqflite/sqflite.dart' as sqflite;
///
/// // Created once (Flutter Android, iOS, macOS).
/// final factory = getDatabaseFactorySqflite(sqflite.databaseFactory);
///
/// Future<Database> openAppDatabase() => factory.openDatabase('my_app.db');
/// ```
library;

import 'package:sembast/sembast.dart';
import 'package:sembast_sqflite/src/database_factory_sqflite.dart' as src;
import 'package:sqflite_common/sqlite_api.dart' as sqflite;
export 'src/database_factory_sqflite.dart' show DatabaseFactorySqfliteExtension;

/// Sembast factory on top of sqflite.
///
/// Build on top of sqflite_common.
///
/// [sqfliteDatabaseFactory] is `sqflite.databaseFactory` from
/// `package:sqflite` on Flutter Android, iOS and macOS, or
/// `databaseFactoryFfi` from `package:sqflite_common_ffi` on Windows, Linux,
/// the Dart VM and in tests. Create the factory once and open each database
/// once: a relative path is in the sqflite databases folder
/// (`getDatabasesPath()`), an absolute path is used as is.
///
/// Cross process safe: the changes written by another process are loaded on
/// the next write of this database or by `db.checkForChanges()`.
///
/// Not available on the web: use `databaseFactoryWeb` from
/// `package:sembast_web` there.
///
/// [onConfigure], when given, is called with the sqflite database each time
/// [sqfliteDatabaseFactory] opens a SQLite file (once while it stays open in
/// the process, sqflite keeping one instance per path), first, before sembast
/// reads or creates its tables, outside any transaction: the place for the
/// connection settings, the journal mode (`db.setJournalMode('WAL')`), the
/// key of an encrypted database (`PRAGMA key`, which must be the first
/// statement), `PRAGMA busy_timeout` or `PRAGMA synchronous`. It must not
/// change the tables, which sembast owns. An exception it throws fails the
/// open.
DatabaseFactory getDatabaseFactorySqflite(
  sqflite.DatabaseFactory sqfliteDatabaseFactory, {
  sqflite.OnDatabaseConfigureFn? onConfigure,
}) => src.DatabaseFactorySqflite(
  sqfliteDatabaseFactory,
  onConfigure: onConfigure,
);
