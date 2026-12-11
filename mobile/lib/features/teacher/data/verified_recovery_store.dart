import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

typedef RecoveryOwner = ({String institutionId, String teacherId});

enum RecoveryStatus { pending, retry, confirmed, requiresReview, rejected }

class VerifiedCheckIn {
  const VerifiedCheckIn({
    required this.sessionId,
    required this.nonce,
    required this.proof,
    required this.status,
    required this.attempts,
    this.className,
    this.subjectName,
    this.startsAt,
    this.lastAttempt,
    this.retryAt,
  });

  final String sessionId;
  final String nonce;
  final Map<String, dynamic> proof;
  final RecoveryStatus status;
  final int attempts;
  final String? className;
  final String? subjectName;
  final DateTime? startsAt;
  final DateTime? lastAttempt;
  final DateTime? retryAt;

  bool get needsSync =>
      status == RecoveryStatus.pending || status == RecoveryStatus.retry;
}

abstract class VerifiedRecoveryStore {
  Future<void> accept(
    RecoveryOwner owner,
    String sessionId,
    Map<String, dynamic> proof, {
    String? className,
    String? subjectName,
    DateTime? startsAt,
  });
  Future<List<VerifiedCheckIn>> list(RecoveryOwner owner);
  Future<void> recordAttempt(
    RecoveryOwner owner,
    VerifiedCheckIn item,
    RecoveryStatus status,
    DateTime at,
    DateTime? retryAt,
  );
}

/// Durable replacement for verified entries in the existing pending BLE queue.
/// Legacy ID-only entries still use their original storage and save path.
class SqliteVerifiedRecoveryStore implements VerifiedRecoveryStore {
  static const _secure = FlutterSecureStorage();
  static const _keyName = 'attendance.recovery.encryption.v1';
  final _cipher = AesGcm.with256bits();
  Future<Database>? _database;
  Future<SecretKey>? _secret;
  final _migrated = <RecoveryOwner>{};

  Future<Database> _open() =>
      _database ??= _openDatabase().onError<Object>((error, stack) {
        _database = null;
        Error.throwWithStackTrace(error, stack);
      });

  Future<Database> _openDatabase() async => openDatabase(
    '${await getDatabasesPath()}/verified_attendance.db',
    version: 1,
    onConfigure: (db) => db.execute('PRAGMA synchronous = FULL'),
    onCreate: (db, _) => db.execute('''
      CREATE TABLE check_in (
        institution TEXT NOT NULL,
        teacher TEXT NOT NULL,
        session TEXT NOT NULL,
        nonce TEXT NOT NULL,
        ciphertext TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        attempts INTEGER NOT NULL DEFAULT 0,
        last_attempt INTEGER,
        retry_at INTEGER,
        PRIMARY KEY (institution, teacher, session, nonce)
      )
    '''),
  );

  Future<SecretKey> _key() =>
      _secret ??= _readKey().onError<Object>((error, stack) {
        _secret = null;
        Error.throwWithStackTrace(error, stack);
      });

  Future<SecretKey> _readKey() async {
    final saved = await _secure.read(key: _keyName);
    if (saved != null) return SecretKey(base64Decode(saved));
    final db = await _open();
    if ((await db.query('check_in', columns: ['nonce'], limit: 1)).isNotEmpty) {
      throw StateError(
        'The encryption key for stored attendance is unavailable',
      );
    }
    final key = await _cipher.newSecretKey();
    await _secure.write(
      key: _keyName,
      value: base64Encode(await key.extractBytes()),
    );
    return key;
  }

  List<int> _aad(RecoveryOwner owner, String session, String nonce) =>
      utf8.encode(
        jsonEncode([owner.institutionId, owner.teacherId, session, nonce]),
      );

