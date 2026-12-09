import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/entry.dart';
import '../../models/reading_item.dart';
import '../../providers/journal_provider.dart';
import '../../providers/library_provider.dart';
import 'item_form_screen.dart';
import '../../providers/lists_provider.dart';

class ItemDetailScreen extends StatelessWidget {
  final int itemId;

  const ItemDetailScreen({super.key, required this.itemId});

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case 'Letto':
        return Colors.green;
      case 'In lettura':
        return Colors.orange;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  Future<void> _confirmDelete(BuildContext context, ReadingItem item) async {
    final libraryProvider = context.read<LibraryProvider>();
    final journalProvider = context.read<JournalProvider>();
    final navigator = Navigator.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina contenuto'),
        content: Text(
          'Vuoi eliminare "${item.title}" dalla libreria? Verranno rimosse anche le relative note e sessioni.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await libraryProvider.deleteItem(item.id!);
      await journalProvider.loadAll();
      navigator.pop('Contenuto "${item.title}" eliminato dalla libreria');
    }
  }

  Future<void> _showUpdateProgressDialog(
    BuildContext context,
    ReadingItem item,
  ) async {
    final pageController = TextEditingController(
      text: item.currentPage.toString(),
    );

    final newPage = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aggiorna pagina'),
        content: TextField(
          controller: pageController,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: item.totalPages > 0
                ? 'Pagina attuale (su ${item.totalPages})'
                : 'Pagina attuale',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(pageController.text.trim());
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );

    if (newPage != null && newPage >= 0 && context.mounted) {
      var clampedPage = newPage;
      var newStatus = item.status;
      var completedAt = item.completedAt;

      if (item.totalPages > 0 && clampedPage >= item.totalPages) {
        clampedPage = item.totalPages;
        newStatus = 'Letto';
        final now = DateTime.now();
        completedAt ??=
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      } else if (clampedPage > 0 && item.status == 'Da leggere') {
        newStatus = 'In lettura';
      }

      final updated = item.copyWith(
        currentPage: clampedPage,
        status: newStatus,
        completedAt: completedAt,
      );
      await context.read<LibraryProvider>().updateItem(updated);
    }
  }

  Future<void> _showAddEntryDialog(BuildContext context, int readingItemId) async {
    final contentController = TextEditingController();
    final pageController = TextEditingController();
    String entryType = 'Nota';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuova nota o citazione'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: entryType,
                  decoration: const InputDecoration(
                    labelText: 'Tipo',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Nota', child: Text('Nota')),
                    DropdownMenuItem(
                      value: 'Citazione',
                      child: Text('Citazione'),
                    ),
                    DropdownMenuItem(
                      value: 'Recensione',
                      child: Text('Recensione'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setDialogState(() => entryType = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pageController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Pagina di riferimento (opzionale)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contentController,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Testo *',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () {
                if (contentController.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Aggiungi'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      final now = DateTime.now();
      final today =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final entry = Entry(
        itemId: readingItemId,
        entryType: entryType,
        content: contentController.text.trim(),
        pageNumber: int.tryParse(pageController.text.trim()),
        date: today,
      );
      await context.read<JournalProvider>().addEntry(entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final journal = context.watch<JournalProvider>();
    final theme = Theme.of(context);

    final itemIndex = library.allItems.indexWhere((e) => e.id == itemId);
    if (itemIndex == -1) {
      return const Scaffold(
        body: Center(child: Text('Contenuto non trovato')),
      );
    }

    final item = library.allItems[itemIndex];
    final listsProvider = context.watch<ListsProvider>();
    final isFavorite = listsProvider.isItemFavorite(item.id);
    final statusColor = _statusColor(context, item.status);
    final itemEntries =
        journal.allEntries.where((e) => e.itemId == item.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dettaglio contenuto'),
        actions: [
          IconButton(
         tooltip: isFavorite
             ? 'Rimuovi dai preferiti'
             : 'Aggiungi ai preferiti',
         icon: Icon(
           isFavorite
               ? Icons.favorite_rounded
               : Icons.favorite_border_rounded,
           color: isFavorite ? Colors.red : null,
         ),
         onPressed: item.id == null
             ? null
             : () => listsProvider.toggleItemFavorite(item.id!),
       ),
          IconButton(
            tooltip: 'Modifica',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final message = await Navigator.push<String>(
                context,
                MaterialPageRoute(
                  builder: (_) => ItemFormScreen(itemToEdit: item),
                ),
              );
              if (message != null && context.mounted) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(message),
                      duration: const Duration(seconds: 5),
                    ),
                  );
              }
            },
          ),
          
          IconButton(
            tooltip: 'Elimina',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _confirmDelete(context, item),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Intestazione: stato, titolo, autore e valutazione
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  item.status,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (item.rating > 0)
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Colors.amber,
                      size: 22,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${item.rating.toStringAsFixed(1)} / 5.0',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.authorName ?? 'Autore sconosciuto',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),

          // Metadati (Tipologia, Categoria, Anno)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metaChip(context, Icons.category_outlined, item.type),
              if (item.categoryName != null)
                _metaChip(
                  context,
                  Icons.label_outline_rounded,
                  item.categoryName!,
                ),
              if (item.publicationYear != null)
                _metaChip(
                  context,
                  Icons.calendar_today_outlined,
                  '${item.publicationYear}',
                ),
            ],
          ),

          // Sezione Avanzamento lettura
          if (item.totalPages > 0) ...[
            const SizedBox(height: 20),
            Card(
              elevation: 0,
              color: theme.colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Avanzamento lettura',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          '${(item.progress * 100).round()}%',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: item.progress,
                        minHeight: 9,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${item.currentPage} di ${item.totalPages} pagine',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _showUpdateProgressDialog(context, item),
                          icon: const Icon(
                            Icons.bookmark_added_outlined,
                            size: 18,
                          ),
                          label: const Text('Aggiorna pagina'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Note personali rapide
          if (item.notes != null && item.notes!.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Note personali', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Text(item.notes!, style: theme.textTheme.bodyMedium),
            ),
          ],

          // Sezione Diario: Note, Citazioni e Recensioni collegate al libro
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Note e citazioni (${itemEntries.length})',
                style: theme.textTheme.titleMedium,
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showAddEntryDialog(context, item.id!),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Aggiungi'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (itemEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Nessuna nota o citazione salvata per questo contenuto.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ...itemEntries.map(
              (entry) => Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                color: theme.colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Badge(label: Text(entry.entryType)),
                          if (entry.pageNumber != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              'Pag. ${entry.pageNumber}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            entry.date,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        entry.entryType == 'Citazione'
                            ? '«${entry.content}»'
                            : entry.content,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontStyle: entry.entryType == 'Citazione'
                              ? FontStyle.italic
                              : FontStyle.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _metaChip(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    return Chip(
      avatar: Icon(icon, size: 16, color: theme.colorScheme.primary),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}