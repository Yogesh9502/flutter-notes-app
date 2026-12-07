import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/widgets.dart';

import '../database/database_helper.dart';
import '../models/note_model.dart';
import '../services/firestore_service.dart';

enum NoteSortOption {
  recentlyUpdated,
  oldestUpdated,
  titleAscending,
  titleDescending,
}

class NotesProvider extends ChangeNotifier with WidgetsBindingObserver {
  NotesProvider({required this.userId}) {
    WidgetsBinding.instance.addObserver(this);
  }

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
  bool _isAccountDeletionInProgress = false;
  Timer? _syncRetryTimer;

  int _syncRetryAttempt = 0;

  bool _retryRequiresFullSync = false;
  bool _isDisposed = false;

  int _activeCloudCallbacks = 0;

  String _searchQuery = '';
  String? _selectedCategory;
  String? _selectedTag;

  bool _showPinnedOnly = false;

  NoteSortOption _sortOption = NoteSortOption.recentlyUpdated;

  String? _errorMessage;
  String? _syncMessage;

  // ---------------------------------------------------------------------------
  // GETTERS
  // ---------------------------------------------------------------------------

  /// Active notes after applying search, category, tag, and pin filters.
  List<Note> get notes {
    final query = _searchQuery.trim().toLowerCase();

    final filtered = _notes.where((note) {
      if (note.isInTrash) return false;

      if (_showPinnedOnly && !note.isPinned) {
        return false;
      }

      if (_selectedCategory != null && note.category != _selectedCategory) {
        return false;
      }

      if (_selectedTag != null &&
          !note.tags.any(
            (tag) => tag.toLowerCase() == _selectedTag!.toLowerCase(),
          )) {
        return false;
      }

      if (query.isEmpty) return true;

      final searchableText = [
        note.title,
        note.content,
        note.category ?? '',
        ...note.tags,
      ].join(' ').toLowerCase();

      return searchableText.contains(query);
    }).toList();

    _sortNotes(filtered);

    return filtered;
  }

  /// All notes currently in Trash.
  List<Note> get trashNotes {
    final trashed = _notes.where((note) => note.isInTrash).toList();

    trashed.sort((a, b) {
      final aDate = a.trashedAt ?? a.updatedAt;
      final bDate = b.trashedAt ?? b.updatedAt;

      return bDate.compareTo(aDate);
    });

    return trashed;
  }

  /// All distinct categories used by active notes.
  List<String> get categories {
    final values = _notes
        .where(
          (note) =>
              !note.isInTrash &&
              note.category != null &&
              note.category!.trim().isNotEmpty,
        )
        .map((note) => note.category!.trim())
        .toSet()
        .toList();

    values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return values;
  }

  /// All distinct tags used by active notes.
  List<String> get tags {
    final values = _notes
        .where((note) => !note.isInTrash)
        .expand((note) => note.tags)
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList();

    values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return values;
  }

  bool get isLoading => _isLoading;
  bool get isDarkMode => _isDarkMode;
  bool get isGridView => _isGridView;
  bool get isSyncing => _isSyncing || _isFlushingQueue;

  String? get errorMessage => _errorMessage;
  String? get syncMessage => _syncMessage;

  String get searchQuery => _searchQuery;
  String? get selectedCategory => _selectedCategory;
  String? get selectedTag => _selectedTag;

  bool get showPinnedOnly => _showPinnedOnly;

  NoteSortOption get sortOption => _sortOption;

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategory != null ||
      _selectedTag != null ||
      _showPinnedOnly;

  int get totalNotes => _notes.where((note) => !note.isInTrash).length;

  int get pinnedNotes =>
      _notes.where((note) => !note.isInTrash && note.isPinned).length;

  int get trashCount => _notes.where((note) => note.isInTrash).length;

