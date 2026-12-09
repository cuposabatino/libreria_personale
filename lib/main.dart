import 'providers/stats_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'database/seed_data.dart';
import 'providers/journal_provider.dart';
import 'providers/library_provider.dart';
import 'providers/lists_provider.dart';
import 'screens/home_screen.dart';
import 'database/database_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SeedData.seedIfEmpty();
  await DatabaseHelper.instance.syncGenres();
  await DatabaseHelper.instance.seedExtraShowcaseData();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => StatsProvider()..loadStats()),
        ChangeNotifierProvider(create: (_) => LibraryProvider()..loadAll()),
        ChangeNotifierProvider(create: (_) => ListsProvider()..loadLists()),
        ChangeNotifierProvider(create: (_) => JournalProvider()..loadAll()),
      ],
      child: const PersonalLibraryApp(),
    ),
  );
}

class PersonalLibraryApp extends StatelessWidget {
  const PersonalLibraryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Personal Library',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF4F46E5),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF4F46E5),
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}