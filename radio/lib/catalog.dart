import 'dart:convert';

import 'package:http/http.dart' as http;

import 'station.dart';

/// Catalogo aberto Radio Browser (https://docs.radio-browser.info).
class Catalog {
  static const _hosts = [
    'de1.api.radio-browser.info',
    'nl1.api.radio-browser.info',
    'de2.api.radio-browser.info',
  ];
  static const _headers = {'User-Agent': 'SulcoRadio/0.1'};

  static Future<http.Response> _get(String path, [Map<String, String>? q]) async {
    Object last = 'sem resposta';
    for (final host in _hosts) {
      try {
        final r = await http
            .get(Uri.https(host, path, q), headers: _headers)
            .timeout(const Duration(seconds: 10));
        if (r.statusCode == 200) return r;
        last = 'HTTP ${r.statusCode}';
      } catch (e) {
        last = e;
      }
    }
    throw Exception(last);
  }

  static Future<List<Station>> search(Map<String, String> filter) async {
    final r = await _get('/json/stations/search', {
      'order': 'clickcount',
      'reverse': 'true',
      'hidebroken': 'true',
      'limit': '80',
      ...filter,
    });
    final list = jsonDecode(utf8.decode(r.bodyBytes)) as List<dynamic>;
    final out = <Station>[];
    for (final item in list) {
      final j = item as Map<String, dynamic>;
      var url = (j['url_resolved'] as String?) ?? '';
      if (url.isEmpty) url = (j['url'] as String?) ?? '';
      if (url.isEmpty) continue;
      final codec = (j['codec'] as String?) ?? '';
      final kbps = (j['bitrate'] as num?)?.toInt() ?? 0;
      out.add(Station(
        id: j['stationuuid'] as String,
        name: ((j['name'] as String?) ?? 'Sem nome').trim(),
        url: url,
        info: [
          if (codec.isNotEmpty && codec != 'UNKNOWN') codec,
          if (kbps > 0) '$kbps kbps',
        ].join(' · '),
        hls: j['hls'] == 1,
        logo: ((j['favicon'] as String?) ?? '').trim(),
        place: [
          for (final part in [j['state'], j['country']])
            if (part is String && part.trim().isNotEmpty) part.trim(),
        ].join(', '),
      ));
    }
    return out;
  }

  /// Avisa o catalogo que a radio foi tocada.
  static Future<void> click(String id) async {
    try {
      await _get('/json/url/$id');
    } catch (_) {}
  }
}
