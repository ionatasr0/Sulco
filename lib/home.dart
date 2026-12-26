import 'dart:async';

import 'package:flutter/material.dart';

import 'disc.dart';
import 'disc_screen.dart';
import 'library.dart';
import 'look.dart';
import 'player.dart';
import 'turntable_screen.dart';

/// As três abas, com a mini vitrola e as teclas embaixo.
class Home extends StatefulWidget {
  const Home({super.key, required this.library, required this.player});

  final Library library;
  final SulcoPlayer player;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    await widget.library.load();
    if (widget.library.status == LibraryStatus.ready) await widget.player.restore(widget.library.byId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Se a permissão foi negada, pedir de novo sozinho viraria um laço de janelinhas.
    if (state == AppLifecycleState.resumed && widget.library.status == LibraryStatus.ready) {
      unawaited(widget.library.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.library, widget.player]),
            builder: (context, _) => Column(children: [
              Expanded(child: _body()),
              if (_tab != 0 && widget.player.current != null) _Mini(player: widget.player),
              if (MediaQuery.viewInsetsOf(context).bottom == 0) _nav(),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final library = widget.library;
    switch (library.status) {
      case LibraryStatus.loading:
        return const Center(child: Text('Arrumando a estante...', style: Look.bodySoft));
      case LibraryStatus.denied:
        return _Notice(
          text: 'O Sulco precisa de acesso às suas músicas para montar a estante.',
          button: 'Permitir',
          onTap: _load,
          second: 'Abrir ajustes',
          onSecond: Phone.openSettings,
        );
      case LibraryStatus.failed:
        return _Notice(text: 'Não consegui ler as músicas do celular.', button: 'Tentar de novo', onTap: _load);
      case LibraryStatus.ready:
        if (library.byId.isEmpty) {
          return _Notice(
            text: 'Nenhuma música encontrada no celular nem no cartão.',
            button: 'Procurar de novo',
            onTap: _load,
          );
        }
        return IndexedStack(index: _tab, children: [
          _Listen(library: library, player: widget.player, toShelf: () => setState(() => _tab = 1)),
          _ShelfTab(library: library, player: widget.player),
          _SearchTab(library: library, player: widget.player),
        ]);
    }
  }

  Widget _nav() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(children: [
          for (final (i, name) in const ['Ouvir', 'Estante', 'Buscar'].indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: MetalKey(
                height: 48,
                pressed: _tab == i,
                onTap: () => setState(() => _tab = i),
                child: Text(name),
              ),
            ),
          ],
        ]),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.button, required this.onTap, this.second, this.onSecond});

  final String text;
  final String button;
  final VoidCallback onTap;
  final String? second;
  final VoidCallback? onSecond;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text, style: Look.body.copyWith(fontSize: 18), textAlign: TextAlign.center),
            const SizedBox(height: 24),
            MetalKey(amber: true, onTap: onTap, child: Text(button)),
            if (second != null) ...[
              const SizedBox(height: 12),
              MetalKey(onTap: onSecond, child: Text(second!)),
            ],
          ]),
        ),
      );
}

class _Listen extends StatelessWidget {
  const _Listen({required this.library, required this.player, required this.toShelf});

  final Library library;
  final SulcoPlayer player;
  final VoidCallback toShelf;

  @override
  Widget build(BuildContext context) {
    final track = player.current?.track;
    final disc = track == null ? null : library.discOf(track);
    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 16),
      children: [
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Sulco', style: Look.head)),
        const SizedBox(height: 10),
        if (track == null) ..._empty() else ..._resume(context, track, disc),
        if (library.newest.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 28, 16, 12),
            child: Text('Chegaram há pouco', style: Look.strong),
          ),
          DiscRow(discs: library.newest, columns: 3, player: player, showArtist: false),
        ],
      ],
    );
  }

  List<Widget> _empty() => [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Text('A vitrola está vazia. Escolha um disco.', style: Look.body),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MetalKey(amber: true, onTap: toShelf, child: const Text('Ir para a estante')),
        ),
      ];

  List<Widget> _resume(BuildContext context, Track track, Disc? disc) {
    final shown = disc ?? Disc(key: '', title: track.title, artist: track.artist, tracks: [track]);
    final place = disc == null ? '' : 'Faixa ${disc.tracks.indexWhere((t) => t.id == track.id) + 1} de ${disc.tracks.length}: ';
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Semantics(
          button: disc != null,
          label: disc == null ? null : 'Abrir o disco ${disc.title}',
          child: GestureDetector(
            onTap: disc == null ? null : () => Navigator.of(context).push(DiscScreen.route(disc, player)),
            child: FittedBox(child: Sleeve(disc: shown, size: 262)),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(shown.title, style: Look.title, maxLines: 2, overflow: TextOverflow.ellipsis),
          Text(shown.artist, style: Look.bodySoft, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (disc != null)
            Text('$place${track.title}', style: Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 14),
          MetalKey(
            amber: true,
            onTap: () {
              if (!player.playing) player.play();
              Navigator.of(context).push(TurntableScreen.route(player));
            },
            child: Text(player.playing ? 'Ir para a vitrola' : 'Baixar a agulha'),
          ),
        ]),
      ),
    ];
  }
}

/// Uma prateleira: as capas em pé em cima da tábua e os nomes embaixo.
class DiscRow extends StatelessWidget {
  const DiscRow({
    super.key,
    required this.discs,
    required this.columns,
    required this.player,
    this.showArtist = true,
  });

