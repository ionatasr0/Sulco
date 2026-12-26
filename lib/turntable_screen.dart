import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'disc.dart';
import 'library.dart';
import 'look.dart';
import 'player.dart';
import 'queue_screen.dart';
import 'vinyl.dart';

/// A vitrola: o Modo escuta do Sulco.
class TurntableScreen extends StatefulWidget {
  const TurntableScreen({super.key, required this.player});

  final SulcoPlayer player;

  static Route<void> route(SulcoPlayer player) =>
      MaterialPageRoute<void>(builder: (_) => TurntableScreen(player: player));

  @override
  State<TurntableScreen> createState() => _TurntableScreenState();
}

class _TurntableScreenState extends State<TurntableScreen> {
  SulcoPlayer get player => widget.player;

  bool _quiet = false;
  bool _cover = false;
  bool _awake = false;
  Timer? _hide;
  Timer? _sleep;

  @override
  void initState() {
    super.initState();
    player.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _touched());
  }

  @override
  void dispose() {
    player.removeListener(_changed);
    _hide?.cancel();
    _sleep?.cancel();
    if (_awake) Phone.keepAwake(false);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (!player.playing) _quiet = false;
    _keepAwake(player.playing);
    if (player.playing && !(_hide?.isActive ?? false) && !_quiet) _arm();
    setState(() {});
  }

  /// Tela acesa só tocando, e no máximo 60 minutos sem ninguém encostar.
  void _keepAwake(bool on) {
    if (on == _awake) return;
    _awake = on;
    Phone.keepAwake(on);
    _sleep?.cancel();
    if (on) _sleep = Timer(const Duration(minutes: 60), () => Phone.keepAwake(false));
  }

  void _touched() {
    if (!mounted) return;
    _keepAwake(false);
    _keepAwake(player.playing);
    _arm();
  }

  void _arm() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 5), () {
      if (!mounted || !player.playing) return;
      // Com outra tela por cima, ou com TalkBack ligado, nada some.
      if (ModalRoute.of(context)?.isCurrent != true || MediaQuery.accessibleNavigationOf(context)) return;
      setState(() => _quiet = true);
    });
  }

  Widget _fades(Widget child) => AnimatedOpacity(
        opacity: _quiet ? 0 : 1,
        duration: Duration(milliseconds: _quiet ? 400 : 150),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final entry = player.current;
    if (entry == null) {
      return Scaffold(
        appBar: AppBar(backgroundColor: Look.wood),
        body: const Center(child: Text('Nenhum disco na vitrola.', style: Look.body)),
      );
    }
    final track = entry.track;
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => _touched(),
        child: Stack(children: [
          const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _WoodPainter()))),
          SafeArea(
            child: Column(children: [
              _fades(Row(children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: 'Minimizar',
                  iconSize: 30,
                  color: Look.cream,
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
                const Spacer(),
                _TextKey(
                  text: _cover ? 'Ver disco' : 'Ver capa',
                  onTap: () => setState(() => _cover = !_cover),
                ),
                const SizedBox(width: 8),
              ])),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: Turntable(
                      track: track,
                      playing: player.playing,
                      position: player.audio.positionStream,
                      showCover: _cover,
                    ),
                  ),
                ),
              ),
              _display(track),
              _fades(_keys()),
              _fades(Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                _TextKey(
                  text: player.chosen.isEmpty ? 'Fila' : 'Fila (${player.chosen.length})',
                  onTap: () => Navigator.of(context).push(QueueScreen.route(player)),
                ),
                const SizedBox(width: 8),
              ])),
            ]),
          ),
          if (_quiet)
            Positioned.fill(
              child: Semantics(
                button: true,
                label: 'Mostrar controles',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _quiet = false),
                  onPanStart: (_) => setState(() => _quiet = false),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _display(Track track) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        decoration: BoxDecoration(color: Look.dark, borderRadius: BorderRadius.circular(6)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Look.title.copyWith(fontSize: 18, color: Look.amber),
          ),
          Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: Look.bodySoft),
          if (player.error != null)
            Text(player.error!, style: Look.body.copyWith(color: Look.needle))
          else if (track.album.isNotEmpty)
            Text(track.album, maxLines: 1, overflow: TextOverflow.ellipsis, style: Look.small),
          const SizedBox(height: 8),
          _fades(Dial(
            total: track.duration,
            position: player.audio.positionStream,
            onSeek: player.seek,
          )),
        ]),
      );

  Widget _keys() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(children: [
          Expanded(
            flex: 2,
            child: MetalKey(
              label: 'Faixa anterior',
              onTap: player.skipToPrevious,
              child: const Icon(Icons.skip_previous),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: MetalKey(
              label: player.playing ? 'Pausar' : 'Tocar',
              amber: true,
              onTap: player.toggle,
              child: Icon(player.playing ? Icons.pause : Icons.play_arrow, size: 34),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: MetalKey(
              label: 'Próxima faixa',
              onTap: player.skipToNext,
              child: const Icon(Icons.skip_next),
            ),
          ),
        ]),
      );
}

