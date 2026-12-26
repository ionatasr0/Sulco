import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'catalog.dart';
import 'station.dart';

/// Motor das radios. No Android o just_audio usa o ExoPlayer, que abre
/// MP3, AAC, AAC+, FLAC, FLV (com AAC ou MP3 dentro) e HLS.
class RadioEngine extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();

  Station? current;
  String track = '';
  bool loading = false;
  bool playing = false;
  String? error;
  int _request = 0;

  /// Tempo ouvindo a radio atual.
  final Stopwatch listening = Stopwatch();

  RadioEngine() {
    _player.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed;
      loading = s.playing &&
          (s.processingState == ProcessingState.loading ||
              s.processingState == ProcessingState.buffering);
      s.playing && s.processingState == ProcessingState.ready
          ? listening.start()
          : listening.stop();
      notifyListeners();
    });
    _player.icyMetadataStream.listen((m) {
      track = m?.info?.title?.trim() ?? '';
      notifyListeners();
    });
    _player.errorStream.listen((_) => _fail());
  }

  void _fail() {
    error = 'Essa rádio não respondeu';
    loading = false;
    playing = false;
    notifyListeners();
  }

  Future<void> play(Station s) async {
    final request = ++_request;
    current = s;
    track = '';
    listening
      ..stop()
      ..reset();
    error = null;
    loading = true;
    notifyListeners();
    try {
      await _player.stop();
      final uri = await _resolve(s.url);
      if (request != _request) return;
      final art = Uri.tryParse(s.logo);
      final tag = MediaItem(
        id: s.id,
        title: s.name,
        artist: 'Ao vivo',
        isLive: true,
        artUri: art != null && art.scheme.startsWith('http') ? art : null,
      );
      final source = s.hls || uri.path.toLowerCase().endsWith('.m3u8')
          ? HlsAudioSource(uri, tag: tag)
          : AudioSource.uri(uri, tag: tag);
      await _player.setAudioSource(source);
      if (request != _request) return;
      unawaited(_player.play());
      if (!s.custom) unawaited(Catalog.click(s.id));
    } catch (_) {
      if (request == _request) _fail();
    }
  }

  /// Ao vivo: pausar derruba a conexao; tocar de novo volta no "agora".
  Future<void> toggle() async {
    final s = current;
    if (s == null) return;
    if (playing || loading) {
      _request++;
      loading = false;
      await _player.stop();
      notifyListeners();
    } else {
      await play(s);
    }
  }

  /// Links .pls e .m3u sao so listas: pega o primeiro endereco de dentro.
  Future<Uri> _resolve(String url) async {
    final uri = Uri.parse(url);
    final path = uri.path.toLowerCase();
    if (!path.endsWith('.pls') && !path.endsWith('.m3u')) return uri;
    final r = await http.get(uri).timeout(const Duration(seconds: 10));
    for (var line in const LineSplitter().convert(r.body)) {
      line = line.trim();
      if (line.toLowerCase().startsWith('file')) {
        line = line.substring(line.indexOf('=') + 1).trim();
      }
      if (line.startsWith('http')) return Uri.parse(line);
    }
    throw const FormatException('lista vazia');
  }
}
