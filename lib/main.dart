import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/db.dart';
import 'data/repo.dart';
import 'l10n/strings.dart';
import 'ui/app_state.dart';
import 'ui/screens/home_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await AppDb.open();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(Repo(db), prefs);
  await state.init();
  runApp(ChangeNotifierProvider.value(value: state, child: const ZahiFoodCosterApp()));
}

class ZahiFoodCosterApp extends StatelessWidget {
  const ZahiFoodCosterApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return MaterialApp(
      title: 'Zahi Food Coster',
      debugShowCheckedModeBanner: false,
      theme: ZTheme.light(),
      darkTheme: ZTheme.dark(),
      themeMode: s.themeMode,
      locale: Locale(s.lang),
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => Directionality(textDirection: S.dir, child: child!),
      home: const HomeShell(),
    );
  }
}
