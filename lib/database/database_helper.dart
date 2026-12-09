import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  static const List<String> defaultGenres = [
    'Romanzo',
    'Fantasy',
    'Fantascienza',
    'Giallo / Thriller',
    'Storico',
    'Biografia',
    'Horror',
    'Distopia',
    'Avventura',
    'Filosofia',
    'Psicologia',
    'Divulgazione scientifica',
    'Informatica e Tecnologia',
  ];

  Future<void> syncGenres() async {
    final db = await database;

    // 1. Se esiste 'Manga' tra i generi/categorie, converte gli eventuali contenuti
    //    alla tipologia 'Manga' e rimuove 'Manga' dai generi
    final mangaCats = await db.query(
      'categories',
      where: 'LOWER(TRIM(name)) = ?',
      whereArgs: ['manga'],
    );
    for (final cat in mangaCats) {
      final catId = cat['id'] as int?;
      if (catId != null) {
        await db.update(
          'items',
          {'type': 'Manga', 'category_id': null},
          where: 'category_id = ?',
          whereArgs: [catId],
        );
        await db.delete('categories', where: 'id = ?', whereArgs: [catId]);
      }
    }

    // 2. Rimuove eventuali categorie che duplicano nomi di tipologie
    const invalidAsGenres = [
      'libro',
      'fumetto',
      'articolo',
      'saggio',
      'graphic novel',
      'rivista',
      'audiolibro',
      'e-book',
      'ebook',
      'manuale',
      'tesi / dispensa',
      'basi di dati',
      'controlli automatici',
    ];
    final existingCats = await db.query('categories');
    final existingNames = <String>{};

    for (final row in existingCats) {
      final id = row['id'] as int;
      final name = (row['name'] as String).trim();
      final lower = name.toLowerCase();

      if (invalidAsGenres.contains(lower) || existingNames.contains(lower)) {
        await db.update(
          'items',
          {'category_id': null},
          where: 'category_id = ?',
          whereArgs: [id],
        );
        await db.delete('categories', where: 'id = ?', whereArgs: [id]);
      } else {
        existingNames.add(lower);
      }
    }

    // 3. Inserisce i generi predefiniti mancanti
    for (final genre in defaultGenres) {
      if (!existingNames.contains(genre.toLowerCase())) {
        await db.insert('categories', {'name': genre});
      }
    }
  }

  /// Popola 10 contenuti extra, 5 liste di lettura, 10 sessioni e varie
  /// note/citazioni/recensioni (eseguito una sola volta senza duplicati).
  Future<void> seedExtraShowcaseData() async {
    final db = await database;

    Future<int> getOrCreateAuthor(String name) async {
      final rows = await db.query(
        'authors',
        where: 'LOWER(TRIM(name)) = ?',
        whereArgs: [name.trim().toLowerCase()],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first['id'] as int;
      return await db.insert('authors', {'name': name.trim()});
    }

    Future<int> getOrCreateCategory(String name) async {
      final rows = await db.query(
        'categories',
        where: 'LOWER(TRIM(name)) = ?',
        whereArgs: [name.trim().toLowerCase()],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first['id'] as int;
      return await db.insert('categories', {'name': name.trim()});
    }

    // --- 1. 10 NUOVI CONTENUTI IN LIBRERIA ---
    final booksData = [
      {
        'title': 'Il problema dei tre corpi',
        'author': 'Cixin Liu',
        'category': 'Fantascienza',
        'type': 'Libro',
        'year': 2008,
        'totalPages': 432,
        'currentPage': 432,
        'status': 'Letto',
        'rating': 4.8,
        'notes': 'Primo capitolo della trilogia della Memoria del Passato della Terra.',
        'createdAt': '2026-09-10',
        'completedAt': '2026-10-04',
      },
      {
        'title': 'La materia del cosmo',
        'author': 'Cixin Liu',
        'category': 'Fantascienza',
        'type': 'Libro',
        'year': 2008,
        'totalPages': 544,
        'currentPage': 280,
        'status': 'In lettura',
        'rating': 4.7,
        'notes': 'Teoria della foresta oscura e strategia dei Wallfacer.',
        'createdAt': '2026-10-12',
        'completedAt': null,
      },
      {
        'title': 'Delitto e castigo',
        'author': 'Fëdor Dostoevskij',
        'category': 'Romanzo',
        'type': 'Libro',
        'year': 1866,
        'totalPages': 672,
        'currentPage': 672,
        'status': 'Letto',
        'rating': 4.9,
        'notes': 'Introspezione psicologica di Raskolnikov a San Pietroburgo.',
        'createdAt': '2026-08-01',
        'completedAt': '2026-09-18',
      },
      {
        'title': 'Watchmen',
        'author': 'Alan Moore',
        'category': 'Distopia',
        'type': 'Graphic Novel',
        'year': 1987,
        'totalPages': 416,
        'currentPage': 416,
        'status': 'Letto',
        'rating': 4.9,
        'notes': 'Decostruzione del mito del supereroe durante la Guerra Fredda.',
        'createdAt': '2026-09-20',
        'completedAt': '2026-10-15',
      },
      {
        'title': 'Monster - Vol. 1',
        'author': 'Naoki Urasawa',
        'category': 'Giallo / Thriller',
        'type': 'Manga',
        'year': 1994,
        'totalPages': 424,
        'currentPage': 210,
        'status': 'In lettura',
        'rating': 4.6,
        'notes': 'Thriller psicologico ambientato nella Germania post-riunificazione.',
        'createdAt': '2026-11-02',
        'completedAt': null,
      },
      {
        'title': 'Pensieri lenti e veloci',
        'author': 'Daniel Kahneman',
        'category': 'Psicologia',
        'type': 'Saggio',
        'year': 2011,
        'totalPages': 540,
        'currentPage': 315,
        'status': 'In lettura',
        'rating': 4.5,
        'notes': 'Bias cognitivi, Sistema 1 e Sistema 2 nelle decisioni.',
        'createdAt': '2026-10-22',
        'completedAt': null,
      },
      {
        'title': 'Design Patterns',
        'author': 'Erich Gamma',
        'category': 'Informatica e Tecnologia',
        'type': 'Manuale',
        'year': 1994,
        'totalPages': 395,
        'currentPage': 395,
        'status': 'Letto',
        'rating': 4.7,
        'notes': 'Pattern creazionali, strutturali e comportamentali OOP.',
        'createdAt': '2026-07-15',
        'completedAt': '2026-08-29',
      },
      {
        'title': 'Shining',
        'author': 'Stephen King',
        'category': 'Horror',
        'type': 'Libro',
        'year': 1977,
        'totalPages': 512,
        'currentPage': 512,
        'status': 'Letto',
        'rating': 4.6,
        'notes': 'Isolamento invernale all’Overlook Hotel.',
        'createdAt': '2026-10-01',
        'completedAt': '2026-10-31',
      },
      {
        'title': 'Il mondo di Sofia',
        'author': 'Jostein Gaarder',
        'category': 'Filosofia',
        'type': 'Libro',
        'year': 1991,
        'totalPages': 552,
        'currentPage': 140,
        'status': 'In lettura',
        'rating': 4.4,
        'notes': 'Viaggio narrativo nella storia della filosofia occidentale.',
        'createdAt': '2026-11-18',
        'completedAt': null,
      },
      {
        'title': 'Breve storia del tempo',
        'author': 'Stephen Hawking',
        'category': 'Divulgazione scientifica',
        'type': 'Audiolibro',
        'year': 1988,
        'totalPages': 256,
        'currentPage': 0,
        'status': 'Da leggere',
        'rating': 0.0,
        'notes': 'Buchi neri, relatività e origine dell’universo.',
        'createdAt': '2026-12-01',
        'completedAt': null,
      },
    ];

    final insertedIds = <String, int>{};
    bool booksWereAlreadySeeded = false;

    for (final b in booksData) {
      final title = b['title'] as String;
      final existing = await db.query(
        'items',
        columns: ['id'],
        where: 'title = ?',
        whereArgs: [title],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        insertedIds[title] = existing.first['id'] as int;
        booksWereAlreadySeeded = true;
      } else {
        final authorId = await getOrCreateAuthor(b['author'] as String);
        final categoryId = await getOrCreateCategory(b['category'] as String);
        final id = await db.insert('items', {
          'title': title,
          'author_id': authorId,
          'category_id': categoryId,
          'type': b['type'],
          'publication_year': b['year'],
          'total_pages': b['totalPages'],
          'current_page': b['currentPage'],
          'status': b['status'],
          'rating': b['rating'],
          'notes': b['notes'],
          'created_at': b['createdAt'],
          'completed_at': b['completedAt'],
        });
        insertedIds[title] = id;
      }
    }

    // --- 2. 5 NUOVE LISTE DI LETTURA ---
    if (!booksWereAlreadySeeded) {
      final listsData = [
        {
          'name': 'Capolavori Sci-Fi & Distopia',
          'description': 'Romanzi e graphic novel visionari tra spazio e futuri alternativi.',
          'status': 'Attiva',
          'notes': 'Priorità alla trilogia di Cixin Liu.',
          'books': [
            'Il problema dei tre corpi',
            'La materia del cosmo',
            'Watchmen',
          ],
        },
        {
          'name': 'Classici Immortali',
          'description': 'Grandi romanzi della letteratura mondiale da rileggere e studiare.',
          'status': 'Completata',
          'notes': 'Completata con piena soddisfazione.',
          'books': [
            'Delitto e castigo',
            'Il mondo di Sofia',
          ],
        },
        {
          'name': 'Ingegneria & Mente',
          'description': 'Testi tecnici, architettura software e psicologia cognitiva.',
          'status': 'Attiva',
          'notes': 'Utili sia per esami sia per progettazione software.',
          'books': [
            'Design Patterns',
            'Pensieri lenti e veloci',
          ],
        },
        {
          'name': 'Notti Thriller & Horror',
          'description': 'Tensione psicologica, mistero e atmosfere inquietanti.',
          'status': 'Attiva',
          'notes': 'Perfetti per le letture serali.',
          'books': [
            'Shining',
            'Monster - Vol. 1',
          ],
        },
        {
          'name': 'Cosmo & Filosofia da Ascoltare',
          'description': 'Titoli selezionati per approfondire fisica teorica e pensiero.',
          'status': 'Da leggere',
          'notes': 'Da iniziare appena terminate le letture in corso.',
          'books': [
            'Breve storia del tempo',
            'Il mondo di Sofia',
          ],
        },
      ];

      for (final list in listsData) {
        final listId = await db.insert('reading_lists', {
          'name': list['name'],
          'description': list['description'],
          'status': list['status'],
          'notes': list['notes'],
        });
        final titles = list['books'] as List<String>;
        for (int i = 0; i < titles.length; i++) {
          final itemId = insertedIds[titles[i]];
          if (itemId != null) {
            await db.insert('list_items', {
              'list_id': listId,
              'item_id': itemId,
              'position': i + 1,
            });
          }
        }
      }
    }

    // --- 3. 10 SESSIONI DI LETTURA (tabella reading_sessions) ---
    final existingSessions = await db.query(
      'reading_sessions',
      where: 'notes LIKE ?',
      whereArgs: ['%sofoni e sul progetto Trisolaris%'],
      limit: 1,
    );

    if (existingSessions.isEmpty) {
      final sessionsData = [
        {
          'title': 'Il problema dei tre corpi',
          'date': '2026-10-04',
          'pages': 68,
          'minutes': 75,
          'rating': 5,
          'notes': 'Capitoli finali sui sofoni e sul progetto Trisolaris: ritmo altissimo.',
        },
        {
          'title': 'La materia del cosmo',
          'date': '2026-11-28',
          'pages': 52,
          'minutes': 60,
          'rating': 5,
          'notes': 'Luo Ji inizia a intuire gli assiomi della sociologia cosmica.',
        },
        {
          'title': 'Delitto e castigo',
          'date': '2026-09-18',
          'pages': 64,
          'minutes': 80,
          'rating': 5,
          'notes': 'Epilogo in Siberia con Sonja: chiusura emotiva straordinaria.',
        },
        {
          'title': 'Watchmen',
          'date': '2026-10-15',
          'pages': 70,
          'minutes': 65,
          'rating': 5,
          'notes': 'Struttura simmetrica delle tavole e colpo di scena di Ozymandias.',
        },
        {
          'title': 'Monster - Vol. 1',
          'date': '2026-12-03',
          'pages': 85,
          'minutes': 55,
          'rating': 5,
          'notes': 'Il dottor Tenma scopre la vera natura di Johan nove anni dopo.',
        },
        {
          'title': 'Pensieri lenti e veloci',
          'date': '2026-12-05',
          'pages': 40,
          'minutes': 50,
          'rating': 4,
          'notes': 'Approfondimento sull’euristica della disponibilità e sull’ancoraggio.',
        },
        {
          'title': 'Design Patterns',
          'date': '2026-08-29',
          'pages': 45,
          'minutes': 70,
          'rating': 5,
          'notes': 'Confronto pratico tra Strategy, Observer e Command.',
        },
        {
          'title': 'Shining',
          'date': '2026-10-31',
          'pages': 78,
          'minutes': 85,
          'rating': 5,
          'notes': 'Letto la notte di Halloween: tensione claustrofobica nella sala caldaie.',
        },
        {
          'title': 'Il mondo di Sofia',
          'date': '2026-12-07',
          'pages': 48,
          'minutes': 45,
          'rating': 4,
          'notes': 'Capitoli dedicati al mito della caverna di Platone e ad Aristotele.',
        },
        {
          'title': 'La materia del cosmo',
          'date': '2026-12-08',
          'pages': 44,
          'minutes': 50,
          'rating': 5,
          'notes': 'Seconda sessione serale: confronto tra le flotte terrestri e la sonda.',
        },
      ];

      for (final s in sessionsData) {
        final itemId = insertedIds[s['title'] as String];
        if (itemId != null) {
          await db.insert('reading_sessions', {
            'item_id': itemId,
            'date': s['date'],
            'pages_read': s['pages'],
            'duration_minutes': s['minutes'],
            'notes': s['notes'],
            'partial_rating': s['rating'],
          });
        }
      }
    }

    // --- 4. NOTE, CITAZIONI E RECENSIONI COLLEGATE ALLE SESSIONI ---
    final existingEntries = await db.query(
      'entries',
      where: 'content LIKE ?',
      whereArgs: ['%Fantascienza hard costruita con rigore scientifico%'],
      limit: 1,
    );

    if (existingEntries.isEmpty) {
      final entriesData = [
        {
          'title': 'Il problema dei tre corpi',
          'type': 'Recensione',
          'content':
              'Fantascienza hard costruita con rigore scientifico e grande respiro storico. L’idea dei sofoni e della civiltà trisolariana resta impressa a lungo.',
          'page': 432,
          'tags': 'scifi, cixinliu, capolavoro',
          'date': '2026-10-04',
          'isFavorite': 1,
        },
        {
          'title': 'Il problema dei tre corpi',
          'type': 'Citazione',
          'content':
              'Nella storia umana, ogni grande salto in avanti nella conoscenza è iniziato guardando il cielo con umiltà.',
          'page': 198,
          'tags': 'universo, scienza',
          'date': '2026-09-25',
          'isFavorite': 1,
        },
        {
          'title': 'La materia del cosmo',
          'type': 'Nota',
          'content':
              'I due assiomi della sociologia cosmica: 1) la sopravvivenza è il bisogno primario di ogni civiltà; 2) le civiltà crescono continuamente mentre la materia nell’universo resta costante.',
          'page': 265,
          'tags': 'forestaoscura, assiomi',
          'date': '2026-11-28',
          'isFavorite': 1,
        },
        {
          'title': 'Delitto e castigo',
          'type': 'Recensione',
          'content':
              'Un’indagine spietata e compassionevole sulla colpa, l’orgoglio intellettuale e la redenzione. Ogni dialogo con Porfirij Petrovič è un duello psicologico perfetto.',
          'page': 672,
          'tags': 'classici, psicologia, redenzione',
          'date': '2026-09-18',
          'isFavorite': 1,
        },
        {
          'title': 'Delitto e castigo',
          'type': 'Citazione',
          'content':
              'Il dolore e la sofferenza sono sempre inevitabili per una coscienza vasta e per un cuore profondo.',
          'page': 312,
          'tags': 'coscienza, dostoevskij',
          'date': '2026-09-04',
          'isFavorite': 1,
        },
        {
          'title': 'Watchmen',
          'type': 'Recensione',
          'content':
              'Opera fondamentale del fumetto moderno: montaggio cinematografico, personaggi moralmente complessi e una riflessione lucidissima sul potere.',
          'page': 416,
          'tags': 'graphicnovel, alanmoore',
          'date': '2026-10-15',
          'isFavorite': 1,
        },
        {
          'title': 'Watchmen',
          'type': 'Citazione',
          'content': 'Chi sorveglia i sorveglianti?',
          'page': 388,
          'tags': 'potere, etica',
          'date': '2026-10-15',
          'isFavorite': 0,
        },
        {
          'title': 'Monster - Vol. 1',
          'type': 'Nota',
          'content':
              'Il dilemma etico iniziale del dottor Tenma — salvare la vita di un bambino invece di quella del sindaco — mette in moto tutta la catena di eventi.',
          'page': 94,
          'tags': 'etica, thriller, manga',
          'date': '2026-12-03',
          'isFavorite': 0,
        },
        {
          'title': 'Pensieri lenti e veloci',
          'type': 'Nota',
          'content':
              'Il Sistema 1 opera in modo automatico e rapido senza sforzo volontario; il Sistema 2 interviene nei calcoli complessi e nel controllo razionale.',
          'page': 42,
          'tags': 'psicologia, bias, decisioni',
          'date': '2026-12-05',
          'isFavorite': 0,
        },
        {
          'title': 'Design Patterns',
          'type': 'Recensione',
          'content':
              'Riferimento imprescindibile per progettare codice estensibile e disaccoppiato: favorire sempre la composizione rispetto all’ereditarietà.',
          'page': 395,
          'tags': 'oop, architettura, software',
          'date': '2026-08-29',
          'isFavorite': 1,
        },
        {
          'title': 'Shining',
          'type': 'Recensione',
          'content':
              'Un crescendo lento e implacabile dove il vero orrore nasce dalla fragilità umana amplificata dall’isolamento dell’hotel.',
          'page': 512,
          'tags': 'horror, stephenking',
          'date': '2026-10-31',
          'isFavorite': 0,
        },
        {
          'title': 'Il mondo di Sofia',
          'type': 'Citazione',
          'content':
              'L’unica cosa di cui abbiamo bisogno per diventare buoni filosofi è la capacità di stupirci.',
          'page': 24,
          'tags': 'filosofia, meraviglia',
          'date': '2026-12-07',
          'isFavorite': 1,
        },
      ];

      for (final e in entriesData) {
        final itemId = insertedIds[e['title'] as String];
        if (itemId != null) {
          await db.insert('entries', {
            'item_id': itemId,
            'entry_type': e['type'],
            'content': e['content'],
            'page_number': e['page'],
            'tags': e['tags'],
            'date': e['date'],
            'is_favorite': e['isFavorite'],
          });
        }
      }
    }
  }



  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('personal_library.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onConfigure: _onConfigure,
      onCreate: _createDB,
    );
  }

  // Abilita i vincoli di integrità referenziale (ON DELETE CASCADE / SET NULL)
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Autori
    await db.execute('''
      CREATE TABLE authors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        notes TEXT,
        is_favorite INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // 2. Categorie / Generi
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        description TEXT,
        notes TEXT,
        color_hex TEXT DEFAULT '#6750A4'
      )
    ''');

    // 3. Contenuti di lettura (Libri, Fumetti, Articoli, Saggi...)
    await db.execute('''
      CREATE TABLE items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        author_id INTEGER,
        category_id INTEGER,
        type TEXT NOT NULL DEFAULT 'Libro',
        publication_year INTEGER,
        total_pages INTEGER NOT NULL DEFAULT 0,
        current_page INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'Da leggere',
        rating REAL NOT NULL DEFAULT 0.0,
        notes TEXT,
        created_at TEXT NOT NULL,
        completed_at TEXT,
        FOREIGN KEY (author_id) REFERENCES authors (id) ON DELETE SET NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL
      )
    ''');

    // 4. Liste di lettura personalizzate
    await db.execute('''
      CREATE TABLE reading_lists (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        status TEXT NOT NULL DEFAULT 'Attiva',
        notes TEXT
      )
    ''');

    // 5. Tabella ponte N:M tra Liste e Contenuti
    await db.execute('''
      CREATE TABLE list_items (
        list_id INTEGER NOT NULL,
        item_id INTEGER NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (list_id, item_id),
        FOREIGN KEY (list_id) REFERENCES reading_lists (id) ON DELETE CASCADE,
        FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE CASCADE
      )
    ''');

    // 6. Diario delle sessioni di lettura
    await db.execute('''
      CREATE TABLE reading_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        pages_read INTEGER NOT NULL DEFAULT 0,
        duration_minutes INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        partial_rating INTEGER,
        FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE CASCADE
      )
    ''');

    // 7. Note, Recensioni e Citazioni
    await db.execute('''
      CREATE TABLE entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL,
        entry_type TEXT NOT NULL,
        content TEXT NOT NULL,
        date TEXT NOT NULL,
        page_number INTEGER,
        rating REAL,
        tags TEXT,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE CASCADE
      )
    ''');

    // 8. Obiettivi di lettura annuali (Feature avanzata)
    await db.execute('''
      CREATE TABLE reading_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        year INTEGER NOT NULL UNIQUE,
        target_books INTEGER NOT NULL DEFAULT 12,
        target_pages INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> close() async {
    final db = await instance.database;
    db.close();
  }
}