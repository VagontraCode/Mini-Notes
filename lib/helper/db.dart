import 'package:flutter/material.dart';
import 'package:notes/components/folders.dart';
import 'package:notes/components/notes.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class LocalDatabaseService {
  // Singleton instance
  static final LocalDatabaseService _instance =
      LocalDatabaseService._internal();
  factory LocalDatabaseService() => _instance;
  LocalDatabaseService._internal();

  // Database configuration
  static const String _dbName = 'notes.db';
  static const int _currentDbVersion = 5;

  // Table names
  static const String _notesTable = 'notes';
  static const String _foldersTable = 'folders';

  // Database instance
  Database? _database;

  // Initialize database
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, _dbName);

      return await openDatabase(
        path,
        version: _currentDbVersion,
        onCreate: _createDatabaseSchema,
        onUpgrade: _onUpgrade,
        onConfigure: _configureDatabase,
      );
    } catch (e) {
      _logError('Database initialization', e);
      throw Exception('Failed to initialize database: $e');
    }
  }

  Future<void> _configureDatabase(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createDatabaseSchema(Database db, int version) async {
    // Batch for atomic execution
    final batch = db.batch();

    // Create folders table first (referenced by notes)
    batch.execute('''
      CREATE TABLE $_foldersTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        color TEXT NOT NULL
      )
    ''');

    // Create notes table with foreign key
    batch.execute('''
      CREATE TABLE $_notesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        color TEXT NOT NULL,
        folder_id INTEGER REFERENCES $_foldersTable(id) ON DELETE SET NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        is_pinned INTEGER DEFAULT 0,
        is_archived INTEGER DEFAULT 0,
        is_deleted INTEGER DEFAULT 0,
        audio_path TEXT,
        image_path TEXT,
        is_locked INTEGER DEFAULT 0,
        reminder_date TEXT
      )
    ''');

    await batch.commit();
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $_notesTable ADD COLUMN is_pinned INTEGER DEFAULT 0;');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE $_notesTable ADD COLUMN audio_path TEXT;');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE $_notesTable ADD COLUMN image_path TEXT;');
      await db.execute('ALTER TABLE $_notesTable ADD COLUMN is_locked INTEGER DEFAULT 0;');
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE $_notesTable ADD COLUMN reminder_date TEXT;');
    }
  }

  // ============== Helper Methods ==============
  void _logError(String operation, dynamic error) {
    debugPrint('Error during $operation: $error');
  }

  Future<T> _executeDbOperation<T>(
    String operationName,
    Future<T> Function(Database db) operation,
  ) async {
    final db = await database;
    try {
      return await operation(db);
    } catch (e) {
      _logError(operationName, e);
      throw Exception('Failed to $operationName: $e');
    }
  }

  // ============== Note Methods ==============
  Future<int> addNote(Notes note) async {
    return await _executeDbOperation('Add Note', (db) async {
      return await db.insert(
        _notesTable,
        note.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<Notes>> getNotes() async {
    return await _executeDbOperation('Get Notes', (db) async {
      final maps = await db.query(
        _notesTable,
        where: 'is_archived = 0 AND is_deleted = 0',
      );
      return List.generate(maps.length, (i) => Notes.fromMap(maps[i]));
    });
  }

  Future<List<Notes>> getArchivedNotes() async {
    return await _executeDbOperation('Get Archived Notes', (db) async {
      final maps = await db.query(
        _notesTable,
        where: 'is_archived = 1 AND is_deleted = 0',
      );
      return List.generate(maps.length, (i) => Notes.fromMap(maps[i]));
    });
  }

  Future<List<Notes>> getDeletedNotes() async {
    return await _executeDbOperation('Get Deleted Notes', (db) async {
      final maps = await db.query(_notesTable, where: 'is_deleted = 1');
      return List.generate(maps.length, (i) => Notes.fromMap(maps[i]));
    });
  }

  Future<void> deleteNote(Notes note) async {
    await _executeDbOperation('Delete Note', (db) async {
      await db.update(
        _notesTable,
        note.copyWith(isDeleted: true).toMap(),
        where: 'id = ?',
        whereArgs: [note.id],
      );
    });
  }

  Future<void> archiveNote(Notes note) async {
    await _executeDbOperation('Archive Note', (db) async {
      await db.update(
        _notesTable,
        note.copyWith(isArchived: true).toMap(),
        where: 'id = ?',
        whereArgs: [note.id],
      );
    });
  }

  Future<void> restoreNote(Notes note) async {
    await _executeDbOperation('Restore Note', (db) async {
      await db.update(
        _notesTable,
        note.copyWith(isArchived: false, isDeleted: false).toMap(),
        where: 'id = ?',
        whereArgs: [note.id],
      );
    });
  }

  Future<void> permanentDeleteNote(Notes note) async {
    await _executeDbOperation('Permanent Delete Note', (db) async {
      await db.delete(_notesTable, where: 'id = ?', whereArgs: [note.id]);
    });
  }

  Future<void> updateNote(Notes note) async {
    await _executeDbOperation('Update Note', (db) async {
      await db.update(
        _notesTable,
        note.toMap(),
        where: 'id = ?',
        whereArgs: [note.id],
      );
    });
  }

  Future<List<Notes>> getNotesByFolder(int folderId) async {
    return await _executeDbOperation('Get Notes By Folder', (db) async {
      final maps = await db.query(
        _notesTable,
        where: 'folder_id = ? AND is_archived = 0 AND is_deleted = 0',
        whereArgs: [folderId],
      );
      return List.generate(maps.length, (i) => Notes.fromMap(maps[i]));
    });
  }

  // ============== Folder Methods ==============
  Future<int> addFolder(Folders folder) async {
    return await _executeDbOperation('Add Folder', (db) async {
      return await db.insert(_foldersTable, folder.toMap());
    });
  }

  Future<List<Folders>> getFolders() async {
    return await _executeDbOperation('Get Folders', (db) async {
      final maps = await db.query(_foldersTable);
      return List.generate(maps.length, (i) => Folders.fromMap(maps[i]));
    });
  }

  Future<void> deleteFolder(Folders folder) async {
    await _executeDbOperation('Delete Folder', (db) async {
      await db.delete(_foldersTable, where: 'id = ?', whereArgs: [folder.id]);
    });
  }

  Future<void> updateFolder(Folders folder) async {
    await _executeDbOperation('Update Folder', (db) async {
      await db.update(
        _foldersTable,
        folder.toMap(),
        where: 'id = ?',
        whereArgs: [folder.id],
      );
    });
  }

  Future<void> initializeDefaultFolders() async {
    try {
      final folders = await getFolders();
      if (folders.isNotEmpty) return;

      final defaultFolders = [
        Folders(name: 'My Notes', color: Colors.blue),
        Folders(name: 'To Do List', color: Colors.red),
        Folders(name: 'Projects', color: Colors.green),
        Folders(name: 'Journal', color: Colors.purple),
        Folders(name: 'Reading List', color: Colors.orange),
      ];

      for (final folder in defaultFolders) {
        await addFolder(folder);
      }
    } catch (e) {
      _logError('Initialize Default Folders', e);
    }
  }
}
