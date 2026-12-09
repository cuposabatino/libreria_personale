import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/reading_item.dart';
import '../../providers/library_provider.dart';
import '../../providers/stats_provider.dart';
import '../library/item_detail_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  static const List<String> _monthLabels = [
    'G', 'F', 'M', 'A', 'M', 'G', 'L', 'A', 'S', 'O', 'N', 'D',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StatsProvider>().loadStats();
      }
    });
  }

  Color _hexToColor(String hex) {
    final cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    return const Color(0xFF6750A4);
  }

  String _formatHours(int totalMinutes) {
    if (totalMinutes < 60) return '$totalMinutes min';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins == 0 ? '${hours}h' : '${hours}h ${mins}m';
  }

  String _shortAuthorLabel(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length <= 1) {
      return fullName.length > 10 ? '${fullName.substring(0, 9)}…' : fullName;
    }
    final surname = parts.last;
    return surname.length > 10 ? '${surname.substring(0, 9)}…' : surname;
  }

  Future<void> _showGoalDialog(StatsProvider provider) async {
    final formKey = GlobalKey<FormState>();
    final booksController = TextEditingController(
      text: (provider.currentGoal?.targetBooks ?? 12).toString(),
    );
    final pagesController = TextEditingController(
      text: (provider.currentGoal?.targetPages ?? 3000).toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Obiettivo ${provider.selectedYear}'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: booksController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Libri da completare',
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  final n = int.tryParse((val ?? '').trim());
                  if (n == null || n < 0) return 'Inserisci un numero valido';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: pagesController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pagine da leggere (0 = disattivo)',
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  final n = int.tryParse((val ?? '').trim());
                  if (n == null || n < 0) return 'Inserisci un numero valido';
                  return null;
                },
              ),
            ],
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
              await provider.saveGoal(
                year: provider.selectedYear,
                targetBooks: int.parse(booksController.text.trim()),
                targetPages: int.parse(pagesController.text.trim()),
              );
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<StatsProvider>();
    final library = context.watch<LibraryProvider>();
    final theme = Theme.of(context);
    final currentYear = DateTime.now().year;
    final availableYears = [
      currentYear - 2,
      currentYear - 1,
      currentYear,
      currentYear + 1,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiche e Obiettivi'),
        actions: [
          IconButton(
            tooltip: 'Aggiorna dati',
            icon: const Icon(Icons.refresh),
            onPressed: () => stats.loadStats(),
          ),
        ],
      ),
      body: stats.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: stats.loadStats,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  // Selettore anno
                  Row(
                    children: [
                      Text(
                        'Anno di riferimento',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      DropdownButton<int>(
                        value: availableYears.contains(stats.selectedYear)
                            ? stats.selectedYear
                            : currentYear,
                        items: availableYears
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text(
                                  '$y',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (y) {
                          if (y != null) stats.setSelectedYear(y);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Card Obiettivi annuali
                  _buildGoalCard(context, stats),
                  const SizedBox(height: 16),

                  // Griglia KPI principali
                  _buildKpiGrid(context, stats),
                  const SizedBox(height: 20),

                  // Grafico a barre: pagine lette per mese
                  _buildMonthlyPagesChart(context, stats),
                  const SizedBox(height: 20),

                  // Grafico a torta: stato dei libri
                  _buildStatusPieChart(context, stats),
                  const SizedBox(height: 20),

                  // Ripartizione per categoria
                  _buildCategoryBreakdown(context, stats),
                  const SizedBox(height: 20),

                  // 1. Box: Autori più presenti nella libreria
                  _buildTopAuthorsCard(context, library.allItems),
                  const SizedBox(height: 20),

                  // 2. Box: Contenuti con valutazione più alta
                  _buildTopRatedCard(context, library.allItems),
                ],
              ),
            ),
    );
  }

  Widget _buildGoalCard(BuildContext context, StatsProvider stats) {
    final theme = Theme.of(context);
    final goal = stats.currentGoal;
    final targetBooks = goal?.targetBooks ?? 0;
    final targetPages = goal?.targetPages ?? 0;

    final bookProgress = targetBooks > 0
        ? (stats.booksCompletedInYear / targetBooks).clamp(0.0, 1.0)
        : 0.0;
    final pageProgress = targetPages > 0
        ? (stats.pagesReadInYear / targetPages).clamp(0.0, 1.0)
        : 0.0;

    return Card(
      margin: EdgeInsets.zero,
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
              children: [
                Icon(Icons.flag_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Obiettivo ${stats.selectedYear}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => _showGoalDialog(stats),
                  child: Text(goal == null ? 'Imposta' : 'Modifica'),
                ),
              ],
            ),
            if (goal == null || (targetBooks == 0 && targetPages == 0)) ...[
              const SizedBox(height: 8),
              Text(
                'Nessun obiettivo impostato per il ${stats.selectedYear}. Premi "Imposta" per definire i tuoi traguardi.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ] else ...[
              if (targetBooks > 0) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Libri completati'),
                    Text(
                      '${stats.booksCompletedInYear} / $targetBooks (${(bookProgress * 100).round()}%)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: bookProgress,
                    minHeight: 10,
                  ),
                ),
              ],
              if (targetPages > 0) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Pagine lette'),
                    Text(
                      '${stats.pagesReadInYear} / $targetPages (${(pageProgress * 100).round()}%)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: pageProgress,
                    minHeight: 10,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiGrid(BuildContext context, StatsProvider stats) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.75,
      children: [
        _KpiTile(
          icon: Icons.check_circle_outline,
          label: 'Letti nel ${stats.selectedYear}',
          value: '${stats.booksCompletedInYear}',
        ),
        _KpiTile(
          icon: Icons.auto_stories_outlined,
          label: 'Pagine nel ${stats.selectedYear}',
          value: '${stats.pagesReadInYear}',
        ),
        _KpiTile(
          icon: Icons.schedule_outlined,
          label: 'Tempo di lettura',
          value: _formatHours(stats.minutesReadInYear),
        ),
        _KpiTile(
          icon: Icons.star_outline_rounded,
          label: 'Voto medio libreria',
          value: stats.averageRating > 0
              ? '${stats.averageRating.toStringAsFixed(1)} / 5'
              : '—',
        ),
      ],
    );
  }

  Widget _buildMonthlyPagesChart(BuildContext context, StatsProvider stats) {
    final theme = Theme.of(context);
    final maxPages = stats.monthlyPages.fold<int>(0, (a, b) => a > b ? a : b);
    final maxY = maxPages == 0 ? 100.0 : (maxPages * 1.2).ceilToDouble();

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pagine lette per mese (${stats.selectedYear})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: const FlGridData(show: true, drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        getTitlesWidget: (value, meta) => Text(
                          value.toInt().toString(),
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= _monthLabels.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _monthLabels[idx],
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(12, (index) {
                    return BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: stats.monthlyPages[index].toDouble(),
                          width: 14,
                          color: theme.colorScheme.primary,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusPieChart(BuildContext context, StatsProvider stats) {
    final theme = Theme.of(context);
    final statusColors = <String, Color>{
      'Letto': Colors.green,
      'In lettura': theme.colorScheme.primary,
      'Da leggere': Colors.orange,
      'Abbandonato': Colors.redAccent,
    };

    final entries =
        stats.statusCounts.entries.where((e) => e.value > 0).toList();

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Stato della libreria (${stats.totalItems} totali)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: Text('Nessun contenuto in libreria.')),
              )
            else
              Row(
                children: [
                  SizedBox(
                    height: 150,
                    width: 150,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 32,
                        sections: entries.map((e) {
                          final color = statusColors[e.key] ??
                              theme.colorScheme.secondary;
                          return PieChartSectionData(
                            value: e.value.toDouble(),
                            title: '${e.value}',
                            radius: 42,
                            color: color,
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: entries.map((e) {
                        final color =
                            statusColors[e.key] ?? theme.colorScheme.secondary;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(e.key)),
                              Text(
                                '${e.value}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryBreakdown(BuildContext context, StatsProvider stats) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Distribuzione per categoria',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (stats.categoryStats.isEmpty)
              const Text('Nessuna categoria associata.')
            else
              ...stats.categoryStats.map((cat) {
                final ratio = stats.totalItems > 0
                    ? cat.count / stats.totalItems
                    : 0.0;
                final barColor = _hexToColor(cat.colorHex);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(cat.name),
                          Text(
                            '${cat.count}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          color: barColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // 1. AUTORI PIÙ PRESENTI NELLA LIBRERIA
  // =========================================================

  Widget _buildTopAuthorsCard(BuildContext context, List<ReadingItem> items) {
    final theme = Theme.of(context);
    final counts = <String, int>{};

    for (final item in items) {
      final author = item.authorName?.trim();
      if (author != null && author.isNotEmpty) {
        counts[author] = (counts[author] ?? 0) + 1;
      }
    }

    final sortedAuthors = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topAuthors = sortedAuthors.take(5).toList();

    final maxCount = topAuthors.isEmpty
        ? 5.0
        : (topAuthors.first.value + 1).toDouble();

    final palette = [
      theme.colorScheme.primary,
      Colors.indigo,
      Colors.teal,
      Colors.deepPurple,
      Colors.blueGrey,
    ];

    return Card(
      margin: EdgeInsets.zero,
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
              children: [
                Icon(
                  Icons.person_search_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Autori più presenti in libreria',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (topAuthors.isEmpty)
              const Text('Nessun autore associato ai contenuti.')
            else ...[
              SizedBox(
                height: 185,
                child: BarChart(
                  BarChartData(
                    maxY: maxCount,
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1,
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: 1,
                          getTitlesWidget: (value, meta) {
                            if (value % 1 != 0) return const SizedBox.shrink();
                            return Text(
                              value.toInt().toString(),
                              style: theme.textTheme.labelSmall,
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= topAuthors.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _shortAuthorLabel(topAuthors[idx].key),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(topAuthors.length, (index) {
                      return BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY: topAuthors[index].value.toDouble(),
                            width: 24,
                            color: palette[index % palette.length],
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ...List.generate(topAuthors.length, (index) {
                final entry = topAuthors[index];
                final color = palette[index % palette.length];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        entry.value == 1 ? '1 opera' : '${entry.value} opere',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================================
  // 2. CONTENUTI CON VALUTAZIONE PIÙ ALTA
  // =========================================================

  Widget _buildTopRatedCard(BuildContext context, List<ReadingItem> items) {
    final theme = Theme.of(context);
    final ratedItems = items.where((i) => i.rating > 0).toList()
      ..sort((a, b) {
        final cmp = b.rating.compareTo(a.rating);
        if (cmp != 0) return cmp;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });

    final topRated = ratedItems.take(5).toList();

    return Card(
      margin: EdgeInsets.zero,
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
              children: [
                const Icon(Icons.emoji_events_outlined, color: Colors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Contenuti con valutazione più alta',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (topRated.isEmpty)
              const Text('Nessun contenuto valutato finora.')
            else ...[
              SizedBox(
                height: 175,
                child: BarChart(
                  BarChartData(
                    maxY: 5.0,
                    minY: 0,
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1,
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: 1,
                          getTitlesWidget: (value, meta) => Text(
                            '${value.toInt()}★',
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 26,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= topRated.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '#${idx + 1}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(topRated.length, (index) {
                      return BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY: topRated[index].rating,
                            width: 24,
                            color: Colors.amber.shade700,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ...List.generate(topRated.length, (index) {
                final item = topRated[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: item.id == null
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ItemDetailScreen(itemId: item.id!),
                            ),
                          );
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#${index + 1}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (item.authorName != null)
                                Text(
                                  item.authorName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.star_rounded,
                          color: Colors.amber,
                          size: 18,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          item.rating.toStringAsFixed(1),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _KpiTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}