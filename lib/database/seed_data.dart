import 'package:sqflite/sqflite.dart';
import 'database_helper.dart';

class SeedData {
  static Future<void> seedIfEmpty() async {
    final db = await DatabaseHelper.instance.database;

    // Controlla se il database è già stato popolato
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM items'),
    );
    if (count != null && count > 0) return;

    await db.transaction((txn) async {
      // 1. Autori
      final orwellId = await txn.insert('authors', {
        'name': 'George Orwell',
        'description': 'Scrittore e giornalista britannico.',
        'notes': 'Maestro della distopia politica.',
        'is_favorite': 1,
      });
      final calvinoId = await txn.insert('authors', {
        'name': 'Italo Calvino',
        'description': 'Uno dei narratori italiani più importanti del Novecento.',
        'notes': 'Stile limpido e immaginativo.',
        'is_favorite': 1,
      });
      final odaId = await txn.insert('authors', {
        'name': 'Eiichiro Oda',
        'description': 'Fumettista giapponese, creatore di One Piece.',
        'notes': 'World-building eccezionale.',
        'is_favorite': 0,
      });
      final martinId = await txn.insert('authors', {
        'name': 'Robert C. Martin',
        'description': 'Ingegnere del software e autore tecnico (Uncle Bob).',
        'notes': 'Riferimento per codice pulito e architettura.',
        'is_favorite': 0,
      });

      // 2. Categorie / Generi
      final distopiaId = await txn.insert('categories', {
        'name': 'Distopia',
        'description': 'Romanzi ambientati in società distopiche.',
        'color_hex': '#D32F2F',
      });
      final narrativaId = await txn.insert('categories', {
        'name': 'Narrativa',
        'description': 'Romanzi e racconti classici e contemporanei.',
        'color_hex': '#1976D2',
      });
      final mangaId = await txn.insert('categories', {
        'name': 'Manga',
        'description': 'Fumetti giapponesi.',
        'color_hex': '#F57C00',
      });
      final informaticaId = await txn.insert('categories', {
        'name': 'Informatica',
        'description': 'Manuali tecnici, ingegneria del software e saggi.',
        'color_hex': '#388E3C',
      });

      // 3. Contenuti di lettura
      final item1984 = await txn.insert('items', {
        'title': '1984',
        'author_id': orwellId,
        'category_id': distopiaId,
        'type': 'Libro',
        'publication_year': 1949,
        'total_pages': 328,
        'current_page': 328,
        'status': 'Letto',
        'rating': 5.0,
        'notes': 'Capolavoro assoluto, finale indimenticabile.',
        'created_at': '2026-01-10',
        'completed_at': '2026-02-04',
      });

      final itemCitta = await txn.insert('items', {
        'title': 'Le città invisibili',
        'author_id': calvinoId,
        'category_id': narrativaId,
        'type': 'Libro',
        'publication_year': 1972,
        'total_pages': 164,
        'current_page': 95,
        'status': 'In lettura',
        'rating': 4.5,
        'notes': 'Da leggere lentamente, un capitolo alla volta.',
        'created_at': '2026-10-15',
        'completed_at': null,
      });

      final itemCleanCode = await txn.insert('items', {
        'title': 'Clean Code',
        'author_id': martinId,
        'category_id': informaticaId,
        'type': 'Saggio',
        'publication_year': 2008,
        'total_pages': 464,
        'current_page': 210,
        'status': 'In lettura',
        'rating': 4.0,
        'notes': 'Utile per il progetto universitario.',
        'created_at': '2026-09-20',
        'completed_at': null,
      });

      final itemOnePiece = await txn.insert('items', {
        'title': 'One Piece - Vol. 1',
        'author_id': odaId,
        'category_id': mangaId,
        'type': 'Fumetto',
        'publication_year': 1997,
        'total_pages': 208,
        'current_page': 208,
        'status': 'Letto',
        'rating': 4.5,
        'notes': 'Inizio iconico.',
        'created_at': '2026-05-01',
        'completed_at': '2026-05-03',
      });

      final itemFattoria = await txn.insert('items', {
        'title': 'La fattoria degli animali',
        'author_id': orwellId,
        'category_id': distopiaId,
        'type': 'Libro',
        'publication_year': 1945,
        'total_pages': 144,
        'current_page': 0,
        'status': 'Da leggere',
        'rating': 0.0,
        'notes': 'Prossima lettura breve.',
        'created_at': '2026-11-12',
        'completed_at': null,
      });

      // 4. Liste di lettura personalizzate
      final listPreferiti = await txn.insert('reading_lists', {
        'name': 'Preferiti di sempre',
        'description': 'I titoli che consiglierei a chiunque.',
        'status': 'Attiva',
        'notes': 'Aggiornata nel 2026',
      });

      final listUni = await txn.insert('reading_lists', {
        'name': 'Studio & Università',
        'description': 'Manuali e saggi tecnici da studiare.',
        'status': 'Attiva',
        'notes': 'Priorità alta',
      });

      // 5. Associazioni Liste <-> Contenuti (N:M)
      await txn.insert('list_items', {
        'list_id': listPreferiti,
        'item_id': item1984,
        'position': 0,
      });
      await txn.insert('list_items', {
        'list_id': listPreferiti,
        'item_id': itemOnePiece,
        'position': 1,
      });
      await txn.insert('list_items', {
        'list_id': listUni,
        'item_id': itemCleanCode,
        'position': 0,
      });

      // 6. Sessioni di lettura (Diario)
      await txn.insert('reading_sessions', {
        'item_id': itemCitta,
        'date': '2026-11-20',
        'pages_read': 30,
        'duration_minutes': 45,
        'notes': 'Bellissime le descrizioni delle città sottili.',
        'partial_rating': 5,
      });
      await txn.insert('reading_sessions', {
        'item_id': itemCleanCode,
        'date': '2026-11-24',
        'pages_read': 40,
        'duration_minutes': 60,
        'notes': 'Capitolo sulle funzioni brevi e naming.',
        'partial_rating': 4,
      });
      await txn.insert('reading_sessions', {
        'item_id': item1984,
        'date': '2026-02-04',
        'pages_read': 55,
        'duration_minutes': 75,
        'notes': 'Concluso il romanzo, finale potentissimo.',
        'partial_rating': 5,
      });

      // 7. Note, Recensioni e Citazioni
      await txn.insert('entries', {
        'item_id': item1984,
        'entry_type': 'Citazione',
        'content': 'Chi controlla il passato controlla il futuro: chi controlla il presente controlla il passato.',
        'date': '2026-01-22',
        'page_number': 44,
        'rating': 5.0,
        'tags': 'politica, memoria',
        'is_favorite': 1,
      });
      await txn.insert('entries', {
        'item_id': item1984,
        'entry_type': 'Recensione',
        'content': 'Un libro che resta attualissimo nonostante sia stato scritto nel 1949.',
        'date': '2026-02-05',
        'page_number': null,
        'rating': 5.0,
        'tags': 'recensione, classico',
        'is_favorite': 1,
      });
      await txn.insert('entries', {
        'item_id': itemCleanCode,
        'entry_type': 'Nota',
        'content': 'Ricordarsi di mantenere i metodi corti e con una sola responsabilità.',
        'date': '2026-11-24',
        'page_number': 35,
        'rating': null,
        'tags': 'flutter, best-practice',
        'is_favorite': 0,
      });

      // 8. Obiettivo di lettura annuale
      await txn.insert('reading_goals', {
        'year': 2026,
        'target_books': 12,
        'target_pages': 3000,
      });
    });
  }
}