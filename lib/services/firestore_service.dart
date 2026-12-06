import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/note_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _notesCollection(String userId) {
    return _firestore.collection('users').doc(userId).collection('notes');
  }

  Future<List<Note>> fetchNotes(String userId) async {
    final snapshot = await _notesCollection(userId).get();

    return snapshot.docs
        .where((doc) => doc.data()['deleted'] != true)
        .map((doc) => Note.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  Future<Map<String, DateTime>> fetchDeletedNotes(String userId) async {
    final snapshot = await _notesCollection(userId).get();

    final deletedNotes = <String, DateTime>{};

    for (final doc in snapshot.docs) {
      final data = doc.data();

      if (data['deleted'] != true) continue;

      final value = data['updatedAt'];

      DateTime? deletedAt;

      if (value is Timestamp) {
        deletedAt = value.toDate();
      } else if (value is DateTime) {
        deletedAt = value;
      } else if (value is int) {
        deletedAt = DateTime.fromMillisecondsSinceEpoch(value);
      }

      if (deletedAt != null) {
        deletedNotes[doc.id] = deletedAt;
      }
    }

    return deletedNotes;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotes(String userId) {
    return _notesCollection(userId).snapshots();
  }

  Future<void> saveNote(String userId, Note note) async {
    await _notesCollection(userId)
        .doc(note.id)
        .set({...note.toFirestore(), 'deleted': false});
  }

  Future<void> saveDeletion(
    String userId,
    String noteId,
    DateTime deletedAt,
  ) async {
    await _notesCollection(userId)
        .doc(noteId)
        .set({'deleted': true, 'updatedAt': Timestamp.fromDate(deletedAt)});
  }

  // Kept for compatibility with any existing callers.
  // This now creates a deletion marker instead of physically deleting.
  Future<void> deleteNote(String userId, String noteId) async {
    await saveDeletion(userId, noteId, DateTime.now());
  }
}
