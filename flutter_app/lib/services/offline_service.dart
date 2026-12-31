import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Small JSON cache for data the app has already downloaded.
/// It does not download offline map tiles or provide offline live routing.
class OfflineService {
  static const _prefix = 'karthik_nyc_cache_';

  Future<void> saveJson(String key, Object? value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$key', jsonEncode(value));
  }

  Future<T?> readJson<T>(String key, T Function(Object? value) decode) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefix$key');
    if (raw == null) return null;
    try {
      return decode(jsonDecode(raw));
    } on FormatException {
      await prefs.remove('$_prefix$key');
      return null;
    }
  }

  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$key');
  }

  Future<void> clearCachedData() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix)).toList()) {
      await prefs.remove(key);
    }
  }
}
