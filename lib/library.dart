import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'disc.dart';

/// A conversa com o lado Android (Kotlin).
class Phone {
  static const _channel = MethodChannel('sulco/phone');

  static Future<bool> permission() async => await _channel.invokeMethod<bool>('permission') ?? false;

  static Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');

  static Future<List<Track>> tracks() async {
    final raw = await _channel.invokeListMethod<Map<Object?, Object?>>('tracks') ?? const [];
    return raw.map(Track.fromMap).toList();
  }

  static Future<Uint8List?> art(Track t, int px) async {
    try {
      return await _channel.invokeMethod<Uint8List>('art', {'id': t.id, 'px': px, 'modified': t.modified});
    } on PlatformException {
      return null;
    }
  }

  /// Caminho da capa guardada em disco, pra notificação.
  static Future<String?> artPath(Track t) async {
    try {
      return await _channel.invokeMethod<String>('artPath', {'id': t.id, 'px': 512, 'modified': t.modified});
    } on PlatformException {
      return null;
    }
  }

  static Future<void> keepAwake(bool on) => _channel.invokeMethod<void>('keepAwake', {'on': on});

  static Future<String?> read(String key) => _channel.invokeMethod<String>('read', {'key': key});

  static Future<void> write(String key, String value) =>
      _channel.invokeMethod<void>('write', {'key': key, 'value': value});
}

enum LibraryStatus { loading, denied, ready, failed }

class Library extends ChangeNotifier {
  LibraryStatus status = LibraryStatus.loading;
  Shelf shelf = const Shelf();
  Map<int, Track> byId = const {};
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;

  List<Disc> get newest => (List<Disc>.of(shelf.discs)..sort((a, b) => b.addedAt.compareTo(a.addedAt))).take(3).toList();

  Disc? discOf(Track track) {
    for (final d in shelf.discs) {
      if (d.tracks.any((t) => t.id == track.id)) return d;
    }
    return null;
  }

  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    try {
      if (!await Phone.permission()) {
        status = LibraryStatus.denied;
        return;
      }
      final tracks = await Phone.tracks();
      byId = {for (final t in tracks) t.id: t};
      shelf = buildShelf(tracks);
      status = LibraryStatus.ready;
      _last = DateTime.now();
    } on PlatformException {
      // Se já tinha uma estante na tela, ela continua valendo.
      if (status != LibraryStatus.ready) status = LibraryStatus.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Ao voltar pro app: procura discos novos, sem exagerar.
  Future<void> refresh() async {
    if (status == LibraryStatus.ready && DateTime.now().difference(_last) < const Duration(seconds: 30)) return;
    await load();
  }
}

/// Capas: no máximo duas por vez, e as pedidas por último (as que estão na tela) primeiro.
class Art {
  static final _done = LinkedHashMap<String, Uint8List?>();
  static final _asked = <String, Completer<Uint8List?>>{};
  static final _waiting = <(String, Track, int)>[];
  static int _running = 0;

  static String _key(Track t, int px) => '${t.id}_${t.modified}_$px';

  static bool has(Track t, int px) => _done.containsKey(_key(t, px));
  static Uint8List? ready(Track t, int px) => _done[_key(t, px)];

  static Future<Uint8List?> load(Track t, int px) {
    final key = _key(t, px);
    if (_done.containsKey(key)) return SynchronousFuture(_done[key]);
    final asked = _asked[key];
    if (asked != null) return asked.future;
    final completer = _asked[key] = Completer<Uint8List?>();
    _waiting.add((key, t, px));
    _pump();
    return completer.future;
  }

  static void _pump() {
    while (_running < 2 && _waiting.isNotEmpty) {
      final (key, track, px) = _waiting.removeLast();
      _running++;
      unawaited(Phone.art(track, px).then((bytes) {
        _running--;
        _done[key] = bytes;
        while (_done.length > 160) {
          _done.remove(_done.keys.first);
        }
        _asked.remove(key)?.complete(bytes);
        _pump();
      }));
    }
  }
}
