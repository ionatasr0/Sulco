// Os dados do Sulco: faixas, discos e as regras que juntam uma coisa na outra.
// Só Dart puro aqui, pra dar pra testar sem celular.

import 'dart:math';

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.uri,
    this.album = '',
    this.albumArtist = '',
    this.folder = '',
    this.discNumber = 1,
    this.number = 0,
    this.year = 0,
    this.durationMs = 0,
    this.addedAt = 0,
    this.modified = 0,
  });

  final int id;
  final String title;
  final String artist;
  final String uri;
  final String album;
  final String albumArtist;
  final String folder;
  final int discNumber;
  final int number;
  final int year;
  final int durationMs;
  final int addedAt;
  final int modified;

  Duration get duration => Duration(milliseconds: durationMs);

  factory Track.fromMap(Map<Object?, Object?> m) {
    String text(String key) {
      final v = (m[key] as String?)?.trim() ?? '';
      return v == '<unknown>' ? '' : v;
    }

    int whole(String key) => (m[key] as num?)?.toInt() ?? 0;

    // O campo antigo do Android guarda disco e faixa num número só: 2005 é o disco 2, faixa 5.
    final packed = whole('track');
    final number = leadingNumber(text('cdTrack')) ?? packed % 1000;
    final disc = leadingNumber(text('disc')) ?? packed ~/ 1000;
    final title = text('title');
    final artist = text('artist');
    return Track(
      id: whole('id'),
      title: title.isEmpty ? 'Sem título' : title,
      artist: artist.isEmpty ? 'Artista desconhecido' : artist,
      uri: m['uri']! as String,
      album: text('album'),
      albumArtist: text('albumArtist'),
      folder: text('folder'),
      discNumber: max(1, disc),
      number: number,
      year: whole('year'),
      durationMs: whole('durationMs'),
      addedAt: whole('addedAt'),
      modified: whole('modified'),
    );
  }
}

/// "3/12" vira 3.
int? leadingNumber(String text) {
  final found = RegExp(r'^\s*(\d+)').firstMatch(text);
  return found == null ? null : int.parse(found.group(1)!);
}

class Disc {
  const Disc({required this.key, required this.title, required this.artist, required this.tracks, this.year = 0});

  final String key;
  final String title;
  final String artist;
  final int year;
  final List<Track> tracks;

  Track get cover => tracks.first;
  int get addedAt => tracks.fold(0, (a, t) => max(a, t.addedAt));
  Duration get duration => Duration(milliseconds: tracks.fold(0, (a, t) => a + t.durationMs));
}

class Shelf {
  const Shelf({this.discs = const [], this.loose = const []});

  final List<Disc> discs;

  /// Faixas sem informação de álbum.
  final List<Track> loose;
}

/// Junta as faixas em discos.
Shelf buildShelf(List<Track> tracks) {
  final groups = <String, List<Track>>{};
  final loose = <Track>[];
  for (final t in tracks) {
    if (isLoose(t)) {
      loose.add(t);
      continue;
    }
    final owner = t.albumArtist.isNotEmpty ? 'a:${fold(t.albumArtist)}' : 'p:${discFolder(t.folder)}';
    groups.putIfAbsent('${fold(t.album)}|$owner', () => []).add(t);
  }

  final discs = <Disc>[];
  for (final MapEntry(:key, value: list) in groups.entries) {
    list.sort(byPosition);
    final artists = {for (final t in list) fold(t.artist)};
    final first = list.first;
    discs.add(Disc(
      key: key,
      title: first.album,
      artist: first.albumArtist.isNotEmpty
          ? first.albumArtist
          : artists.length == 1
              ? first.artist
              : 'Vários artistas',
      year: list.map((t) => t.year).firstWhere((y) => y > 0, orElse: () => 0),
      tracks: List.unmodifiable(list),
    ));
  }
  discs.sort((a, b) => fold(a.title).compareTo(fold(b.title)));
  loose.sort((a, b) => fold(a.title).compareTo(fold(b.title)));
  return Shelf(discs: discs, loose: loose);
}

int byPosition(Track a, Track b) {
  final disc = a.discNumber.compareTo(b.discNumber);
  if (disc != 0) return disc;
  final number = a.number.compareTo(b.number);
  if (number != 0) return number;
  return fold(a.title).compareTo(fold(b.title));
}

/// Sem álbum, ou com o nome da pasta no lugar do álbum (é o que o Android
/// inventa quando o arquivo não diz de que disco é).
bool isLoose(Track t) {
  if (t.album.isEmpty) return true;
  final last = t.folder.split('/').where((p) => p.isNotEmpty).lastOrNull ?? '';
  return t.number == 0 && t.albumArtist.isEmpty && fold(last) == fold(t.album);
}

/// "Música/Disco Duplo/CD 2/" conta como a mesma pasta que ".../CD 1/".
String discFolder(String folder) {
  final parts = folder.split('/').where((p) => p.isNotEmpty).toList();
  if (parts.length > 1 && RegExp(r'^(cd|disc|disco|disk)\s*[-_]?\s*\d+$').hasMatch(fold(parts.last))) {
    parts.removeLast();
  }
  return fold(parts.join('/'));
}

const _accents = {
  'á': 'a', 'à': 'a', 'ã': 'a', 'â': 'a', 'ä': 'a', 'å': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'õ': 'o', 'ô': 'o', 'ö': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
};

/// Minúsculas e sem acento, pra comparar e buscar.
String fold(String s) {
  final out = StringBuffer();
  for (final rune in s.trim().toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    out.write(_accents[c] ?? c);
  }
  return out.toString();
}

class Side {
  const Side(this.name, this.tracks);

  final String name;
  final List<Track> tracks;
}

/// Mais de um CD: um bloco por CD. Um só: Lado A e Lado B, cortando onde os
/// dois ficam com tempo mais parecido. É palpite: o arquivo não conta a virada.
List<Side> sidesOf(Disc disc) {
  final numbers = {for (final t in disc.tracks) t.discNumber}.toList()..sort();
  if (numbers.length > 1) {
    return [
      for (final n in numbers) Side('Disco $n', disc.tracks.where((t) => t.discNumber == n).toList()),
    ];
  }
  if (disc.tracks.length < 4) return [Side('Faixas', disc.tracks)];
  final total = disc.duration.inMilliseconds;
  var run = 0;
  var cut = 1;
  var best = total + 1;
  for (var i = 0; i < disc.tracks.length - 1; i++) {
    run += disc.tracks[i].durationMs;
    final gap = (total - 2 * run).abs();
    if (gap < best) {
      best = gap;
      cut = i + 1;
    }
  }
  return [Side('Lado A', disc.tracks.sublist(0, cut)), Side('Lado B', disc.tracks.sublist(cut))];
}

String clock(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final ss = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// "38 min" ou "1 h 12 min".
String spoken(Duration d) {
  final minutes = (d.inSeconds / 60).round();
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}
