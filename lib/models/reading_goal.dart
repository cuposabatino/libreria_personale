class ReadingGoal {
  final int? id;
  final int year;
  final int targetBooks;
  final int targetPages;

  ReadingGoal({
    this.id,
    required this.year,
    this.targetBooks = 12,
    this.targetPages = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'year': year,
      'target_books': targetBooks,
      'target_pages': targetPages,
    };
  }

  factory ReadingGoal.fromMap(Map<String, dynamic> map) {
    return ReadingGoal(
      id: map['id'] as int?,
      year: map['year'] as int,
      targetBooks: (map['target_books'] as int?) ?? 12,
      targetPages: (map['target_pages'] as int?) ?? 0,
    );
  }
}