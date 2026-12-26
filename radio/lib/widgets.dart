import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'library.dart';
import 'radio_engine.dart';
import 'station.dart';
import 'theme.dart';

/// Capa da radio; sem imagem (ou imagem quebrada) mostra um bloco colorido.
class Logo extends StatelessWidget {
  final Station station;
  final double size;
  const Logo(this.station, {super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final (back, front) = colorsFor(station.id);
    final fallback = Container(
      width: size,
      height: size,
      color: back,
      child: Icon(Icons.radio, color: front, size: size * 0.55),
    );
    if (!station.logo.startsWith('http')) return fallback;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return Container(
      width: size,
      height: size,
      color: Colors.white,
      child: Image.network(
        station.logo,
        fit: BoxFit.contain,
        cacheWidth: px,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class StationRow extends StatelessWidget {
  final Station station;
  final bool selected;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onStar;

  const StationRow({
    super.key,
    required this.station,
    required this.selected,
    required this.favorite,
    required this.onTap,
    required this.onStar,
  });

  @override
  Widget build(BuildContext context) {
    final detail = [station.place, station.info].where((t) => t.isNotEmpty).join(' · ');
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(2, 6, 12, 6),
        decoration: BoxDecoration(
          color: selected ? rail : null,
          border: const Border(bottom: BorderSide(color: line)),
        ),
        child: Row(children: [
          IconButton(
            icon: Icon(favorite ? Icons.star : Icons.star_border),
            onPressed: onStar,
          ),
          Logo(station, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(station.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle(16)),
              if (detail.isNotEmpty)
                Text(detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 13)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Topo fixo: capa, nome, lugar, musica, AO VIVO e tempo ouvindo.
class NowPlaying extends StatelessWidget {
  final Library library;
  final RadioEngine engine;
  const NowPlaying({super.key, required this.library, required this.engine});

  String get _status {
    if (engine.error != null) return engine.error!;
    if (engine.loading) return 'Sintonizando...';
    if (!engine.playing) return 'Pausado';
    return engine.track.isEmpty ? 'Sem nome da música' : '♫ ${engine.track}';
  }

  @override
  Widget build(BuildContext context) {
    final s = engine.current;
    if (s == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: Text('Sulco Rádio', style: titleStyle(28))),
          const Text('Escolha uma rádio'),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Logo(s, size: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle(20)),
              if (s.place.isNotEmpty)
                Text(s.place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted)),
              Text(_status, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
          IconButton(
            icon: Icon(library.has(s) ? Icons.star : Icons.star_border),
            onPressed: () => library.toggle(s),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Container(
            color: ink,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: const Text('AO VIVO', style: TextStyle(color: bg, fontSize: 12)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(s.info, style: const TextStyle(color: muted, fontSize: 12))),
          _Clock(engine.listening),
        ]),
      ]),
    );
  }
}

class _Clock extends StatefulWidget {
  final Stopwatch watch;
  const _Clock(this.watch);

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.watch.elapsed;
    String two(int n) => n.toString().padLeft(2, '0');
    return Text('${t.inHours}:${two(t.inMinutes % 60)}:${two(t.inSeconds % 60)}',
        style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]));
  }
}

/// Janela animada (enfeite, nao mede o som) com os controles por cima.
class TunerPanel extends StatefulWidget {
  final RadioEngine engine;
  final void Function(int) onStep;
  const TunerPanel({super.key, required this.engine, required this.onStep});

  @override
  State<TunerPanel> createState() => _TunerPanelState();
}

class _TunerPanelState extends State<TunerPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _wave =
      AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    widget.engine.addListener(_sync);
    _sync();
  }

  void _sync() {
    final on = widget.engine.playing && !widget.engine.loading;
    if (on && !_wave.isAnimating) _wave.repeat();
    if (!on && _wave.isAnimating) _wave.stop();
  }

  @override
  void dispose() {
    widget.engine.removeListener(_sync);
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    final s = engine.current;
    if (s == null) return const SizedBox.shrink();
    final (back, front) = colorsFor(s.id);
    return Container(
      height: 110,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      color: back,
      child: Stack(children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _Bars(_wave, front))),
        ),
        Center(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton.filledTonal(
                onPressed: () => widget.onStep(-1), icon: const Icon(Icons.skip_previous)),
            IconButton.filled(
              iconSize: 36,
              onPressed: engine.toggle,
              icon: Icon(engine.playing || engine.loading ? Icons.pause : Icons.play_arrow),
            ),
            IconButton.filledTonal(
                onPressed: () => widget.onStep(1), icon: const Icon(Icons.skip_next)),
          ]),
        ),
      ]),
    );
  }
}

class _Bars extends CustomPainter {
  final Animation<double> t;
  final Color color;
  _Bars(this.t, this.color) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.35);
    const n = 32;
    final w = size.width / n;
    for (var i = 0; i < n; i++) {
      final a = sin(t.value * 2 * pi * 2 + i * 0.7);
      final b = sin(t.value * 2 * pi * 3 + i * 1.9);
      final h = size.height * (0.45 + 0.2 * a + 0.2 * b);
      canvas.drawRect(Rect.fromLTWH(i * w + 1, size.height - h, w - 2, h), paint);
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.color != color;
}
