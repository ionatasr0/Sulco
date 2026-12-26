import 'dart:math';

import 'package:flutter/material.dart';

import 'disc.dart';
import 'look.dart';

/// O vinil: preto, com os sulcos. [label] pinta um rótulo liso no meio.
class VinylPainter extends CustomPainter {
  const VinylPainter({this.label});

  final Color? label;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF14110F));
    final fine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r / 146
      ..color = const Color(0xFF2C2724);
    final gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r / 73
      ..color = const Color(0xFF443D38);
    for (var i = 0; i < 17; i++) {
      final at = r * (0.96 - i * 0.0335);
      canvas.drawCircle(c, at, i % 5 == 4 ? gap : fine);
    }
    if (label != null) {
      canvas.drawCircle(c, r * 0.37, Paint()..color = label!);
      canvas.drawCircle(c, r * 0.03, Paint()..color = Look.metal);
    }
  }

  @override
  bool shouldRepaint(VinylPainter old) => old.label != label;
}

/// O reflexo da luz. Fica parado enquanto o disco gira, como num de verdade.
class _ShinePainter extends CustomPainter {
  const _ShinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()..color = const Color(0x12FFFFFF);
    canvas.drawArc(rect, -2.52, 0.38, true, paint);
    canvas.drawArc(rect, 0.62, 0.38, true, paint);
  }

  @override
  bool shouldRepaint(_ShinePainter old) => false;
}

class _ArmPainter extends CustomPainter {
  const _ArmPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const dark = Color(0xFF37302A);
    final fill = Paint()..color = dark;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(30, 0, 20, 24), const Radius.circular(3)),
      fill,
    );
    void tube(double width, Color color) => canvas.drawLine(
          const Offset(40, 20),
          const Offset(40, 206),
          Paint()
            ..strokeWidth = width
            ..color = color,
        );
    tube(8, const Color(0xFF7D7463));
    tube(5, const Color(0xFFF3EEE3));
    canvas.drawCircle(const Offset(40, 40), 19, Paint()..color = const Color(0xFFA99C84));
    canvas.drawCircle(const Offset(40, 40), 14, Paint()..color = const Color(0xFFECE5D7));
    canvas.drawCircle(const Offset(40, 40), 4, fill);
    canvas.drawPath(
      Path()
        ..moveTo(32, 202)
        ..lineTo(48, 202)
        ..lineTo(46, 232)
        ..lineTo(34, 232)
        ..close(),
      fill,
    );
    canvas.drawRect(const Rect.fromLTWH(38, 230, 4, 4), Paint()..color = Look.needle);
  }

  @override
  bool shouldRepaint(_ArmPainter old) => false;
}

/// Ângulo do braço em graus: 0 no descanso, da borda até perto do rótulo tocando.
double armAngle({required bool playing, required double progress}) =>
    playing ? 10.7 + 23.2 * progress.clamp(0.0, 1.0) : 0;

/// O toca-discos inteiro: prato, disco girando, reflexo e braço.
class Turntable extends StatefulWidget {
  const Turntable({
    super.key,
    required this.track,
    required this.playing,
    required this.position,
    required this.showCover,
  });

  final Track track;
  final bool playing;
  final Stream<Duration> position;
  final bool showCover;

  @override
  State<Turntable> createState() => _TurntableState();
}

class _TurntableState extends State<Turntable> with SingleTickerProviderStateMixin {
  // 33 rotações e um terço por minuto: uma volta a cada 1,8 s.
  late final _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(Turntable old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    final still = MediaQuery.disableAnimationsOf(context);
    final turn = widget.playing && !widget.showCover && !still;
    if (turn && !_spin.isAnimating) _spin.repeat();
    if (!turn && _spin.isAnimating) _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // As medidas são as do desenho aprovado; o FittedBox ajusta ao celular.
    return FittedBox(
      child: Container(
        width: 358,
        height: 352,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Look.metal, borderRadius: BorderRadius.circular(8)),
        child: widget.showCover ? _cover() : _deck(),
      ),
    );
  }

  Widget _cover() => Center(
        child: SizedBox(
          width: 328,
          height: 328,
          child: Cover(track: widget.track, px: 1080, title: widget.track.album),
        ),
      );

  Widget _deck() {
    final total = max(1, widget.track.durationMs);
    return Stack(children: [
      const Positioned(
        left: 8,
        top: 24,
        width: 304,
        height: 304,
        child: DecoratedBox(decoration: BoxDecoration(color: Look.metalEdge, shape: BoxShape.circle)),
      ),
      Positioned(
        left: 14,
        top: 30,
        width: 292,
        height: 292,
        child: RepaintBoundary(
          child: RotationTransition(
            turns: _spin,
            // Esta camada é desenhada uma vez só; girar não redesenha nada.
            child: RepaintBoundary(
              child: Stack(alignment: Alignment.center, children: [
                const SizedBox.expand(child: CustomPaint(painter: VinylPainter())),
                ClipOval(
                  child: SizedBox(
                    width: 108,
                    height: 108,
                    child: Cover(track: widget.track, px: 512, title: ''),
                  ),
                ),
                const SizedBox(
                  width: 8,
                  height: 8,
                  child: DecoratedBox(decoration: BoxDecoration(color: Look.metal, shape: BoxShape.circle)),
                ),
              ]),
            ),
          ),
        ),
      ),
      const Positioned(
        left: 14,
        top: 30,
        width: 292,
        height: 292,
        child: RepaintBoundary(child: CustomPaint(painter: _ShinePainter())),
      ),
      Positioned(
        left: 278,
        top: 12,
        width: 80,
        height: 290,
        child: StreamBuilder<Duration>(
          stream: widget.position,
          builder: (context, snap) {
            final at = snap.data ?? Duration.zero;
            final angle = armAngle(playing: widget.playing, progress: at.inMilliseconds / total);
            return AnimatedRotation(
              // Arredondado: o braço anda pouco, não precisa animar sem parar.
              turns: (angle * 5).round() / 5 / 360,
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 600),
              curve: Curves.easeOut,
              alignment: const Alignment(0, 40 / 145 - 1),
              child: const RepaintBoundary(child: CustomPaint(size: Size(80, 290), painter: _ArmPainter())),
            );
          },
        ),
      ),
      Positioned(
        right: 12,
        bottom: 12,
        child: Row(children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(shape: BoxShape.circle, color: widget.playing ? Look.needle : Look.metalEdge),
          ),
          const SizedBox(width: 6),
          const Text('33', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Look.ink)),
        ]),
      ),
    ]);
  }
}