class _TextKey extends StatelessWidget {
  const _TextKey({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: Look.cream,
          textStyle: const TextStyle(fontFamily: 'Barlow', fontSize: 16, fontWeight: FontWeight.w600),
        ),
        child: Text(text),
      );
}

/// A barra de tempo em forma de dial de rádio.
class Dial extends StatefulWidget {
  const Dial({super.key, required this.total, required this.position, required this.onSeek});

  final Duration total;
  final Stream<Duration> position;
  final Future<void> Function(Duration) onSeek;

  @override
  State<Dial> createState() => _DialState();
}

class _DialState extends State<Dial> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final total = max(1, widget.total.inMilliseconds);
    return StreamBuilder<Duration>(
      stream: widget.position,
      builder: (context, snap) {
        final now = (snap.data ?? Duration.zero).inMilliseconds / total;
        final value = (_drag ?? now).clamp(0.0, 1.0);
        final shown = Duration(milliseconds: (value * total).round());
        void jump(int seconds) {
          final to = shown + Duration(seconds: seconds);
          final top = widget.total;
          widget.onSeek(to < Duration.zero ? Duration.zero : (to > top ? top : to));
        }

        return Semantics(
          slider: true,
          label: 'Posição na música',
          value: '${clock(shown)} de ${clock(widget.total)}',
          increasedValue: clock(shown + const Duration(seconds: 10)),
          decreasedValue: clock(shown - const Duration(seconds: 10)),
          onIncrease: () => jump(10),
          onDecrease: () => jump(-10),
          child: ExcludeSemantics(
            child: LayoutBuilder(builder: (context, box) {
              double at(double x) => (x / box.maxWidth).clamp(0.0, 1.0);
              void go(double v) {
                setState(() => _drag = v);
                widget.onSeek(Duration(milliseconds: (v * total).round())).whenComplete(() {
                  if (mounted) setState(() => _drag = null);
                });
              }

              return Column(children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => go(at(d.localPosition.dx)),
                  onHorizontalDragStart: (d) => setState(() => _drag = at(d.localPosition.dx)),
                  onHorizontalDragUpdate: (d) => setState(() => _drag = at(d.localPosition.dx)),
                  onHorizontalDragCancel: () => setState(() => _drag = null),
                  onHorizontalDragEnd: (_) => go(_drag ?? value),
                  child: CustomPaint(
                    size: Size(box.maxWidth, 48),
                    painter: _DialPainter(value: value, total: widget.total),
                  ),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(clock(shown), style: Look.small.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  Text(clock(widget.total), style: Look.small),
                ]),
              ]);
            }),
          ),
        );
      },
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({required this.value, required this.total});

  final double value;
  final Duration total;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFFA9793A)
      ..strokeWidth = 1.5;
    final mid = size.height / 2;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), line);
    // Um risco a cada 30 s; em faixa comprida, mais espaçado.
    final seconds = max(1, total.inSeconds);
    var step = 30;
    while (seconds / step > 24) {
      step *= 2;
    }
    for (var i = 0; i * step <= seconds; i++) {
      final x = size.width * i * step / seconds;
      final half = i.isEven ? 13.0 : 7.0;
      canvas.drawLine(Offset(x, mid - half), Offset(x, mid + half), line);
    }
    final x = (size.width - 4) * value;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, 2, 4, size.height - 4), const Radius.circular(1)),
      Paint()..color = Look.needle,
    );
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.value != value || old.total != total;
}

/// Veios de madeira, desenhados uma vez só.
class _WoodPainter extends CustomPainter {
  const _WoodPainter();

  static const _tones = [Color(0xFF46291A), Color(0xFF412517), Color(0xFF4A2C1C), Color(0xFF3F2416)];
  static const _widths = [3.0, 4.0, 2.0, 5.0];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    var x = 0.0;
    for (var i = 0; x < size.width; i++) {
      paint.color = _tones[i % 4];
      canvas.drawRect(Rect.fromLTWH(x, 0, _widths[i % 4] + 0.5, size.height), paint);
      x += _widths[i % 4];
    }
  }

  @override
  bool shouldRepaint(_WoodPainter old) => false;
}
