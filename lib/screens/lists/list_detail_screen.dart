import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/reading_item.dart';
import '../../models/reading_list.dart';
import '../../database/database_helper.dart';
import '../../providers/lists_provider.dart';
import '../library/item_detail_screen.dart';
import 'lists_screen.dart';

class ListDetailScreen extends StatefulWidget {
  final int listId;

  const ListDetailScreen({super.key, required this.listId});

  @override
  State<ListDetailScreen> createState() => _ListDetailScreenState();
}

class _ListDetailScreenState extends State<ListDetailScreen> {
  List<ReadingItem> _items = [];
  bool _isLoadingItems = true;

  @override
  void initState() {
    super.initState();
    _loadListItems();
  }

  Future<void> _loadListItems() async {
    setState(() => _isLoadingItems = true);
    final items =
        await context.read<ListsProvider>().getItemsInList(widget.listId);
    if (!mounted) return;
    setState(() {
      _items = items;
      _isLoadingItems = false;
    });
  }

  Future<void> _confirmDeleteList(ReadingList readingList) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina lista'),
        content: Text(
          'Vuoi eliminare la lista "${readingList.name}"? I libri nella libreria non verranno cancellati.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<ListsProvider>().deleteList(widget.listId);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _openAddItemsSheet() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT i.*, a.name AS author_name, c.name AS category_name
      FROM items i
      LEFT JOIN authors a ON i.author_id = a.id
      LEFT JOIN categories c ON i.category_id = c.id
      ORDER BY i.title ASC
    ''');
    if (!mounted) return;

    final allLibraryItems =
        rows.map((row) => ReadingItem.fromMap(row)).toList();
    final existingIds = _items.map((e) => e.id).whereType<int>().toSet();
    final availableItems = allLibraryItems
        .where((item) => item.id != null && !existingIds.contains(item.id))
        .toList();

    if (availableItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tutti i contenuti della libreria sono già presenti in questa lista.',
          ),
        ),
      );
      return;
    }

    final selectedIds = <int>{};

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.75,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (context, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Aggiungi contenuti alla lista',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          FilledButton(
                            onPressed: selectedIds.isEmpty
                                ? null
                                : () async {
                                    final listsProv =
                                        context.read<ListsProvider>();
                                    for (final itemId in selectedIds) {
                                      await listsProv.addItemToList(
                                        widget.listId,
                                        itemId,
                                      );
                                    }
                                    if (sheetContext.mounted) {
                                      Navigator.pop(sheetContext);
                                    }
                                    await _loadListItems();
                                  },
                            child: Text(
                              selectedIds.isEmpty
                                  ? 'Aggiungi'
                                  : 'Aggiungi (${selectedIds.length})',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: availableItems.length,
                        itemBuilder: (context, index) {
                          final item = availableItems[index];
                          final id = item.id!;
                          final isChecked = selectedIds.contains(id);

                          return CheckboxListTile(
                            value: isChecked,
                            title: Text(item.title),
                            subtitle: Text(
                              '${item.authorName ?? 'Autore sconosciuto'} • ${item.status}',
                            ),
                            onChanged: (checked) {
                              setSheetState(() {
                                if (checked == true) {
                                  selectedIds.add(id);
                                } else {
                                  selectedIds.remove(id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    final listsProvider = context.watch<ListsProvider>();
    final currentList = listsProvider.lists
        .where((l) => l.id == widget.listId)
        .cast<ReadingList?>()
        .firstWhere((_) => true, orElse: () => null);

    if (currentList == null) {
      return const Scaffold(
        body: Center(child: Text('Lista non trovata')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dettaglio lista'),
        actions: [
          IconButton(
            tooltip: 'Modifica lista',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () =>
                showListFormDialog(context, existingList: currentList),
          ),
          IconButton(
            tooltip: 'Elimina lista',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDeleteList(currentList),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: [
          // Intestazione lista
          Row(
            children: [
              Chip(
                label: Text(currentList.status),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 8),
              Text(
                _items.length == 1
                    ? '1 contenuto'
                    : '${_items.length} contenuti',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            currentList.name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          if (currentList.description != null &&
              currentList.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              currentList.description!,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
          if (currentList.notes != null &&
              currentList.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Note della lista',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(currentList.notes!),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),
          Row(
            children: [
              Text(
                'Contenuti nella lista',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: _openAddItemsSheet,
                icon: const Icon(Icons.add),
                label: const Text('Aggiungi'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_isLoadingItems)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Nessun contenuto inserito in questa lista.\nPremi "+ Aggiungi" per sceglierne dalla libreria.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            )
          else
            ..._items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    title: Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${item.authorName ?? 'Autore sconosciuto'} • ${item.status}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Rimuovi dalla lista',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: item.id == null
                          ? null
                          : () async {
                              await context
                                  .read<ListsProvider>()
                                  .removeItemFromList(
                                    widget.listId,
                                    item.id!,
                                  );
                              await _loadListItems();
                            },
                    ),
                    onTap: item.id == null
                        ? null
                        : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ItemDetailScreen(itemId: item.id!),
                              ),
                            );
                            await _loadListItems();
                          },
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}