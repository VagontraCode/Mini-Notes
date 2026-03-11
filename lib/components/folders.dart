import 'dart:ui';

class Folders {
  final int? id; // Optional for new folders
  final String name;
  final Color color;

  Folders({this.id, required this.name, required this.color});

  factory Folders.fromMap(Map<String, dynamic> map) {
    return Folders(
      id: map['id'] as int?,
      name: map['name'] as String,
      color: Color(int.parse(map['color'] as String)),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'color': color.toARGB32().toString(), // Store color as a string
    };
  }

  Folders copyWith({String? name, Color? color}) {
    return Folders(name: name ?? this.name, color: color ?? this.color);
  }
}
