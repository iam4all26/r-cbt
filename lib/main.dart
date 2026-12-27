import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cbt_exam/cbt_entry_screen.dart';
import 'core/state.dart';
import 'core/theme.dart';
import 'screens/school_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: const CbtApp(),
  ));
}

class CbtApp extends ConsumerWidget {
  const CbtApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appProvider);
    final seed = parseHexColor(app.school?.colorHex);
    final Widget home;
    switch (app.phase) {
      case Phase.loading:
        home = const Scaffold(body: Center(child: CircularProgressIndicator()));
        break;
      case Phase.needSchool:
        home = const SchoolScreen();
        break;
      case Phase.ready:
        home = const CbtEntryScreen();
        break;
    }
    return MaterialApp(
      title: 'R CBT',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(seed, Brightness.light),
      darkTheme: buildTheme(seed, Brightness.dark),
      themeMode: ThemeMode.system,
      home: home,
    );
  }
}