  final List<Disc> discs;
  final int columns;
  final SulcoPlayer player;
  final bool showArtist;

  @override
  Widget build(BuildContext context) {
    final gap = columns == 2 ? 20.0 : 14.0;
    final side = columns == 2 ? 28.0 : 16.0;
    Widget row(CrossAxisAlignment align, Widget Function(Disc) cell) => Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Row(crossAxisAlignment: align, children: [
            for (var i = 0; i < columns; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(child: i < discs.length ? cell(discs[i]) : const SizedBox()),
            ],
          ]),
        );
    void open(Disc d) => Navigator.of(context).push(DiscScreen.route(d, player));

    return Column(children: [
      row(
        CrossAxisAlignment.end,
        (d) => GestureDetector(
          excludeFromSemantics: true,
          onTap: () => open(d),
          child: Cover(track: d.cover, px: 512, title: d.title),
        ),
      ),
      const Board(),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: row(
          CrossAxisAlignment.start,
          (d) => Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => open(d),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.title, style: showArtist ? Look.body : Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (showArtist) Text(d.artist, style: Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _ShelfTab extends StatelessWidget {
  const _ShelfTab({required this.library, required this.player});

  final Library library;
  final SulcoPlayer player;

  @override
  Widget build(BuildContext context) {
    final discs = library.shelf.discs;
    final loose = library.shelf.loose;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Estante', style: Look.head),
            Text(discs.length == 1 ? '1 disco' : '${discs.length} discos', style: Look.bodySoft),
          ]),
        ),
      ),
      if (loose.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: MetalKey(
              height: 48,
              onTap: () => Navigator.of(context).push(DiscScreen.route(
                Disc(key: 'avulsas', title: 'Avulsas', artist: '', tracks: loose),
                player,
                loose: true,
              )),
              child: Text('Avulsas (${loose.length})'),
            ),
          ),
        ),
      SliverList.builder(
        itemCount: (discs.length / 2).ceil(),
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: DiscRow(discs: discs.skip(i * 2).take(2).toList(), columns: 2, player: player),
        ),
      ),
    ]);
  }
}

class _SearchTab extends StatefulWidget {
  const _SearchTab({required this.library, required this.player});

  final Library library;
  final SulcoPlayer player;

  @override
  State<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<_SearchTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = fold(_query);
    final discs = q.isEmpty
        ? const <Disc>[]
        : widget.library.shelf.discs
            .where((d) => fold(d.title).contains(q) || fold(d.artist).contains(q))
            .take(20)
            .toList();
    final tracks = q.isEmpty
        ? const <Track>[]
        : widget.library.byId.values
            .where((t) => fold(t.title).contains(q) || fold(t.artist).contains(q))
            .take(60)
            .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 10), child: Text('Buscar', style: Look.head)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          onChanged: (v) => setState(() => _query = v),
          style: Look.body.copyWith(fontSize: 18),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Disco, artista ou faixa',
            hintStyle: Look.bodySoft.copyWith(fontSize: 18),
            filled: true,
            fillColor: Look.dark,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(
        child: q.isNotEmpty && discs.isEmpty && tracks.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nada com esse nome na estante.', style: Look.bodySoft),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 4, 16),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: discs.length + tracks.length,
                itemBuilder: (context, i) => i < discs.length ? _disc(discs[i]) : _track(tracks[i - discs.length]),
              ),
      ),
    ]);
  }

  Widget _disc(Disc d) => _Result(
        cover: d.cover,
        title: d.title,
        subtitle: 'Disco, ${d.artist}',
        onTap: () => Navigator.of(context).push(DiscScreen.route(d, widget.player)),
      );

  Widget _track(Track t) => _Result(
        cover: t,
        title: t.title,
        subtitle: t.artist,
        trailing: QueueMenu(track: t, player: widget.player),
        onTap: () {
          // Toca dentro do disco dela, pra música seguinte fazer sentido.
          final disc = widget.library.discOf(t);
          final list = disc?.tracks ?? [t];
          widget.player.playTracks(list, start: list.indexWhere((x) => x.id == t.id));
          FocusScope.of(context).unfocus();
          Navigator.of(context).push(TurntableScreen.route(widget.player));
        },
      );
}

class _Result extends StatelessWidget {
  const _Result({required this.cover, required this.title, required this.subtitle, required this.onTap, this.trailing});

  final Track cover;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SizedBox(width: 52, child: Cover(track: cover, px: 192)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: Look.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(subtitle, style: Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

/// O disco pequeno que fica embaixo enquanto você passeia pela estante.
class _Mini extends StatelessWidget {
  const _Mini({required this.player});

  final SulcoPlayer player;

  @override
  Widget build(BuildContext context) {
    final track = player.current!.track;
    return Material(
      color: Look.dark,
      child: InkWell(
        onTap: () => Navigator.of(context).push(TurntableScreen.route(player)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(children: [
            SizedBox(width: 48, height: 48, child: ClipOval(child: Cover(track: track, px: 192))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  track.title,
                  style: Look.strong.copyWith(color: Look.amber),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(track.artist, style: Look.small, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            IconButton(
              tooltip: player.playing ? 'Pausar' : 'Tocar',
              iconSize: 30,
              color: Look.cream,
              onPressed: player.toggle,
              icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
            ),
          ]),
        ),
      ),
    );
  }
}
