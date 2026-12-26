import 'package:flutter/material.dart';

import 'disc.dart';
import 'look.dart';
import 'player.dart';
import 'queue.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key, required this.player});

  final SulcoPlayer player;

  static Route<void> route(SulcoPlayer player) =>
      MaterialPageRoute<void>(builder: (_) => QueueScreen(player: player));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: player,
            builder: (context, _) {
              final current = player.current;
              final chosen = player.chosen;
              final rest = player.rest;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 24),
                children: [
                  Row(children: [
                    const Expanded(child: Text('Fila', style: Look.head)),
                    IconButton(
                      tooltip: 'Fechar a fila',
                      iconSize: 30,
                      color: Look.cream,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.keyboard_arrow_down),
                    ),
                  ]),
                  if (current != null) _now(current.track),
                  const _Head('Você escolheu'),
                  if (chosen.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 4, right: 8),
                      child: Text('Nada escolhido. O disco segue na ordem.', style: Look.bodySoft),
                    ),
                  for (final e in chosen) _chosen(e, first: e == chosen.first),
                  if (rest.isNotEmpty) ...[
                    const _Head('Resto do disco'),
                    for (final e in rest) _rest(e.track),
                  ],
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text('Depois disso, silêncio.', style: Look.small),
                  ),
                ],
              );
            },
          ),
        ),
      );

  Widget _now(Track t) => Container(
        margin: const EdgeInsets.only(top: 8, right: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Look.dark, borderRadius: BorderRadius.circular(6)),
        child: Row(children: [
          SizedBox(width: 64, child: Cover(track: t, px: 192)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tocando agora', style: Look.small.copyWith(color: Look.amber)),
              Text(t.title, style: Look.strong, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(t.artist, style: Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      );

  Widget _chosen(Entry e, {required bool first}) => _Line(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.track.title, style: Look.body, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(e.track.artist, style: Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (!first)
            IconButton(
              tooltip: 'Subir ${e.track.title}',
              color: Look.soft,
              onPressed: () => player.raise(e),
              icon: const Icon(Icons.arrow_upward),
            ),
          IconButton(
            tooltip: 'Tirar ${e.track.title} da fila',
            color: Look.soft,
            onPressed: () => player.remove(e),
            icon: const Icon(Icons.close),
          ),
        ]),
      );

  Widget _rest(Track t) => _Line(
        child: Row(children: [
          Expanded(child: Text(t.title, style: Look.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 12),
          Text(clock(t.duration), style: Look.small),
          const SizedBox(width: 8),
        ]),
      );
}

class _Head extends StatelessWidget {
  const _Head(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 24, bottom: 4), child: Text(text, style: Look.strong));
}

class _Line extends StatelessWidget {
  const _Line({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.centerLeft,
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Look.line))),
        child: child,
      );
}
