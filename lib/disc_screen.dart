import 'package:flutter/material.dart';

import 'disc.dart';
import 'look.dart';
import 'player.dart';
import 'turntable_screen.dart';

/// Um disco aberto: a capa em cima e a contracapa com as faixas.
class DiscScreen extends StatelessWidget {
  const DiscScreen({super.key, required this.disc, required this.player, this.loose = false});

  final Disc disc;
  final SulcoPlayer player;

  /// A pilha de avulsas: não tem lados nem ano.
  final bool loose;

  static Route<void> route(Disc disc, SulcoPlayer player, {bool loose = false}) =>
      MaterialPageRoute<void>(builder: (_) => DiscScreen(disc: disc, player: player, loose: loose));

  void _play(BuildContext context, int start) {
    player.playTracks(disc.tracks, start: start);
    Navigator.of(context).push(TurntableScreen.route(player));
  }

  @override
  Widget build(BuildContext context) {
    final sides = loose ? [Side('Faixas', disc.tracks)] : sidesOf(disc);
    final guessed = sides.first.name == 'Lado A';
    final info = [
      if (!loose) disc.artist,
      if (disc.year > 0 && !loose) '${disc.year}',
      '${disc.tracks.length} faixas',
      spoken(disc.duration),
    ].join(', ');
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconButton(
                tooltip: 'Voltar',
                color: Look.cream,
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Flexible(child: FittedBox(child: Sleeve(disc: disc, size: 176))),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 96,
                    child: MetalKey(amber: true, onTap: () => _play(context, 0), child: const Text('Tocar')),
                  ),
                ]),
              ),
            ]),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: DecoratedSliver(
              decoration: const BoxDecoration(color: Look.paper),
              sliver: SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 18, 4, 32),
                sliver: ListenableBuilder(
                  listenable: player,
                  builder: (context, _) => SliverMainAxisGroup(slivers: [
                    SliverToBoxAdapter(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(disc.title, style: Look.head.copyWith(color: Look.ink)),
                        Text(info, style: Look.body.copyWith(color: Look.ink)),
                      ]),
                    ),
                    for (final side in sides) ...[
                      SliverToBoxAdapter(child: _sideHead(side.name)),
                      SliverList.builder(
                        itemCount: side.tracks.length,
                        itemBuilder: (context, i) => _row(context, side.tracks[i]),
                      ),
                    ],
                    if (guessed)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(top: 14, right: 14),
                          child: Text(
                            'Os lados são um palpite pelo tempo das faixas.',
                            style: TextStyle(fontSize: 14, color: Color(0xFF5C4735)),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _sideHead(String name) => Container(
        margin: const EdgeInsets.only(top: 18, right: 14),
        padding: const EdgeInsets.only(bottom: 6),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Look.ink, width: 2))),
        child: Text(name, style: Look.strong.copyWith(color: Look.ink)),
      );

  Widget _row(BuildContext context, Track t) {
    final at = disc.tracks.indexOf(t);
    final now = player.current?.track.id == t.id;
    final style = TextStyle(
      fontFamily: 'Barlow',
      fontSize: 17,
      height: 1.25,
      fontWeight: now ? FontWeight.w600 : FontWeight.w400,
      color: now ? Look.played : Look.ink,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _play(context, at),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFC4B79E)))),
          child: Row(children: [
            SizedBox(width: 30, child: Text('${loose || t.number == 0 ? at + 1 : t.number}', style: style)),
            Expanded(child: Text(t.title, style: style, maxLines: 2, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Text(clock(t.duration), style: style.copyWith(fontSize: 15)),
            QueueMenu(track: t, player: player, color: Look.ink),
          ]),
        ),
      ),
    );
  }
}

/// Os três pontinhos: tocar a seguir ou pôr no fim da fila.
class QueueMenu extends StatelessWidget {
  const QueueMenu({super.key, required this.track, required this.player, this.color = Look.soft});

  final Track track;
  final SulcoPlayer player;
  final Color color;

  @override
  Widget build(BuildContext context) => PopupMenuButton<bool>(
        tooltip: 'Opções de ${track.title}',
        icon: Icon(Icons.more_vert, color: color),
        onSelected: (next) => player.enqueue(track, next: next),
        itemBuilder: (_) => const [
          PopupMenuItem(value: true, child: Text('Tocar a seguir', style: Look.body)),
          PopupMenuItem(value: false, child: Text('Adicionar à fila', style: Look.body)),
        ],
      );
}