  @override
  Future<void> accept(
    RecoveryOwner owner,
    String sessionId,
    Map<String, dynamic> proof, {
    String? className,
    String? subjectName,
    DateTime? startsAt,
  }) async {
    final nonce = proof['nonce'];
    if (nonce is! String || !RegExp(r'^[a-f0-9]{32}$').hasMatch(nonce)) {
      throw const FormatException('Invalid verified check-in identifier');
    }
    final db = await _open();
    final encrypted = await _cipher.encrypt(
      utf8.encode(
        jsonEncode({
          'proof': proof,
          'className': className,
          'subjectName': subjectName,
          'startsAt': startsAt?.toIso8601String(),
        }),
      ),
      secretKey: await _key(),
      aad: _aad(owner, sessionId, nonce),
    );
    await db.transaction((tx) async {
      await tx.insert('check_in', {
        'institution': owner.institutionId,
        'teacher': owner.teacherId,
        'session': sessionId,
        'nonce': nonce,
        'ciphertext': base64Encode(encrypted.concatenation()),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<void> _importPreviousEntries(RecoveryOwner owner) async {
    final prefix =
        'verified.attendance.pending.${owner.institutionId}.${owner.teacherId}.';
    final entries = await _secure.readAll();
    for (final entry in entries.entries.where(
      (entry) => entry.key.startsWith(prefix),
    )) {
      final tail = entry.key.substring(prefix.length).split('.');
      if (tail.length != 2) continue;
      try {
        final value = jsonDecode(entry.value);
        if (value is! Map<String, dynamic> || value['nonce'] != tail.last) {
          continue;
        }
        await accept(owner, tail.first, value);
        // A process interruption between commit and deletion repeats a safe insert.
        await _secure.delete(key: entry.key);
      } on FormatException {
        continue;
      }
    }
  }

  @override
  Future<List<VerifiedCheckIn>> list(RecoveryOwner owner) async {
    if (!_migrated.contains(owner)) {
      await _importPreviousEntries(owner);
      _migrated.add(owner);
    }
    final db = await _open();
    final rows = await db.query(
      'check_in',
      where: 'institution = ? AND teacher = ?',
      whereArgs: [owner.institutionId, owner.teacherId],
      orderBy: 'rowid ASC',
    );
    if (rows.isEmpty) return [];
    final key = await _key();
    return Future.wait(
      rows.map((row) async {
        final session = row['session'] as String;
        final nonce = row['nonce'] as String;
        final box = SecretBox.fromConcatenation(
          base64Decode(row['ciphertext'] as String),
          nonceLength: _cipher.nonceLength,
          macLength: _cipher.macAlgorithm.macLength,
        );
        final payload =
            jsonDecode(
                  utf8.decode(
                    await _cipher.decrypt(
                      box,
                      secretKey: key,
                      aad: _aad(owner, session, nonce),
                    ),
                  ),
                )
                as Map<String, dynamic>;
        DateTime? millis(Object? value) =>
            value is int ? DateTime.fromMillisecondsSinceEpoch(value) : null;
        return VerifiedCheckIn(
          sessionId: session,
          nonce: nonce,
          proof: payload['proof'] as Map<String, dynamic>,
          status: RecoveryStatus.values.byName(row['status'] as String),
          attempts: row['attempts'] as int,
          className: payload['className'] as String?,
          subjectName: payload['subjectName'] as String?,
          startsAt: DateTime.tryParse(payload['startsAt'] as String? ?? ''),
          lastAttempt: millis(row['last_attempt']),
          retryAt: millis(row['retry_at']),
        );
      }),
    );
  }

  @override
  Future<void> recordAttempt(
    RecoveryOwner owner,
    VerifiedCheckIn item,
    RecoveryStatus status,
    DateTime at,
    DateTime? retryAt,
  ) async {
    final db = await _open();
    await db.update(
      'check_in',
      {
        'status': status.name,
        'attempts': item.attempts + 1,
        'last_attempt': at.millisecondsSinceEpoch,
        'retry_at': retryAt?.millisecondsSinceEpoch,
      },
      where:
          'institution = ? AND teacher = ? AND session = ? AND nonce = ? AND status IN (?, ?)',
      whereArgs: [
        owner.institutionId,
        owner.teacherId,
        item.sessionId,
        item.nonce,
        'pending',
        'retry',
      ],
    );
  }
}
