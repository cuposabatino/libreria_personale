class Entry {
  final int? id;
  final int itemId;
  final String entryType; // 'Nota', 'Recensione', 'Citazione'
  final String content;
  final String date;
  final int? pageNumber;
  final double? rating;
  final String? tags;
  final bool isFavorite;

  final String? itemTitle;

  Entry({
    this.id,
    required this.itemId,
    required this.entryType,
    required this.content,
    required this.date,
    this.pageNumber,
    this.rating,
    this.tags,
    this.isFavorite = false,
    this.itemTitle,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'item_id': itemId,
      'entry_type': entryType,
      'content': content,
      'date': date,
      'page_number': pageNumber,
      'rating': rating,
      'tags': tags,
      'is_favorite': isFavorite ? 1 : 0,
    };
  }

  factory Entry.fromMap(Map<String, dynamic> map) {
    return Entry(
      id: map['id'] as int?,
      itemId: map['item_id'] as int,
      entryType: map['entry_type'] as String,
      content: map['content'] as String,
      date: map['date'] as String,
      pageNumber: map['page_number'] as int?,
      rating: (map['rating'] as num?)?.toDouble(),
      tags: map['tags'] as String?,
      isFavorite: (map['is_favorite'] ?? 0) == 1,
      itemTitle: map['item_title'] as String?,
    );
  }
}