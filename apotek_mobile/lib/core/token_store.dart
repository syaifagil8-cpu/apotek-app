import 'package:shared_preferences/shared_preferences.dart';

class TokenStore {
  static const _key = 'auth_token';
  static String? _cache;

  static String? get token => _cache;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cache = prefs.getString(_key);
  }

  static Future<void> save(String token) async {
    _cache = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
  }

  static Future<void> clear() async {
    _cache = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}