class Category {
  final int? id;
  final String name;
  final String? description;
  final String? notes;
  final String colorHex;

  Category({
    this.id,
    required this.name,
    this.description,
    this.notes,
    this.colorHex = '#6750A4',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'notes': notes,
      'color_hex': colorHex,
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] as int?,
      name: map['name'] as String,
      description: map['description'] as String?,
      notes: map['notes'] as String?,
      colorHex: (map['color_hex'] as String?) ?? '#6750A4',
    );
  }

  Category copyWith({
    int? id,
    String? name,
    String? description,
    String? notes,
    String? colorHex,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      notes: notes ?? this.notes,
      colorHex: colorHex ?? this.colorHex,
    );
  }
}