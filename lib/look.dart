import 'package:flutter/material.dart';

import 'disc.dart';
import 'library.dart';
import 'vinyl.dart';

/// As cores da vitrola.
abstract final class Look {
  static const wood = Color(0xFF2B1A11);
  static const board = Color(0xFF7A4A2C);
  static const boardShadow = Color(0xFF1A0F09);
  static const dark = Color(0xFF17100B);
  static const cream = Color(0xFFF0E6D2);
  static const soft = Color(0xFFD9B98C);
  static const amber = Color(0xFFFFB347);
  static const amberEdge = Color(0xFFA8651B);
  static const metal = Color(0xFFD8CFBD);
  static const metalEdge = Color(0xFF8F8674);
  static const paper = Color(0xFFE4DAC6);
  static const ink = Color(0xFF2A1D14);
  static const line = Color(0xFF4A3122);
  static const needle = Color(0xFFFF5A36);
  static const played = Color(0xFF9A3412);

  static const title = TextStyle(fontFamily: 'Michroma', fontSize: 20, height: 1.4, color: cream);
  static const head = TextStyle(fontFamily: 'Michroma', fontSize: 22, height: 1.4, color: amber);
  static const body = TextStyle(fontSize: 16, height: 1.35, color: cream);
  static const bodySoft = TextStyle(fontSize: 16, height: 1.35, color: soft);
  static const small = TextStyle(fontSize: 14, height: 1.35, color: soft);
  static const strong = TextStyle(fontSize: 16, height: 1.35, fontWeight: FontWeight.w600, color: cream);
}

ThemeData sulcoTheme() => ThemeData(
      useMaterial3: true,
      fontFamily: 'Barlow',
      scaffoldBackgroundColor: Look.wood,
      colorScheme: ColorScheme.fromSeed(seedColor: Look.amber, brightness: Brightness.dark).copyWith(
        primary: Look.amber,
        onPrimary: Look.ink,
        surface: Look.wood,
        onSurface: Look.cream,
      ),
      popupMenuTheme: const PopupMenuThemeData(color: Look.dark, surfaceTintColor: Colors.transparent),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: Look.amber),
    );

/// Tecla de aparelho antigo: tem altura e afunda quando aperta.
class MetalKey extends StatefulWidget {
  const MetalKey({
    super.key,
    required this.onTap,
    required this.child,
    this.height = 56,
    this.amber = false,
    this.pressed = false,
    this.label,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double height;
  final bool amber;
  final bool pressed;

  /// Nome lido pelo TalkBack quando a tecla só tem desenho.
  final String? label;

  @override
  State<MetalKey> createState() => _MetalKeyState();
}

class _MetalKeyState extends State<MetalKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final low = _down || widget.pressed;
    final face = widget.pressed
        ? Look.dark
        : widget.amber
            ? Look.amber
            : Look.metal;
    final text = widget.pressed ? Look.amber : Look.ink;
    return Semantics(
      button: true,
      selected: widget.pressed,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: SizedBox(
          height: widget.height + 4,
          child: Padding(
            padding: EdgeInsets.only(top: low ? 3 : 0, bottom: low ? 1 : 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: face,
                borderRadius: BorderRadius.circular(6),
                boxShadow: low
                    ? null
                    : [BoxShadow(color: widget.amber ? Look.amberEdge : Look.metalEdge, offset: const Offset(0, 4))],
              ),
              child: IconTheme(
                data: IconThemeData(color: text, size: 28),
                child: DefaultTextStyle.merge(
                  style: TextStyle(fontFamily: 'Barlow', fontSize: 17, fontWeight: FontWeight.w600, color: text),
                  child: Center(child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A capa de um disco. Pede ao Android já no tamanho certo.
class Cover extends StatefulWidget {
  const Cover({super.key, required this.track, required this.px, this.title});

  final Track track;
  final int px;
  final String? title;

  @override
  State<Cover> createState() => _CoverState();
}

class _CoverState extends State<Cover> {
  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(Cover old) {
    super.didUpdateWidget(old);
    if (old.track.id != widget.track.id || old.px != widget.px) _ask();
  }

  void _ask() {
    final track = widget.track;
    final px = widget.px;
    if (Art.has(track, px)) return;
    Art.load(track, px).then((_) {
      if (mounted && widget.track.id == track.id && widget.px == px) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final bytes = Art.ready(widget.track, widget.px);
    return AspectRatio(
      aspectRatio: 1,
      child: bytes == null
          ? _Blank(title: widget.title ?? '', seed: widget.track.album, waiting: !Art.has(widget.track, widget.px))
          : Image.memory(
              bytes,
              cacheWidth: widget.px,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => _Blank(title: widget.title ?? '', seed: widget.track.album, waiting: false),
            ),
    );
  }
}

/// Disco sem capa: um envelope liso, com o nome escrito.
class _Blank extends StatelessWidget {
  const _Blank({required this.title, required this.seed, required this.waiting});

  final String title;
  final String seed;
  final bool waiting;

  static const _papers = [Color(0xFF6B3A2A), Color(0xFF3E5148), Color(0xFF3B4A63), Color(0xFF6A5730)];

  @override
  Widget build(BuildContext context) {
    final sum = seed.codeUnits.fold(0, (a, c) => a + c);
    return ColoredBox(
      color: waiting ? Look.line : _papers[sum % _papers.length],
      child: waiting || title.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.all(10),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(title, style: Look.strong, maxLines: 3, overflow: TextOverflow.ellipsis),
              ),
            ),
    );
  }
}

/// A capa com o disco saindo pela direita.
class Sleeve extends StatelessWidget {
  const Sleeve({super.key, required this.disc, required this.size, this.px = 512});

  final Disc disc;
  final double size;
  final int px;

  @override
  Widget build(BuildContext context) {
    final record = size * 0.95;
    return SizedBox(
      width: size * 1.36,
      height: size,
      child: Stack(children: [
        Positioned(
          right: 0,
          top: (size - record) / 2,
          width: record,
          height: record,
          child: const RepaintBoundary(child: CustomPaint(painter: VinylPainter(label: Look.board))),
        ),
        Positioned(
          left: 0,
          top: 0,
          width: size,
          height: size,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 10, offset: Offset(4, 2))],
            ),
            child: Cover(track: disc.cover, px: px, title: disc.title),
          ),
        ),
      ]),
    );
  }
}

/// A tábua da estante.
class Board extends StatelessWidget {
  const Board({super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: 18,
        decoration: const BoxDecoration(
          color: Look.board,
          border: Border(bottom: BorderSide(color: Look.boardShadow, width: 5)),
        ),
      );
}
