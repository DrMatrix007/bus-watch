import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef FavoriteStop = ({String id, String name});

class FavoritesStore {
  FavoritesStore(
    this._prefs,
    this._httpClient, {
    this.baseUrl = const String.fromEnvironment(
      'SYNC_BASE_URL',
      defaultValue: 'http://127.0.0.1:8080',
    ),
  });

  final SharedPreferences _prefs;
  final http.Client _httpClient;
  final String baseUrl;

  static const _maxFavorites = 10;
  static const _maxNameLength = 80;
  static const _favoritesKey = 'favorites';
  static const _pairCodeKey = 'pair_code';
  static final _codePattern = RegExp(r'^[2-9a-hjkmnp-z]{10}$');

  List<FavoriteStop> _favorites = [];

  String? get pairCode => _prefs.getString(_pairCodeKey);

  void load() {
    final stored = _prefs.getString(_favoritesKey);
    if (stored == null) return;
    _favorites = (jsonDecode(stored) as List)
        .cast<Map<String, dynamic>>()
        .map((item) => (id: item['id'] as String, name: item['name'] as String))
        .toList();
  }

  bool contains(String id) => _favorites.any((stop) => stop.id == id);

  Future<bool> toggle(FavoriteStop stop) async {
    if (contains(stop.id)) {
      _favorites.removeWhere((existing) => existing.id == stop.id);
    } else if (_favorites.length >= _maxFavorites) {
      return false;
    } else {
      _favorites.add(stop);
    }
    await _prefs.setString(_favoritesKey, jsonEncode(_favoritesJson()));
    await push();
    return true;
  }

  Future<bool> pair(String input) async {
    final code = input.toLowerCase().replaceAll(RegExp(r'[\s-]'), '');
    if (!_codePattern.hasMatch(code)) return false;
    await _prefs.setString(_pairCodeKey, code);
    await push();
    return true;
  }

  Future<void> push() async {
    final code = pairCode;
    if (code == null) return;
    try {
      await _httpClient.put(
        Uri.parse('$baseUrl/favorites')
            .replace(queryParameters: {'code': code}),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'favorites': [
            for (final stop in _favorites)
              {
                'id': stop.id,
                'name': stop.name.substring(
                  0,
                  min(_maxNameLength, stop.name.length),
                ),
              },
          ],
        }),
      );
    } catch (_) {}
  }

  List<Map<String, String>> _favoritesJson() =>
      _favorites.map((stop) => {'id': stop.id, 'name': stop.name}).toList();
}
