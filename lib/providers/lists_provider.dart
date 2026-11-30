import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/reading_item.dart';
import '../models/reading_list.dart';

class ListsProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<ReadingList> _lists = [];
  Map<int, int> _itemCounts = {};
  bool _isLoading = false;

  bool get isLoading => _isLoading;
  List<ReadingList> get lists => List.unmodifiable(_lists);

  int countItemsInList(int listId) => _itemCounts[listId] ?? 0;

  // =========================================================
  // CARICAMENTO LISTE E CONTEGGI
  // =========================================================

  Future<void> loadLists() async {
    _isLoading = true;
    notifyListeners();

    final db = await _dbHelper.database;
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

    _isLoading = false;
    notifyListeners();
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