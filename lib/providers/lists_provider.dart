import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/reading_item.dart';
import '../models/reading_list.dart';

class ListsProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  static const String favoritesListName = 'Preferiti di sempre';

  List<ReadingList> _lists = [];
  Map<int, int> _itemCounts = {};
  Set<int> _favoriteItemIds = {};
  bool _isLoading = false;
  Map<int, Set<int>> _listItemIds = {};

  bool isItemInList(int listId, int? itemId) =>
      itemId != null && (_listItemIds[listId]?.contains(itemId) ?? false);

  bool get isLoading => _isLoading;
  List<ReadingList> get lists => List.unmodifiable(_lists);

  int countItemsInList(int listId) => _itemCounts[listId] ?? 0;

  bool isItemFavorite(int? itemId) =>
      itemId != null && _favoriteItemIds.contains(itemId);

  // =========================================================
  // CARICAMENTO LISTE, CONTEGGI E PREFERITI
  // =========================================================

  Future<void> loadLists() async {
    _isLoading = true;
    notifyListeners();

    final db = await _dbHelper.database;
    await db.update(
      'reading_lists',
      {'status': 'Da leggere'},
      where: 'status = ?',
      whereArgs: ['Archiviata'],
    );
    final rows = await db.query('reading_lists', orderBy: 'id DESC');
    _lists = rows.map((row) => ReadingList.fromMap(row)).toList();

    // Carica il numero di contenuti per ogni lista in una sola query
    final countRows = await db.rawQuery('''
      SELECT list_id, COUNT(*) AS total
      FROM list_items
      GROUP BY list_id
    ''');

    _itemCounts = {
      for (final row in countRows)
        row['list_id'] as int: (row['total'] as int?) ?? 0,
    };

    final allListItemsRows = await db.query(
      'list_items',
      columns: ['list_id', 'item_id'],
    );
    final map = <int, Set<int>>{};
    for (final row in allListItemsRows) {
      final listId = row['list_id'] as int;
      final itemId = row['item_id'] as int;
      map.putIfAbsent(listId, () => <int>{}).add(itemId);
    }
    _listItemIds = map;

    // Carica gli ID dei contenuti presenti in "Preferiti di sempre"
    final favRows = await db.rawQuery('''
      SELECT li.item_id
      FROM list_items li
      INNER JOIN reading_lists rl ON li.list_id = rl.id
      WHERE LOWER(rl.name) = LOWER(?)
    ''', [favoritesListName]);

    _favoriteItemIds = favRows.map((r) => r['item_id'] as int).toSet();

    _isLoading = false;
    notifyListeners();
  }

  // =========================================================
  // GESTIONE RAPIDA PREFERITI ("Preferiti di sempre")
  // =========================================================

  Future<void> toggleItemFavorite(int itemId) async {
    final db = await _dbHelper.database;
    final currentlyFav = _favoriteItemIds.contains(itemId);

    final listRows = await db.query(
      'reading_lists',
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [favoritesListName],
      limit: 1,
    );

    int? favoritesListId;
    if (listRows.isNotEmpty) {
      favoritesListId = listRows.first['id'] as int;
    } else if (!currentlyFav) {
      favoritesListId = await db.insert('reading_lists', {
        'name': favoritesListName,
        'description': 'I libri e i contenuti che hai amato di più',
        'status': 'Attiva',
      });
    }

    if (favoritesListId == null) return;

    if (currentlyFav) {
      await db.delete(
        'list_items',
        where: 'list_id = ? AND item_id = ?',
        whereArgs: [favoritesListId, itemId],
      );
      _favoriteItemIds.remove(itemId);
    } else {
      final posRows = await db.rawQuery(
        'SELECT COALESCE(MAX(position), -1) + 1 AS next_pos FROM list_items WHERE list_id = ?',
        [favoritesListId],
      );
      final nextPos = (posRows.first['next_pos'] as int?) ?? 0;

      await db.insert(
        'list_items',
        {
          'list_id': favoritesListId,
          'item_id': itemId,
          'position': nextPos,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      _favoriteItemIds.add(itemId);
    }

    await loadLists();
  }

  // =========================================================
  // CRUD LISTE
  // =========================================================

  Future<int> addList(ReadingList list) async {
    final db = await _dbHelper.database;
    final id = await db.insert('reading_lists', list.toMap()..remove('id'));
    await loadLists();
    return id;
  }

  Future<void> updateList(ReadingList list) async {
    if (list.id == null) return;
    final db = await _dbHelper.database;
    await db.update(
      'reading_lists',
      list.toMap(),
      where: 'id = ?',
      whereArgs: [list.id],
    );
    await loadLists();
  }

  Future<void> deleteList(int id) async {
    final db = await _dbHelper.database;
    await db.delete('reading_lists', where: 'id = ?', whereArgs: [id]);
    await loadLists();
  }

  // =========================================================
  // GESTIONE CONTENUTI NELLA LISTA (N:M)
  // =========================================================

  Future<List<ReadingItem>> getItemsInList(int listId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        i.*, 
        a.name AS author_name, 
        c.name AS category_name
      FROM list_items li
      INNER JOIN items i ON li.item_id = i.id
      LEFT JOIN authors a ON i.author_id = a.id
      LEFT JOIN categories c ON i.category_id = c.id
      WHERE li.list_id = ?
      ORDER BY li.position ASC, i.title ASC
    ''', [listId]);

    return rows.map((row) => ReadingItem.fromMap(row)).toList();
  }

  Future<void> addItemToList(int listId, int itemId) async {
    final db = await _dbHelper.database;
    final nextPos = countItemsInList(listId);

    await db.insert(
      'list_items',
      {
        'list_id': listId,
        'item_id': itemId,
        'position': nextPos,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    await loadLists();
  }

  Future<void> removeItemFromList(int listId, int itemId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'list_items',
      where: 'list_id = ? AND item_id = ?',
      whereArgs: [listId, itemId],
    );
    await loadLists();
  }
}