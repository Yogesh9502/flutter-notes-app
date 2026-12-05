
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';
import '../models/note_model.dart';

class NotesProvider extends ChangeNotifier {
  final DatabaseHelper _database = DatabaseHelper.instance;
  final Uuid _uuid = const Uuid();

  List<Note> _notes = [];

  bool _isLoading = true;
  bool _isDarkMode = false;
  bool _isGridView = true;

  String _searchQuery = '';

  String? _errorMessage;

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
  String? get errorMessage => _errorMessage;

  int get totalNotes => _notes.length;

  int get pinnedNotes =>
      _notes.where((note) => note.isPinned).length;

  Future<void> initialize() async {
    await loadTheme();
    await loadNotes();
  }

  Future<void> loadNotes() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _notes = await _database.getNotes();
    } catch (e) {
      _errorMessage = 'Unable to load notes: $e';
    }

    _isLoading = false;
    notifyListeners();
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

    await _database.insertNote(note);

    _notes.add(note);
    notifyListeners();
  }

  Future<void> updateNote(Note note) async {
    final updatedNote = note.copyWith(
      updatedAt: DateTime.now(),
    );

    await _database.updateNote(updatedNote);

    final index = _notes.indexWhere(
      (item) => item.id == note.id,
    );

    if (index != -1) {
      _notes[index] = updatedNote;
      notifyListeners();
    }
  }

  Future<void> deleteNote(String id) async {
    await _database.deleteNote(id);

    _notes.removeWhere((note) => note.id == id);
    notifyListeners();
  }

  Future<void> restoreNote(Note note) async {
    await _database.insertNote(note);

    _notes.add(note);
    notifyListeners();
  }

  Future<void> togglePin(Note note) async {
    await updateNote(
      note.copyWith(isPinned: !note.isPinned),
    );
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
}
