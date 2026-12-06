import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';
import '../models/note_model.dart';
import '../services/firestore_service.dart';

class NotesProvider extends ChangeNotifier {
  NotesProvider({required this.userId});

  final String userId;

  final DatabaseHelper _database = DatabaseHelper.instance;
  final FirestoreService _firestore = FirestoreService();
  final Uuid _uuid = const Uuid();

  StreamSubscription? _cloudSubscription;

  List<Note> _notes = [];

  bool _isLoading = true;
  bool _isDarkMode = false;
  bool _isGridView = true;
  bool _isSyncing = false;
  bool _isFlushingQueue = false;

  String _searchQuery = '';
  String? _errorMessage;
  String? _syncMessage;

  List<Note> get notes {
    final query = _searchQuery.toLowerCase().trim();

    final filtered = _notes.where((note) {
      return note.title.toLowerCase().contains(query) ||
          note.content.toLowerCase().contains(query);
    }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }

      return b.updatedAt.compareTo(a.updatedAt);
    });

    return filtered;
  }

  bool get isLoading => _isLoading;
  bool get isDarkMode => _isDarkMode;
  bool get isGridView => _isGridView;
  bool get isSyncing => _isSyncing;

  String? get errorMessage => _errorMessage;
  String? get syncMessage => _syncMessage;

  int get totalNotes => _notes.length;
  int get pinnedNotes => _notes.where((note) => note.isPinned).length;

  Future<void> initialize() async {
    await loadTheme();

    try {
      await _database.claimLegacyNotes(userId);

      _notes = await _database.getNotes(userId);
      notifyListeners();

      await _initialCloudSync();

      _startCloudListener();
    } catch (e) {
      _errorMessage = 'Unable to initialize notes: $e';
      debugPrint('Notes initialization error: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadNotes() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _notes = await _database.getNotes(userId);
    } catch (e) {
      _errorMessage = 'Unable to load notes: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  // Upload every saved operation that has not yet reached Firestore.
  Future<void> _flushPendingQueue() async {
    if (_isFlushingQueue) return;

    _isFlushingQueue = true;

    try {
      final operations = await _database.getPendingOperations(userId);

      for (final operation in operations) {
        final noteId = operation['note_id'] as String;
        final action = operation['operation'] as String;
        final queuedAt = operation['updated_at'] as int;

        try {
          if (action == 'upload') {
            final payload = operation['payload'] as String?;

            if (payload == null) {
              throw Exception('Missing note data in sync queue.');
            }

            final decoded = jsonDecode(payload) as Map<String, dynamic>;
            final note = Note.fromMap(decoded);

            await _firestore.saveNote(userId, note);
          } else if (action == 'delete') {
            final deletedAt = DateTime.fromMillisecondsSinceEpoch(queuedAt);

            await _firestore.saveDeletion(userId, noteId, deletedAt);
          }

          // Remove only the operation that was actually uploaded.
          await _database.removePendingOperation(
            userId,
            noteId,
            expectedUpdatedAt: queuedAt,
          );
        } catch (e) {
          _syncMessage = 'Changes saved locally. Waiting to sync.';
          debugPrint('Pending sync failed for $noteId: $e');
        }
      }

      final remaining = await _database.getPendingOperations(userId);

      if (remaining.isEmpty) {
        _syncMessage = 'Synced';
      } else {
        _syncMessage = 'Some changes are waiting to sync.';
      }
    } catch (e) {
      _syncMessage = 'Cloud sync will retry when available.';
      debugPrint('Sync queue error: $e');
    } finally {
      _isFlushingQueue = false;

      if (!_isLoading) {
        notifyListeners();
      }
    }
  }

  Future<void> _initialCloudSync() async {
    _isSyncing = true;
    _syncMessage = 'Synchronizing...';
    notifyListeners();

    try {
      // First send any previously saved local changes.
      await _flushPendingQueue();

      final cloudNotes = await _firestore.fetchNotes(userId);
      final cloudDeletions = await _firestore.fetchDeletedNotes(userId);
      final localNotes = await _database.getNotes(userId);

      final cloudById = {for (final note in cloudNotes) note.id: note};

      final localById = {for (final note in localNotes) note.id: note};

      // Reconcile cloud deletion markers with local notes.
      for (final entry in cloudDeletions.entries) {
        final localNote = localById[entry.key];

        if (localNote == null) continue;

        if (!localNote.updatedAt.isAfter(entry.value)) {
          await _database.deleteNote(userId, entry.key);
          _notes.removeWhere((note) => note.id == entry.key);
        } else {
          await _database.enqueueNoteUpload(userId, localNote);
        }
      }

      // Reconcile cloud notes with local notes.
      for (final cloudNote in cloudNotes) {
        final deletedAt = cloudDeletions[cloudNote.id];

        if (deletedAt != null && !cloudNote.updatedAt.isAfter(deletedAt)) {
          continue;
        }

        final localNote = localById[cloudNote.id];

        if (localNote == null) {
          await _database.insertNote(userId, cloudNote);
        } else if (cloudNote.updatedAt.isAfter(localNote.updatedAt)) {
          await _database.insertNote(userId, cloudNote);
        } else if (localNote.updatedAt.isAfter(cloudNote.updatedAt)) {
          await _database.enqueueNoteUpload(userId, localNote);
        }
      }

      // Upload local notes that have no cloud copy or deletion marker.
      for (final localNote in localNotes) {
        final hasCloudNote = cloudById.containsKey(localNote.id);
        final hasCloudDeletion = cloudDeletions.containsKey(localNote.id);

        if (!hasCloudNote && !hasCloudDeletion) {
          await _database.enqueueNoteUpload(userId, localNote);
        }
      }

      await _flushPendingQueue();

      _notes = await _database.getNotes(userId);
      _syncMessage = 'Synced';
    } catch (e) {
      _syncMessage = 'Changes saved locally. Waiting to sync.';
      debugPrint('Initial cloud sync failed: $e');
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  void _startCloudListener() {
    _cloudSubscription?.cancel();

    _cloudSubscription = _firestore
        .watchNotes(userId)
        .listen(
          (snapshot) async {
            for (final change in snapshot.docChanges) {
              final doc = change.doc;

              final hasPending = await _database.hasPendingOperation(
                userId,
                doc.id,
              );

              // Do not overwrite a local change that is waiting to upload.
              if (hasPending) continue;

              if (change.type.toString().split('.').last == 'removed') {
                await _database.deleteNote(userId, doc.id);
                _notes.removeWhere((note) => note.id == doc.id);
                continue;
              }

              final data = change.doc.data();

              if (data == null) {
                continue;
              }

              if (data['deleted'] == true) {
                await _database.deleteNote(userId, change.doc.id);
                continue;
              }

              final cloudNote = Note.fromFirestore(change.doc.id, data);

              final index = _notes.indexWhere(
                (note) => note.id == cloudNote.id,
              );

              final localNote = index == -1 ? null : _notes[index];

              if (localNote == null) {
                await _database.insertNote(userId, cloudNote);
                _notes.add(cloudNote);
              } else if (cloudNote.updatedAt.isAfter(localNote.updatedAt)) {
                await _database.insertNote(userId, cloudNote);
                _notes[index] = cloudNote;
              } else if (localNote.updatedAt.isAfter(cloudNote.updatedAt)) {
                await _database.enqueueNoteUpload(userId, localNote);
              }
            }

            // Firestore automatically reconnects its listener when connectivity
            // returns. A new snapshot gives us another opportunity to retry.
            await _flushPendingQueue();

            if (!_isLoading) {
              notifyListeners();
            }
          },
          onError: (Object error) {
            _syncMessage = 'Cloud connection interrupted.';
            debugPrint('Cloud listener error: $error');
            notifyListeners();
          },
        );
  }

  Future<void> addNote({
    required String title,
    required String content,
    required int colorValue,
    bool isPinned = false,
  }) async {
    final now = DateTime.now();

    final note = Note(
      id: _uuid.v4(),
      title: title.trim(),
      content: content.trim(),
      colorValue: colorValue,
      isPinned: isPinned,
      createdAt: now,
      updatedAt: now,
    );

    await _database.insertNote(userId, note);
    await _database.enqueueNoteUpload(userId, note);

    _notes.add(note);
    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  Future<void> updateNote(Note note) async {
    final updatedNote = note.copyWith(updatedAt: DateTime.now());

    await _database.updateNote(userId, updatedNote);
    await _database.enqueueNoteUpload(userId, updatedNote);

    final index = _notes.indexWhere((item) => item.id == note.id);

    if (index != -1) {
      _notes[index] = updatedNote;
      notifyListeners();
    }

    unawaited(_flushPendingQueue());
  }

  Future<void> deleteNote(String id) async {
    final deletedAt = DateTime.now();

    // Queue the deletion before removing the local note.
    await _database.enqueueNoteDeletion(userId, id, deletedAt);

    await _database.deleteNote(userId, id);

    _notes.removeWhere((note) => note.id == id);
    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  Future<void> restoreNote(Note note) async {
    await _database.insertNote(userId, note);
    await _database.enqueueNoteUpload(userId, note);

    _notes.add(note);
    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  Future<void> togglePin(Note note) async {
    await updateNote(note.copyWith(isPinned: !note.isPinned));
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void toggleView() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();

    _isDarkMode = prefs.getBool('notes_dark_mode') ?? false;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notes_dark_mode', _isDarkMode);

    notifyListeners();
  }

  @override
  void dispose() {
    _cloudSubscription?.cancel();
    super.dispose();
  }
}
