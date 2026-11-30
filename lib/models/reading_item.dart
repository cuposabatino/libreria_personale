class ReadingItem {
  final int? id;
  final String title;
  final int? authorId;
  final int? categoryId;
  final String type; // 'Libro', 'Fumetto', 'Articolo', 'Saggio'
  final int? publicationYear;
  final int totalPages;
  final int currentPage;
  final String status; // 'Da leggere', 'In lettura', 'Letto'
  final double rating;
  final String? notes;
  final String createdAt;
  final String? completedAt;

  // Campi di supporto (popolati da eventuali JOIN, non salvati in toMap)
  final String? authorName;
  final String? categoryName;

  ReadingItem({
    this.id,
    required this.title,
    this.authorId,
    this.categoryId,
    this.type = 'Libro',
    this.publicationYear,
    this.totalPages = 0,
    this.currentPage = 0,
    this.status = 'Da leggere',
    this.rating = 0.0,
    this.notes,
    required this.createdAt,
    this.completedAt,
    this.authorName,
    this.categoryName,
  });

  double get progress {
    if (totalPages <= 0) return 0.0;
    return (currentPage / totalPages).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'author_id': authorId,
      'category_id': categoryId,
      'type': type,
      'publication_year': publicationYear,
      'total_pages': totalPages,
      'current_page': currentPage,
      'status': status,
      'rating': rating,
      'notes': notes,
      'created_at': createdAt,
      'completed_at': completedAt,
    };
  }

  factory ReadingItem.fromMap(Map<String, dynamic> map) {
    return ReadingItem(
      id: map['id'] as int?,
      title: map['title'] as String,
      authorId: map['author_id'] as int?,
      categoryId: map['category_id'] as int?,
      type: (map['type'] as String?) ?? 'Libro',
      publicationYear: map['publication_year'] as int?,
      totalPages: (map['total_pages'] as int?) ?? 0,
      currentPage: (map['current_page'] as int?) ?? 0,
      status: (map['status'] as String?) ?? 'Da leggere',
      rating: ((map['rating'] as num?) ?? 0.0).toDouble(),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      completedAt: map['completed_at'] as String?,
      authorName: map['author_name'] as String?,
      categoryName: map['category_name'] as String?,
    );
  }

  ReadingItem copyWith({
    int? id,
    String? title,
    int? authorId,
    int? categoryId,
    String? type,
    int? publicationYear,
    int? totalPages,
    int? currentPage,
    String? status,
    double? rating,
    String? notes,
    String? createdAt,
    String? completedAt,
    String? authorName,
    String? categoryName,
  }) {
    return ReadingItem(
      id: id ?? this.id,
      title: title ?? this.title,
      authorId: authorId ?? this.authorId,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      publicationYear: publicationYear ?? this.publicationYear,
      totalPages: totalPages ?? this.totalPages,
      currentPage: currentPage ?? this.currentPage,
      status: status ?? this.status,
      rating: rating ?? this.rating,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      authorName: authorName ?? this.authorName,
      categoryName: categoryName ?? this.categoryName,
    );
  }
}