  void _sortNotes(List<Note> items) {
    items.sort((a, b) {
      // Keep pinned notes at the top when using the default sort.
      if (_sortOption == NoteSortOption.recentlyUpdated &&
          a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }

      switch (_sortOption) {
        case NoteSortOption.recentlyUpdated:
          return b.updatedAt.compareTo(a.updatedAt);

        case NoteSortOption.oldestUpdated:
          return a.updatedAt.compareTo(b.updatedAt);

        case NoteSortOption.titleAscending:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());

        case NoteSortOption.titleDescending:
          return b.title.toLowerCase().compareTo(a.title.toLowerCase());
      }
    });
  }

  // ---------------------------------------------------------------------------
  // INITIALIZATION
  // ---------------------------------------------------------------------------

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

  // ---------------------------------------------------------------------------
  // TAG NORMALIZATION
  // ---------------------------------------------------------------------------

  List<String> _normalizeTags(List<String> values) {
    final uniqueTags = <String>{};

    for (final value in values) {
      final tag = value.trim();

      if (tag.isNotEmpty) {
        uniqueTags.add(tag);
      }
    }

    return uniqueTags.toList();
  }

  String? _normalizeCategory(String? value) {
    final category = value?.trim();

    if (category == null || category.isEmpty) {
      return null;
    }

    return category;
  }

  // ---------------------------------------------------------------------------
  // OFFLINE SYNC QUEUE
  // ---------------------------------------------------------------------------

  Future<void> _flushPendingQueue() async {
    if (_isFlushingQueue || _isAccountDeletionInProgress || _isDisposed) {
      return;
    }

    _isFlushingQueue = true;
    _syncMessage = 'Syncing changes...';
    notifyListeners();

    bool failed = false;

    try {
      while (!_isAccountDeletionInProgress) {
        final operations = await _database.getPendingOperations(userId);

        if (operations.isEmpty) {
          break;
        }

        bool madeProgress = false;

        for (final operation in operations) {
          if (_isAccountDeletionInProgress) {
            break;
          }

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
            } else {
              throw StateError('Unknown sync operation: $action');
            }

            await _database.removePendingOperation(
              userId,
              noteId,
              expectedUpdatedAt: queuedAt,
            );

            madeProgress = true;
          } catch (e) {
            failed = true;

            _syncMessage = 'Changes saved locally. Waiting to sync.';

            debugPrint('Pending sync failed for $noteId: $e');
            break;
          }
        }

        if (failed || !madeProgress) {
          break;
        }
      }

      if (_isAccountDeletionInProgress) return;

      final remaining = await _database.getPendingOperations(userId);

      if (remaining.isEmpty) {
        if (!_retryRequiresFullSync) {
          _syncMessage = 'Synced';
          _syncRetryAttempt = 0;

          _syncRetryTimer?.cancel();
          _syncRetryTimer = null;
        }
      } else {
        _syncMessage = 'Changes saved locally. Waiting to sync.';
        _scheduleSyncRetry();
      }
    } catch (e) {
      _syncMessage = 'Cloud connection interrupted. Retrying automatically.';

      debugPrint('Sync queue error: $e');

      _scheduleSyncRetry();
    } finally {
      _isFlushingQueue = false;

      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  void _scheduleSyncRetry({bool fullSync = false}) {
    if (_isAccountDeletionInProgress || _isDisposed) {
      return;
    }

    // A full cloud sync takes priority over a queue-only retry.
    _retryRequiresFullSync = _retryRequiresFullSync || fullSync;

    if (_syncRetryTimer != null) {
      return;
    }

    // 5, 10, 20, 40, 80, 160, then 300 seconds.
    final delaySeconds = _syncRetryAttempt >= 6
        ? 300
        : 5 * (1 << _syncRetryAttempt);

    _syncRetryAttempt++;

    _syncRetryTimer = Timer(Duration(seconds: delaySeconds), () {
      _syncRetryTimer = null;

      if (_isDisposed || _isAccountDeletionInProgress) {
        return;
      }

      final shouldPerformFullSync = _retryRequiresFullSync;
      _retryRequiresFullSync = false;

      if (shouldPerformFullSync) {
        unawaited(_initialCloudSync());
      } else {
        unawaited(_flushPendingQueue());
      }
    });
  }

  Future<void> retrySync() async {
    if (_isDisposed ||
        _isLoading ||
        _isSyncing ||
        _isFlushingQueue ||
        _isAccountDeletionInProgress) {
      return;
    }

    _syncRetryTimer?.cancel();
    _syncRetryTimer = null;
    _retryRequiresFullSync = false;

    await _initialCloudSync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isLoading) {
      unawaited(retrySync());
    }
  }

  // ---------------------------------------------------------------------------
  // INITIAL CLOUD SYNCHRONIZATION
  // ---------------------------------------------------------------------------

  Future<void> _initialCloudSync() async {
    if (_isSyncing || _isAccountDeletionInProgress || _isDisposed) {
      return;
    }

    _isSyncing = true;
    _syncMessage = 'Checking cloud synchronization...';

    notifyListeners();

    try {
      await _flushPendingQueue();

      if (_isAccountDeletionInProgress) return;

      final cloudNotes = await _firestore.fetchNotes(userId);
      final cloudDeletions = await _firestore.fetchDeletedNotes(userId);
      final localNotes = await _database.getNotes(userId);

      final cloudById = {for (final note in cloudNotes) note.id: note};

      final localById = {for (final note in localNotes) note.id: note};

      // Reconcile permanent cloud deletions.
      for (final entry in cloudDeletions.entries) {
        final localNote = localById[entry.key];

        if (localNote == null) continue;

        if (!localNote.updatedAt.isAfter(entry.value)) {
          await _database.deleteNote(userId, entry.key);
        } else {
          await _database.enqueueNoteUpload(userId, localNote);
        }
      }

      // Reconcile cloud notes.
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

      // Upload local notes without a cloud copy or deletion marker.
      for (final localNote in localNotes) {
        final hasCloudNote = cloudById.containsKey(localNote.id);
        final hasCloudDeletion = cloudDeletions.containsKey(localNote.id);

        if (!hasCloudNote && !hasCloudDeletion) {
          await _database.enqueueNoteUpload(userId, localNote);
        }
      }

      await _flushPendingQueue();

      _notes = await _database.getNotes(userId);

      final remaining = await _database.getPendingOperations(userId);

      if (remaining.isEmpty) {
        _syncMessage = 'Synced';

        _syncRetryTimer?.cancel();
        _syncRetryTimer = null;

        _syncRetryAttempt = 0;
        _retryRequiresFullSync = false;
      } else {
        _syncMessage = 'Changes saved locally. Waiting to sync.';
        _scheduleSyncRetry();
      }
    } catch (e) {
      _syncMessage = 'Cloud connection interrupted. Local changes are safe.';

      debugPrint('Initial cloud sync failed: $e');

      _scheduleSyncRetry(fullSync: true);
    } finally {
      _isSyncing = false;

      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // REAL-TIME FIRESTORE LISTENER
  // ---------------------------------------------------------------------------

  void _startCloudListener() {
    _cloudSubscription?.cancel();

    if (_isAccountDeletionInProgress) return;

    _cloudSubscription = _firestore
        .watchNotes(userId)
        .listen(
          (snapshot) async {
            if (_isAccountDeletionInProgress) return;

            _activeCloudCallbacks++;

            try {
              for (final change in snapshot.docChanges) {
                if (_isAccountDeletionInProgress) return;

                final doc = change.doc;

                final hasPending = await _database.hasPendingOperation(
                  userId,
                  doc.id,
                );

                if (_isAccountDeletionInProgress) return;

                // Never overwrite a local operation waiting to sync.
                if (hasPending) continue;

                if (change.type.toString().split('.').last == 'removed') {
                  await _database.deleteNote(userId, doc.id);
                  _notes.removeWhere((note) => note.id == doc.id);
                  continue;
                }

                final data = doc.data();

                if (data == null) continue;

                if (data['deleted'] == true) {
                  await _database.deleteNote(userId, doc.id);
                  _notes.removeWhere((note) => note.id == doc.id);
                  continue;
                }

                final cloudNote = Note.fromFirestore(doc.id, data);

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

              if (!_isAccountDeletionInProgress) {
                await _flushPendingQueue();
              }

              if (!_isLoading && !_isAccountDeletionInProgress) {
                notifyListeners();
              }
            } catch (e) {
              debugPrint('Cloud listener processing error: $e');
            } finally {
              _activeCloudCallbacks--;
            }
          },
          onError: (Object error) {
            if (_isAccountDeletionInProgress || _isDisposed) {
              return;
            }

            _syncMessage =
                'Cloud connection interrupted. Retrying automatically.';

            debugPrint('Cloud listener error: $error');

            _scheduleSyncRetry(fullSync: true);

            notifyListeners();
          },
        );
  }

  // ---------------------------------------------------------------------------
  // ACCOUNT DELETION GUARD
  // ---------------------------------------------------------------------------

  void _checkAccountDeletion() {
    if (_isAccountDeletionInProgress) {
      throw StateError('Account deletion is in progress. Please wait.');
    }
  }

  // ---------------------------------------------------------------------------
  // CREATE NOTE
  // ---------------------------------------------------------------------------

  Future<void> addNote({
    required String title,
    required String content,
    required int colorValue,
    bool isPinned = false,
    String? category,
    List<String> tags = const [],
  }) async {
    _checkAccountDeletion();

    final now = DateTime.now();

    final note = Note(
      id: _uuid.v4(),
      title: title.trim(),
      content: content.trim(),
      colorValue: colorValue,
      isPinned: isPinned,
      category: _normalizeCategory(category),
      tags: _normalizeTags(tags),
      isInTrash: false,
      trashedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    await _database.insertNote(userId, note);
    await _database.enqueueNoteUpload(userId, note);

    _notes.add(note);
    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  // ---------------------------------------------------------------------------
  // UPDATE NOTE
  // ---------------------------------------------------------------------------

  Future<void> updateNote(Note note) async {
    final normalizedCategory = _normalizeCategory(note.category);

    final updatedNote = note.copyWith(
      category: normalizedCategory,
      clearCategory: normalizedCategory == null,
      tags: _normalizeTags(note.tags),
      updatedAt: DateTime.now(),
    );

    await _database.updateNote(userId, updatedNote);
    await _database.enqueueNoteUpload(userId, updatedNote);

    final index = _notes.indexWhere((item) => item.id == note.id);

    if (index != -1) {
      _notes[index] = updatedNote;
      notifyListeners();
    }

    unawaited(_flushPendingQueue());
  }

  // ---------------------------------------------------------------------------
  // MOVE NOTE TO TRASH
  // ---------------------------------------------------------------------------

  Future<void> moveToTrash(Note note) async {
    _checkAccountDeletion();

    final now = DateTime.now();

    final trashedNote = note.copyWith(
      isInTrash: true,
      trashedAt: now,
      updatedAt: now,
    );

    await _database.updateNote(userId, trashedNote);
    await _database.enqueueNoteUpload(userId, trashedNote);

    final index = _notes.indexWhere((item) => item.id == note.id);

    if (index != -1) {
      _notes[index] = trashedNote;
    } else {
      _notes.add(trashedNote);
    }

    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  // ---------------------------------------------------------------------------
  // RESTORE NOTE FROM TRASH
  // ---------------------------------------------------------------------------

  Future<void> restoreFromTrash(Note note) async {
    _checkAccountDeletion();

    final restoredNote = note.copyWith(
      isInTrash: false,
      clearTrashedAt: true,
      updatedAt: DateTime.now(),
    );

    await _database.updateNote(userId, restoredNote);
    await _database.enqueueNoteUpload(userId, restoredNote);

    final index = _notes.indexWhere((item) => item.id == note.id);

    if (index != -1) {
      _notes[index] = restoredNote;
    } else {
      _notes.add(restoredNote);
    }

    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  // ---------------------------------------------------------------------------
  // PERMANENT DELETE
  // ---------------------------------------------------------------------------

  Future<void> permanentlyDeleteNote(String id) async {
    _checkAccountDeletion();

    final deletedAt = DateTime.now();

    // Save the tombstone operation before deleting the local note.
    await _database.enqueueNoteDeletion(userId, id, deletedAt);

    await _database.deleteNote(userId, id);

    _notes.removeWhere((note) => note.id == id);
    notifyListeners();

    unawaited(_flushPendingQueue());
  }

  /// Retained for compatibility with existing code.
  /// This performs permanent deletion.
  Future<void> deleteNote(String id) async {
    await permanentlyDeleteNote(id);
  }

  /// Retained for compatibility with the existing Undo action.
  /// Restoring creates a newer cloud version than the deletion marker.
  Future<void> restoreNote(Note note) async {
    await restoreFromTrash(note);
  }

  // ---------------------------------------------------------------------------
  // PINNING
  // ---------------------------------------------------------------------------

  Future<void> togglePin(Note note) async {
    await updateNote(note.copyWith(isPinned: !note.isPinned));
  }

  // ---------------------------------------------------------------------------
  // SEARCH AND FILTERS
  // ---------------------------------------------------------------------------

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setCategoryFilter(String? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setTagFilter(String? tag) {
    _selectedTag = tag;
    notifyListeners();
  }

  void setPinnedFilter(bool value) {
    _showPinnedOnly = value;
    notifyListeners();
  }

  void setSortOption(NoteSortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = null;
    _selectedTag = null;
    _showPinnedOnly = false;

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // VIEW
  // ---------------------------------------------------------------------------

  void toggleView() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // THEME
  // ---------------------------------------------------------------------------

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

  // ---------------------------------------------------------------------------
  // ACCOUNT DELETION SYNC PROTECTION
  // ---------------------------------------------------------------------------

  Future<void> pauseSyncForAccountDeletion() async {
    _isAccountDeletionInProgress = true;

    await _cloudSubscription?.cancel();
    _cloudSubscription = null;

    // Wait for all already-running sync work to finish.
    while (_isFlushingQueue || _isSyncing || _activeCloudCallbacks > 0) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  Future<void> resumeSyncAfterAccountDeletion({
    required bool cloudNotesDeleted,
  }) async {
    _isAccountDeletionInProgress = false;

    if (cloudNotesDeleted) {
      _notes.clear();
      _syncMessage = 'Synced';

      notifyListeners();

      _startCloudListener();
      return;
    }

    await _initialCloudSync();
    _startCloudListener();
  }

  // ---------------------------------------------------------------------------
  // DISPOSE
  // ---------------------------------------------------------------------------

  @override
  void dispose() {
    _isDisposed = true;

    _syncRetryTimer?.cancel();
    _syncRetryTimer = null;

    WidgetsBinding.instance.removeObserver(this);

    _cloudSubscription?.cancel();

    super.dispose();
  }
}
