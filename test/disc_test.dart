import 'package:flutter_test/flutter_test.dart';
import 'package:sulco/disc.dart';
import 'package:sulco/queue.dart';

Track track(
  int id, {
  String album = 'Maré Baixa',
  String albumArtist = '',
  String artist = 'Os Faroleiros',
  String folder = 'Music/Mare/',
  int disc = 1,
  int number = 1,
  int ms = 200000,
}) =>
    Track(
      id: id,
      title: 'Faixa $id',
      artist: artist,
      uri: 'content://$id',
      album: album,
      albumArtist: albumArtist,
      folder: folder,
      discNumber: disc,
      number: number,
      durationMs: ms,
    );

void main() {
  test('junta o álbum num disco só, na ordem, com a vinheta', () {
    final shelf = buildShelf([track(3, number: 3), track(1), track(2, number: 2, ms: 9000)]);
    expect(shelf.discs, hasLength(1));
    expect(shelf.discs.single.tracks.map((t) => t.id), [1, 2, 3]);
  });

  test('álbum duplo em duas pastas é um disco só', () {
    final shelf = buildShelf([
      track(2, folder: 'Music/Duplo/CD 2/', disc: 2),
      track(1, folder: 'Music/Duplo/CD 1/'),
    ]);
    expect(shelf.discs.single.tracks.map((t) => t.id), [1, 2]);
    expect(sidesOf(shelf.discs.single).map((s) => s.name), ['Disco 1', 'Disco 2']);
  });

  test('coletânea fica junta, como Vários artistas', () {
    final shelf = buildShelf([track(1, artist: 'A'), track(2, artist: 'B', number: 2)]);
    expect(shelf.discs.single.artist, 'Vários artistas');
  });

  test('dois discos de mesmo nome e donos diferentes não se misturam', () {
    final shelf = buildShelf([
      track(1, album: 'Ao Vivo', albumArtist: 'A'),
      track(2, album: 'Ao Vivo', albumArtist: 'B'),
    ]);
    expect(shelf.discs, hasLength(2));
  });

  test('acento e maiúscula não separam o disco', () {
    expect(buildShelf([track(1), track(2, album: 'MARE BAIXA', number: 2)]).discs, hasLength(1));
  });

  test('sem álbum, ou com o nome da pasta no lugar, vai pra avulsas', () {
    final shelf = buildShelf([
      track(1, album: '', number: 0),
      track(2, album: 'Download', folder: 'Download/', number: 0),
    ]);
    expect(shelf.discs, isEmpty);
    expect(shelf.loose, hasLength(2));
  });

  test('lados cortados pelo tempo', () {
    final disc = buildShelf([for (var i = 1; i <= 6; i++) track(i, number: i)]).discs.single;
    expect(sidesOf(disc).map((s) => s.tracks.length), [3, 3]);
  });

  test('números do arquivo', () {
    final t = Track.fromMap(const {'id': 1, 'uri': 'x', 'cdTrack': '5/12', 'disc': '2/2', 'artist': '<unknown>'});
    expect((t.number, t.discNumber, t.artist), (5, 2, 'Artista desconhecido'));
    final old = Track.fromMap(const {'id': 1, 'uri': 'x', 'track': 2005});
    expect((old.number, old.discNumber), (5, 2));
  });

  test('tempos', () {
    expect(clock(const Duration(seconds: 245)), '4:05');
    expect(clock(const Duration(seconds: 3725)), '1:02:05');
    expect(spoken(const Duration(minutes: 38)), '38 min');
    expect(spoken(const Duration(minutes: 72)), '1 h 12 min');
  });

  test('fila: atual, escolhidas, resto do disco', () {
    final items = withDisc([track(1), track(2), track(3)], 0, const []);
    void add(int id, {required bool next}) =>
        items.insert(manualSlot(items, 0, next: next), Entry(track(id), manual: true));
    add(10, next: false);
    add(11, next: false);
    add(12, next: true);
    expect(items.map((e) => e.track.id), [1, 12, 10, 11, 2, 3]);
    expect(manualAhead(items, 0), 3);
  });

  test('trocar de disco não perde as escolhidas', () {
    final next = withDisc([track(1), track(2), track(3)], 1, [Entry(track(10), manual: true)]);
    expect(next.map((e) => e.track.id), [1, 2, 10, 3]);
  });
}
