class ReadingList {
  final int? id;
  final String name;
  final String? description;
  final String status;
  final String? notes;

  ReadingList({
    this.id,
    required this.name,
    this.description,
    this.status = 'Attiva',
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'status': status,
      'notes': notes,
    };
  }

  factory ReadingList.fromMap(Map<String, dynamic> map) {
    return ReadingList(
      id: map['id'] as int?,
      name: map['name'] as String,
      description: map['description'] as String?,
      status: (map['status'] as String?) ?? 'Attiva',
      notes: map['notes'] as String?,
    );
  }

  ReadingList copyWith({
    int? id,
    String? name,
    String? description,
    String? status,
    String? notes,
  }) {
    return ReadingList(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      status: status ?? this.status,
      notes: notes ?? this.notes,
    );
  }
}