
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_app/models/note_model.dart';

void main() {
  group('Note model tests', () {
    test('Note should convert to and from a map', () {
      final now = DateTime.now();

      final note = Note(
        id: 'test-note-1',
        title: 'Test title',
        content: 'Test content',
        colorValue: 0xFFFFF1B8,
        isPinned: true,
        createdAt: now,
        updatedAt: now,
      );

      final restored = Note.fromMap(note.toMap());

      expect(restored.id, note.id);
      expect(restored.title, note.title);
      expect(restored.content, note.content);
      expect(restored.colorValue, note.colorValue);
      expect(restored.isPinned, true);
    });
  });
}
