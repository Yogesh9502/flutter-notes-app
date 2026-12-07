import 'dart:convert';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/note_model.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'notes_app.db');

    return openDatabase(
      path,
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE notes (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            title TEXT NOT NULL,
            content TEXT NOT NULL,
            color_value INTEGER NOT NULL,
            is_pinned INTEGER NOT NULL,
            category TEXT,
            tags TEXT NOT NULL DEFAULT '[]',
            is_in_trash INTEGER NOT NULL DEFAULT 0,
            trashed_at INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');

        await _createSyncQueue(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE notes ADD COLUMN user_id TEXT');
        }

        if (oldVersion < 3) {
          await _createSyncQueue(db);
        }

        if (oldVersion < 4) {
          await db.execute('ALTER TABLE notes ADD COLUMN category TEXT');

          await db.execute(
            "ALTER TABLE notes ADD COLUMN tags TEXT NOT NULL DEFAULT '[]'",
          );

          await db.execute(
            'ALTER TABLE notes ADD COLUMN is_in_trash INTEGER NOT NULL DEFAULT 0',
          );

          await db.execute('ALTER TABLE notes ADD COLUMN trashed_at INTEGER');
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // SYNC QUEUE
  // ---------------------------------------------------------------------------

  Future<void> _createSyncQueue(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE sync_queue (
        user_id TEXT NOT NULL,
        note_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (user_id, note_id)
      )
    ''');
  }

  // ---------------------------------------------------------------------------
  // USER DATA
  // ---------------------------------------------------------------------------

  Future<void> claimLegacyNotes(String userId) async {
    final db = await database;

    await db.update('notes', {'user_id': userId}, where: 'user_id IS NULL');
  }

  // ---------------------------------------------------------------------------
  // NOTES
  // ---------------------------------------------------------------------------

  Future<List<Note>> getNotes(String userId) async {
    final db = await database;

    final result = await db.query(
      'notes',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'is_pinned DESC, updated_at DESC',
    );

    return result.map((map) => Note.fromMap(map)).toList();
  }

  Future<void> insertNote(String userId, Note note) async {
    final db = await database;

    await db.insert('notes', {
      ...note.toMap(),
      'user_id': userId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateNote(String userId, Note note) async {
    final db = await database;

    await db.update(
      'notes',
      note.toMap(),
      where: 'id = ? AND user_id = ?',
      whereArgs: [note.id, userId],
    );
  }

  Future<void> deleteNote(String userId, String id) async {
    final db = await database;

    await db.delete(
      'notes',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );
  }

  // ---------------------------------------------------------------------------
  // PENDING UPLOADS
  // ---------------------------------------------------------------------------

  Future<void> enqueueNoteUpload(String userId, Note note) async {
    final db = await database;

    await db.insert('sync_queue', {
      'user_id': userId,
      'note_id': note.id,
      'operation': 'upload',
      'payload': jsonEncode(note.toMap()),
      'updated_at': note.updatedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------------------
  // PENDING DELETIONS
  // ---------------------------------------------------------------------------

  Future<void> enqueueNoteDeletion(
    String userId,
    String noteId,
    DateTime deletedAt,
  ) async {
    final db = await database;

    await db.insert('sync_queue', {
      'user_id': userId,
      'note_id': noteId,
      'operation': 'delete',
      'payload': null,
      'updated_at': deletedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------------------
  // SYNC QUEUE MANAGEMENT
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getPendingOperations(String userId) async {
    final db = await database;

    return db.query(
      'sync_queue',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'updated_at ASC',
    );
  }

  Future<bool> hasPendingOperation(String userId, String noteId) async {
    final db = await database;

    final result = await db.query(
      'sync_queue',
      columns: ['note_id'],
      where: 'user_id = ? AND note_id = ?',
      whereArgs: [userId, noteId],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  Future<void> removePendingOperation(
    String userId,
    String noteId, {
    int? expectedUpdatedAt,
  }) async {
    final db = await database;

    await db.delete(
      'sync_queue',
      where: expectedUpdatedAt == null
          ? 'user_id = ? AND note_id = ?'
          : 'user_id = ? AND note_id = ? AND updated_at = ?',
      whereArgs: expectedUpdatedAt == null
          ? [userId, noteId]
          : [userId, noteId, expectedUpdatedAt],
    );
  }

  // ---------------------------------------------------------------------------
  // ACCOUNT DATA CLEANUP
  // ---------------------------------------------------------------------------

  Future<void> clearUserData(String userId) async {
    final db = await database;

    await db.transaction((transaction) async {
      await transaction.delete(
        'sync_queue',
        where: 'user_id = ?',
        whereArgs: [userId],
      );

      await transaction.delete(
        'notes',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // DATABASE CLOSE
  // ---------------------------------------------------------------------------

  Future<void> close() async {
    final db = await database;

    await db.close();
    _database = null;
  }
}
