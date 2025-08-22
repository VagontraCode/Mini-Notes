import 'dart:ui';

class Notes {
  // Fields
  final int? id; // Optional for new notes
  final String title;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Color color; // Added color field
  final int? folderId; // Optional for folder association
  final bool isPinned;
  final bool isArchived;
  final bool isDeleted;

  // Constructor
  const Notes({
    this.id,
    required this.title,
    required this.description,
    this.createdAt,
    this.updatedAt,
    required this.color, // Required color parameter
    this.folderId,
    this.isPinned = false,
    this.isArchived = false,
    this.isDeleted = false,
  });

  factory Notes.fromMap(Map<String, dynamic> map) {
    return Notes(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'])
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'])
          : null,
      color: Color(int.parse(map['color'] as String)),
      folderId: map['folder_id'] as int?,
      isPinned: (map['is_pinned'] as int) == 1,
      isArchived: (map['is_archived'] as int) == 1,
      isDeleted: (map['is_deleted'] as int) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'color': color.toARGB32().toString(), // Store color as a string
      'folder_id': folderId,
      'is_pinned': isPinned ? 1 : 0,
      'is_archived': isArchived ? 1 : 0,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  Notes copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
    Color? color,
    int? folderId,
    bool? isPinned,
    bool? isArchived,
    bool? isDeleted,
  }) {
    return Notes(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      color: color ?? this.color,
      folderId: folderId ?? this.folderId,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }
}
