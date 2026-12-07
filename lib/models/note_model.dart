import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

class Note {
  final String id;
  final String title;
  final String content;
  final int colorValue;
  final bool isPinned;

  // Milestone 3 fields.
  final String? category;
  final List<String> tags;
  final bool isInTrash;
  final DateTime? trashedAt;

  final DateTime createdAt;
  final DateTime updatedAt;

  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.colorValue,
    required this.isPinned,
    this.category,
    this.tags = const [],
    this.isInTrash = false,
    this.trashedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  Note copyWith({
    String? title,
    String? content,
    int? colorValue,
    bool? isPinned,
    String? category,
    bool clearCategory = false,
    List<String>? tags,
    bool? isInTrash,
    DateTime? trashedAt,
    bool clearTrashedAt = false,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      colorValue: colorValue ?? this.colorValue,
      isPinned: isPinned ?? this.isPinned,
      category: clearCategory ? null : category ?? this.category,
      tags: tags ?? this.tags,
      isInTrash: isInTrash ?? this.isInTrash,
      trashedAt: clearTrashedAt ? null : trashedAt ?? this.trashedAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // SQLITE FORMAT
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'color_value': colorValue,
      'is_pinned': isPinned ? 1 : 0,
      'category': category,
      'tags': jsonEncode(tags),
      'is_in_trash': isInTrash ? 1 : 0,
      'trashed_at': trashedAt?.millisecondsSinceEpoch,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory Note.fromMap(Map<String, dynamic> map) {
    return Note(
      id: map['id'] as String,
      title: map['title'] as String? ?? '',
      content: map['content'] as String? ?? '',
      colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFFFFFFFF,
      isPinned: _readBool(map['is_pinned']),
      category: map['category'] as String?,
      tags: _readTags(map['tags']),
      isInTrash: _readBool(map['is_in_trash']),
      trashedAt: _readNullableDate(map['trashed_at']),
      createdAt: _readDate(map['created_at']),
      updatedAt: _readDate(map['updated_at']),
    );
  }

  // ---------------------------------------------------------------------------
  // FIRESTORE FORMAT
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'content': content,
      'colorValue': colorValue,
      'isPinned': isPinned,
      'category': category,
      'tags': tags,
      'isInTrash': isInTrash,
      'trashedAt': trashedAt == null ? null : Timestamp.fromDate(trashedAt!),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory Note.fromFirestore(String id, Map<String, dynamic> map) {
    return Note(
      id: id,
      title: map['title'] as String? ?? '',
      content: map['content'] as String? ?? '',
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
      isPinned: map['isPinned'] as bool? ?? false,
      category: map['category'] as String?,
      tags: _readTags(map['tags']),
      isInTrash: map['isInTrash'] as bool? ?? false,
      trashedAt: _readNullableDate(map['trashedAt']),
      createdAt: _readDate(map['createdAt']),
      updatedAt: _readDate(map['updatedAt']),
    );
  }

  // ---------------------------------------------------------------------------
  // CONVERSION HELPERS
  // ---------------------------------------------------------------------------

  static bool _readBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return false;
  }

  static List<String> _readTags(dynamic value) {
    if (value == null) return const [];

    if (value is List) {
      return value
          .whereType<String>()
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toList();
    }

    if (value is String) {
      try {
        final decoded = jsonDecode(value);

        if (decoded is List) {
          return decoded
              .whereType<String>()
              .map((tag) => tag.trim())
              .where((tag) => tag.isNotEmpty)
              .toList();
        }
      } catch (_) {
        // An invalid or older tags value is treated as an empty list.
      }
    }

    return const [];
  }

  static DateTime _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }

    return DateTime.now();
  }

  static DateTime? _readNullableDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }

    return null;
  }
}
