import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/repo.dart';
import '../l10n/strings.dart';

/// App-wide state: active business, language, theme. [version] changes after
/// every data change so open screens reload.
class AppState extends ChangeNotifier {
  final Repo repo;
  final SharedPreferences prefs;
  AppState(this.repo, this.prefs);

  Business? business;
  List<Business> businesses = [];
  ThemeMode themeMode = ThemeMode.dark;
  String lang = 'en';
  int version = 0;

  int get bid => business!.id;

  Future<void> init() async {
    lang = prefs.getString('lang') ?? 'en';
    S.lang = lang;
    themeMode = prefs.getString('theme') == 'light' ? ThemeMode.light : ThemeMode.dark;
    businesses = await repo.businesses();
    if (businesses.isEmpty) {
      await repo.createBusiness('Lounge Food Café');
      businesses = await repo.businesses();
    }
    final saved = prefs.getInt('business');
    business = businesses.firstWhere((b) => b.id == saved, orElse: () => businesses.first);
  }

  Future<void> reloadBusinesses() async {
    businesses = await repo.businesses();
    if (businesses.isEmpty) {
      await repo.createBusiness('Lounge Food Café');
      businesses = await repo.businesses();
    }
    business = businesses.firstWhere((b) => b.id == business?.id, orElse: () => businesses.first);
    await prefs.setInt('business', business!.id);
    changed();
  }

  Future<void> switchBusiness(int id) async {
    business = businesses.firstWhere((b) => b.id == id);
    await prefs.setInt('business', id);
    changed();
  }

  Future<void> setLang(String l) async {
    lang = l;
    S.lang = l;
    await prefs.setString('lang', l);
    changed();
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    await prefs.setString('theme', m == ThemeMode.light ? 'light' : 'dark');
    changed();
  }

  void changed() {
    version++;
    notifyListeners();
  }
}
