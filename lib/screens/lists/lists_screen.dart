import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/reading_list.dart';
import '../../providers/lists_provider.dart';
import 'list_detail_screen.dart';

class ListsScreen extends StatefulWidget {
  const ListsScreen({super.key});

  @override
  State<ListsScreen> createState() => _ListsScreenState();
}

class _ListsScreenState extends State<ListsScreen> {
  String _searchQuery = '';
  String _selectedStatus = 'Tutte';

  static const List<String> _statusFilters = [
    'Tutte',
    'Attiva',
    'Completata',
    'Archiviata',
  ];

  @override
  Widget build(BuildContext context) {
    final listsProvider = context.watch<ListsProvider>();
    final allLists = listsProvider.lists;

    final filteredLists = allLists.where((list) {
      final matchesStatus =
          _selectedStatus == 'Tutte' || list.status == _selectedStatus;
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          list.name.toLowerCase().contains(q) ||
          (list.description?.toLowerCase().contains(q) ?? false);
      return matchesStatus && matchesQuery;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liste di lettura'),
      ),
      body: listsProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Barra di ricerca
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: SearchBar(
                    hintText: 'Cerca lista per nome o descrizione...',
                    leading: const Icon(Icons.search),
                    trailing: _searchQuery.isNotEmpty
                        ? [
                            IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () =>
                                  setState(() => _searchQuery = ''),
                            ),
                          ]
                        : null,
                    onChanged: (value) => setState(() => _searchQuery = value),
                  ),
                ),

                // Chip filtro stato
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _statusFilters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final status = _statusFilters[index];
                      final isSelected = _selectedStatus == status;
                      return FilterChip(
                        label: Text(status),
                        selected: isSelected,
                        onSelected: (_) =>
                            setState(() => _selectedStatus = status),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 8),

                // Elenco delle liste
                Expanded(
                  child: filteredLists.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bookmarks_outlined,
                                  size: 56,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  allLists.isEmpty
                                      ? 'Nessuna lista di lettura creata'
                                      : 'Nessuna lista corrisponde ai filtri',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  allLists.isEmpty
                                      ? 'Organizza i tuoi libri in raccolte tematiche, sfide o saghe.'
                                      : 'Prova a cambiare filtro o testo di ricerca.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                          itemCount: filteredLists.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final list = filteredLists[index];
                            final count = list.id != null
                                ? listsProvider.countItemsInList(list.id!)
                                : 0;

                            return _ReadingListCard(
                              readingList: list,
                              itemCount: count,
                              onTap: () {
                                if (list.id == null) return;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ListDetailScreen(listId: list.id!),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showListFormDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Nuova lista'),
      ),
    );
  }
}

class _ReadingListCard extends StatelessWidget {
  final ReadingList readingList;
  final int itemCount;
  final VoidCallback onTap;

  const _ReadingListCard({
    required this.readingList,
    required this.itemCount,
    required this.onTap,
  });

  Color _statusColor(BuildContext context) {
    switch (readingList.status) {
      case 'Completata':
        return Colors.green;
      case 'Archiviata':
        return Theme.of(context).colorScheme.outline;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _statusColor(context);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      readingList.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      readingList.status,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: badgeColor,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
              if (readingList.description != null &&
                  readingList.description!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  readingList.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    itemCount == 1 ? '1 contenuto' : '$itemCount contenuti',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog riutilizzabile sia per creare una nuova lista sia per modificarne una esistente
Future<void> showListFormDialog(
  BuildContext context, {
  ReadingList? existingList,
}) async {
  final formKey = GlobalKey<FormState>();
  final nameController =
      TextEditingController(text: existingList?.name ?? '');
  final descriptionController =
      TextEditingController(text: existingList?.description ?? '');
  final notesController =
      TextEditingController(text: existingList?.notes ?? '');
  String selectedStatus = existingList?.status ?? 'Attiva';

  const statuses = ['Attiva', 'Completata', 'Archiviata'];

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(
              existingList == null ? 'Nuova lista' : 'Modifica lista',
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Nome lista *',
                        hintText: 'Es. Classici da recuperare',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Inserisci il nome della lista';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: statuses.contains(selectedStatus)
                          ? selectedStatus
                          : 'Attiva',
                      decoration: const InputDecoration(
                        labelText: 'Stato',
                        border: OutlineInputBorder(),
                      ),
                      items: statuses
                          .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(s),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedStatus = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descriptionController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descrizione (opzionale)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Note personali (opzionale)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;

                  final provider = context.read<ListsProvider>();
                  final desc = descriptionController.text.trim();
                  final notes = notesController.text.trim();

                  final listData = ReadingList(
                    id: existingList?.id,
                    name: nameController.text.trim(),
                    description: desc.isEmpty ? null : desc,
                    status: selectedStatus,
                    notes: notes.isEmpty ? null : notes,
                  );

                  if (existingList == null) {
                    await provider.addList(listData);
                  } else {
                    await provider.updateList(listData);
                  }

                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                },
                child: Text(existingList == null ? 'Crea' : 'Salva'),
              ),
            ],
          );
        },
      );
    },
  );
}