import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'station.dart';

class Library extends ChangeNotifier {
  static const _key = 'favoritas';
  final SharedPreferences _prefs;
  final List<Station> favorites = [];

  Library(this._prefs) {
    for (final raw in _prefs.getStringList(_key) ?? <String>[]) {
      try {
        favorites.add(Station.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
  }

  bool has(Station s) => favorites.any((f) => f.id == s.id);

  void toggle(Station s) {
    has(s) ? favorites.removeWhere((f) => f.id == s.id) : favorites.add(s);
    _prefs.setStringList(_key, [for (final f in favorites) jsonEncode(f.toJson())]);
    notifyListeners();
  }
}
