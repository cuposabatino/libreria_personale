class Author {
  final int? id;
  final String name;
  final String? description;
  final String? notes;
  final bool isFavorite;

  Author({
    this.id,
    required this.name,
    this.description,
    this.notes,
    this.isFavorite = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'notes': notes,
      'is_favorite': isFavorite ? 1 : 0,
    };
  }

  factory Author.fromMap(Map<String, dynamic> map) {
    return Author(
      id: map['id'] as int?,
      name: map['name'] as String,
      description: map['description'] as String?,
      notes: map['notes'] as String?,
      isFavorite: (map['is_favorite'] ?? 0) == 1,
    );
  }

  Author copyWith({
    int? id,
    String? name,
    String? description,
    String? notes,
    bool? isFavorite,
  }) {
    return Author(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      notes: notes ?? this.notes,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}