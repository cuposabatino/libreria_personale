class ReadingSession {
  final int? id;
  final int itemId;
  final String date;
  final int pagesRead;
  final int durationMinutes;
  final String? notes;
  final int? partialRating;

  // Campo di supporto per mostrare il titolo nel diario
  final String? itemTitle;

  ReadingSession({
    this.id,
    required this.itemId,
    required this.date,
    this.pagesRead = 0,
    this.durationMinutes = 0,
    this.notes,
    this.partialRating,
    this.itemTitle,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'item_id': itemId,
      'date': date,
      'pages_read': pagesRead,
      'duration_minutes': durationMinutes,
      'notes': notes,
      'partial_rating': partialRating,
    };
  }

  factory ReadingSession.fromMap(Map<String, dynamic> map) {
    return ReadingSession(
      id: map['id'] as int?,
      itemId: map['item_id'] as int,
      date: map['date'] as String,
      pagesRead: (map['pages_read'] as int?) ?? 0,
      durationMinutes: (map['duration_minutes'] as int?) ?? 0,
      notes: map['notes'] as String?,
      partialRating: map['partial_rating'] as int?,
      itemTitle: map['item_title'] as String?,
    );
  }
}