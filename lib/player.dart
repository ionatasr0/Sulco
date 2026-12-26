import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'disc.dart';
import 'library.dart';
import 'queue.dart';

/// O motor. O just_audio toca; o audio_service cuida da notificação e do segundo plano.
/// O disco inteiro vai pro mesmo player, na mesma ordem de [items]: é isso que
/// deixa uma faixa emendar na outra.
class SulcoPlayer extends BaseAudioHandler with SeekHandler, ChangeNotifier {
  SulcoPlayer() {
    audio.playbackEventStream.listen(_broadcast, onError: (Object e, StackTrace s) => _failed());
    audio.errorStream.listen((_) => _failed());
    audio.currentIndexStream.listen(_onIndex);
    audio.playingStream.listen((playing) {
      _idle?.cancel();
      _saver?.cancel();
      if (playing) {
        _saver = Timer.periodic(const Duration(seconds: 5), (_) => _save());
      } else {
        // Pausado por muito tempo: solta o serviço, pra não gastar bateria à toa.
        _idle = Timer(const Duration(minutes: 10), stop);
        _save();
      }
      notifyListeners();
    });
    audio.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) _onEnd();
    });
  }

  final AudioPlayer audio = AudioPlayer(maxSkipsOnError: 3);
  final List<Entry> items = [];
  int index = 0;
  String? error;

  Future<void> _work = Future.value();
  bool _loading = false;
  bool _restored = false;
  int? _published;
  Timer? _idle;
  Timer? _saver;

  Entry? get current => index >= 0 && index < items.length ? items[index] : null;
  bool get playing => audio.playing;
  List<Entry> get chosen => items.isEmpty ? const [] : items.sublist(index + 1, index + 1 + manualAhead(items, index));
  List<Entry> get rest => items.isEmpty ? const [] : items.sublist(index + 1 + manualAhead(items, index));

  AudioSource _source(Entry e) => AudioSource.uri(Uri.parse(e.track.uri));

  void _failed() {
    error = 'Não deu para tocar este arquivo.';
    notifyListeners();
  }

  void _onIndex(int? i) {
    if (i == null || _loading || i == index || i >= items.length) return;
    index = i;
    error = null;
    _publish();
    _save();
    notifyListeners();
  }

  /// Acabou o disco: agulha de volta no começo, parada.
  Future<void> _onEnd() async {
    if (_loading || items.isEmpty) return;
    await audio.pause();
    await audio.seek(Duration.zero, index: 0);
  }

  /// As mexidas no motor vão uma de cada vez, na ordem em que foram pedidas.
  Future<void> _queueWork(Future<void> Function() job) => _work = _work.then((_) async {
        try {
          await job();
        } on PlayerInterruptedException {
          // Outra faixa foi pedida no meio do caminho; normal.
        } on PlayerException {
          _failed();
        }
      });

  Future<void> _load({Duration at = Duration.zero, required bool play}) {
    error = null;
    _published = null;
    _publish();
    notifyListeners();
    // Tirados agora: a fila pode mudar enquanto este pedido espera a vez.
    final sources = items.map(_source).toList();
    final start = index;
    return _queueWork(() async {
      _loading = true;
      try {
        await audio.setAudioSources(sources, initialIndex: start, initialPosition: at);
        index = start;
      } finally {
        _loading = false;
      }
      if (play) unawaited(audio.play());
      _save();
    });
  }

  Future<void> playTracks(List<Track> tracks, {int start = 0}) async {
    if (tracks.isEmpty) return;
    final next = withDisc(tracks, start, chosen);
    items
      ..clear()
      ..addAll(next);
    index = start;
    await _load(play: true);
  }

  /// [next] põe no topo das escolhidas; senão, no fim delas.
  Future<void> enqueue(Track track, {required bool next}) async {
    if (items.isEmpty) return playTracks([track]);
    final entry = Entry(track, manual: true);
    final at = manualSlot(items, index, next: next);
    items.insert(at, entry);
    notifyListeners();
    await _queueWork(() => audio.insertAudioSource(at, _source(entry)));
    _save();
  }

  Future<void> remove(Entry entry) async {
    final at = items.indexOf(entry);
    if (at <= index) return;
    items.removeAt(at);
    notifyListeners();
    await _queueWork(() => audio.removeAudioSourceAt(at));
    _save();
  }

  /// Sobe uma das escolhidas um lugar.
  Future<void> raise(Entry entry) async {
    final at = items.indexOf(entry);
    if (at <= index + 1) return;
    items.insert(at - 1, items.removeAt(at));
    notifyListeners();
    await _queueWork(() => audio.moveAudioSource(at, at - 1));
    _save();
  }

  Future<void> toggle() => audio.playing ? pause() : play();

  @override
  Future<void> play() => audio.play();

  @override
  Future<void> pause() => audio.pause();

  @override
  Future<void> seek(Duration position) => audio.seek(position);

  @override
  Future<void> skipToNext() async {
    if (index + 1 < items.length) await audio.seek(Duration.zero, index: index + 1);
  }

  @override
  Future<void> skipToPrevious() async {
    if (audio.position > const Duration(seconds: 3) || index == 0) {
      await audio.seek(Duration.zero);
    } else {
      await audio.seek(Duration.zero, index: index - 1);
    }
  }

  @override
  Future<void> stop() async {
    _idle?.cancel();
    await _save();
    await audio.stop();
    await super.stop();
  }

  Future<void> _save() async {
    if (!_restored || items.isEmpty) return;
    final data = jsonEncode({
      'items': [for (final e in items) [e.track.id, e.manual ? 1 : 0]],
      'index': index,
      'at': audio.position.inMilliseconds,
    });
    try {
      await Phone.write('queue', data);
    } on PlatformException {
      // Não salvou agora; tenta de novo daqui a 5 segundos.
    }
  }

  /// Volta pro ponto em que parou, sempre em pausa.
  Future<void> restore(Map<int, Track> byId) async {
    if (_restored) return;
    _restored = true;
    if (items.isNotEmpty) return;
    try {
      final text = await Phone.read('queue');
      if (text == null || items.isNotEmpty) return;
      final data = jsonDecode(text) as Map<String, dynamic>;
      final saved = (data['items'] as List).cast<List<dynamic>>();
      final savedIndex = data['index'] as int;
      final found = <Entry>[];
      int? at;
      for (var i = 0; i < saved.length; i++) {
        final track = byId[saved[i][0] as int];
        if (track == null) continue;
        if (i == savedIndex) at = found.length;
        found.add(Entry(track, manual: saved[i][1] == 1));
      }
      if (found.isEmpty) return;
      items.addAll(found);
      index = at ?? 0;
      // Se a faixa em que parou sumiu, começa do zero.
      await _load(at: at == null ? Duration.zero : Duration(milliseconds: data['at'] as int), play: false);
    } on Object {
      // Fila salva ilegível: começa sem nada na vitrola.
      if (items.isEmpty) return;
      notifyListeners();
    }
  }

  Future<void> _publish() async {
    final e = current;
    if (e == null || _published == e.key) return;
    _published = e.key;
    final item = MediaItem(
      id: '${e.key}',
      title: e.track.title,
      artist: e.track.artist,
      album: e.track.album.isEmpty ? null : e.track.album,
      duration: e.track.duration,
    );
    mediaItem.add(item);
    final path = await Phone.artPath(e.track);
    if (path != null && _published == e.key) mediaItem.add(item.copyWith(artUri: Uri.file(path)));
  }

  void _broadcast(PlaybackEvent event) {
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        audio.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: switch (audio.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: audio.playing,
      updatePosition: audio.position,
      bufferedPosition: audio.bufferedPosition,
      speed: audio.speed,
      queueIndex: event.currentIndex,
    ));
  }
}
