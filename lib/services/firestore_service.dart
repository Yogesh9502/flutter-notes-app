import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/note_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _notesCollection(String userId) {
    return _firestore.collection('users').doc(userId).collection('notes');
  }

  // ---------------------------------------------------------------------------
  // FETCH ACTIVE AND TRASHED NOTES
  // ---------------------------------------------------------------------------

  Future<List<Note>> fetchNotes(String userId) async {
    final snapshot = await _notesCollection(userId)
        .get(const GetOptions(source: Source.server));

    return snapshot.docs
        .where((doc) => doc.data()['deleted'] != true)
        .map((doc) => Note.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // FETCH PERMANENT DELETION MARKERS
  // ---------------------------------------------------------------------------

  Future<Map<String, DateTime>> fetchDeletedNotes(String userId) async {
    final snapshot = await _notesCollection(userId)
        .get(const GetOptions(source: Source.server));

    final deletedNotes = <String, DateTime>{};

    for (final doc in snapshot.docs) {
      final data = doc.data();

      if (data['deleted'] == true) {
        final value = data['updatedAt'];

        if (value is Timestamp) {
          deletedNotes[doc.id] = value.toDate();
        } else if (value is DateTime) {
          deletedNotes[doc.id] = value;
        } else if (value is int) {
          deletedNotes[doc.id] = DateTime.fromMillisecondsSinceEpoch(value);
        }
      }
    }

    return deletedNotes;
  }

  // ---------------------------------------------------------------------------
  // REAL-TIME NOTES STREAM
  // ---------------------------------------------------------------------------

  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotes(String userId) {
    return _notesCollection(userId).snapshots();
  }

  // ---------------------------------------------------------------------------
  // SAVE OR UPDATE NOTE
  // ---------------------------------------------------------------------------

  Future<void> saveNote(String userId, Note note) async {
    await _notesCollection(userId)
        .doc(note.id)
        .set({...note.toFirestore(), 'deleted': false});
  }

  // ---------------------------------------------------------------------------
  // SAVE PERMANENT DELETION MARKER
  // ---------------------------------------------------------------------------

  Future<void> saveDeletion(
    String userId,
    String noteId,
    DateTime deletedAt,
  ) async {
    await _notesCollection(userId)
        .doc(noteId)
        .set({'deleted': true, 'updatedAt': Timestamp.fromDate(deletedAt)});
  }

  Future<void> deleteNote(String userId, String noteId) async {
    await saveDeletion(userId, noteId, DateTime.now());
  }

  // ---------------------------------------------------------------------------
  // DELETE ALL CLOUD NOTES DURING ACCOUNT DELETION
  // ---------------------------------------------------------------------------

  Future<void> deleteAllNotes(String userId) async {
    final collection = _notesCollection(userId);

    while (true) {
      final snapshot = await collection
          .limit(450)
          .get(const GetOptions(source: Source.server));

      if (snapshot.docs.isEmpty) {
        break;
      }

      final batch = _firestore.batch();

      for (final document in snapshot.docs) {
        batch.delete(document.reference);
      }

      await batch.commit();

      if (snapshot.docs.length < 450) {
        break;
      }
    }
  }
}
