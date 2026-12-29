import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

class Account {
  const Account(this.id, this.name, this.email, this.salt, this.hash);

  final int id;
  final String name, email, salt, hash;
}

/// PBKDF2-HMAC-SHA256, one block. Slow on purpose, to resist guessing.
String _pbkdf2((String, String, int) input) {
  final (secret, salt, rounds) = input;
  final mac = Hmac(sha256, utf8.encode(secret));
  var u = mac.convert([...utf8.encode(salt), 0, 0, 0, 1]).bytes;
  final out = Uint8List.fromList(u);
  for (var i = 1; i < rounds; i++) {
    u = mac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return base64Encode(out);
}

Future<String> hashSecret(String secret, String salt) =>
    compute(_pbkdf2, (secret, salt, 50000));

String newSalt() {
  final random = Random.secure();
  return base64Encode(List.generate(16, (_) => random.nextInt(256)));
}

/// Accounts and device-wide settings, kept on this device only. Without a
/// database (the web preview) they last until the page is closed.
class Accounts {
  Accounts._(this._db);

  Accounts.inMemory() : _db = null;

  final Database? _db;
  final _accounts = <Account>[];
  final _device = <String, String>{};

  static Future<Accounts> open({DatabaseFactory? factory, String? folder}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      '${folder ?? await f.getDatabasesPath()}/lumora_accounts.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE accounts(id INTEGER PRIMARY KEY AUTOINCREMENT, '
              'name TEXT NOT NULL, email TEXT NOT NULL UNIQUE, '
              'salt TEXT NOT NULL, hash TEXT NOT NULL)');
          await db.execute('CREATE TABLE device(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        },
      ),
    );
    final store = Accounts._(db);
    for (final r in await db.query('accounts')) {
      store._accounts.add(Account(r['id'] as int, r['name'] as String, r['email'] as String,
          r['salt'] as String, r['hash'] as String));
    }
    for (final r in await db.query('device')) {
      store._device[r['key'] as String] = r['value'] as String;
    }
    return store;
  }

  String? setting(String key) => _device[key];

  Future<void> setSetting(String key, String value) async {
    _device[key] = value;
    await _db?.insert('device', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Account? byId(int? id) => _accounts.where((a) => a.id == id).firstOrNull;

  Account? _byEmail(String email) =>
      _accounts.where((a) => a.email == email.trim().toLowerCase()).firstOrNull;

  /// Null when the email is already registered.
  Future<Account?> signUp(String name, String email, String password) async {
    if (_byEmail(email) != null) return null;
    final salt = newSalt();
    final hash = await hashSecret(password, salt);
    final row = {
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'salt': salt,
      'hash': hash,
    };
    final id = await _db?.insert('accounts', row) ?? _accounts.length + 1;
    final account = Account(id, row['name']!, row['email']!, salt, hash);
    _accounts.add(account);
    return account;
  }

  /// Null when the email or password is wrong.
  Future<Account?> signIn(String email, String password) async {
    final account = _byEmail(email);
    if (account == null) return null;
    return await verify(account, password) ? account : null;
  }

  Future<bool> verify(Account account, String password) async =>
      await hashSecret(password, account.salt) == account.hash;

  Future<void> close() async => _db?.close();
}
