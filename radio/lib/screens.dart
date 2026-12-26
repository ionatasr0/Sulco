import 'package:flutter/material.dart';

import 'catalog.dart';
import 'library.dart';
import 'radio_engine.dart';
import 'station.dart';
import 'theme.dart';

const _countries = {
  'Brasil': 'BR',
  'Japão': 'JP',
  'Suécia': 'SE',
  'EUA': 'US',
  'Portugal': 'PT',
  'França': 'FR',
  'Coreia': 'KR',
  'UK': 'GB',
};
const _genres = {
  'Forró': 'forro',
  'MPB': 'mpb',
  'City pop': 'city pop',
  'Lo-fi': 'lofi',
  'Rock': 'rock',
  'Anime': 'anime',
  'Eletrônica': 'electronic',
  'Jazz': 'jazz',
};

class Home extends StatefulWidget {
  final Library library;
  final RadioEngine engine;
  const Home({super.key, required this.library, required this.engine});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  bool byCountry = true;
  String filter = 'Brasil';
  String query = '';
  Future<List<Station>>? results;

  /// Lista de onde saiu a radio atual, para Anterior e Proxima.
  List<Station> queue = [];

  Library get library => widget.library;
  RadioEngine get engine => widget.engine;

  void _search() {
    final f = query.isNotEmpty
        ? {'name': query}
        : byCountry
            ? {'countrycode': _countries[filter]!}
            : {'tag': _genres[filter]!};
    setState(() {
      results = Catalog.search(f);
    });
  }

  void _play(Station s, List<Station> from) {
    queue = List.of(from);
    engine.play(s);
  }

  void _step(int delta) {
    if (queue.isEmpty) return;
    final i = queue.indexWhere((s) => s.id == engine.current?.id);
    engine.play(queue[(i + delta) % queue.length]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([library, engine]),
      builder: (context, _) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
              child: Row(children: [
                Expanded(child: Text(tab == 0 ? 'Favoritas' : 'Explorar', style: titleStyle(30))),
                OutlinedButton(onPressed: _addLink, child: const Text('+ Link')),
              ]),
            ),
            Expanded(child: tab == 0 ? _favorites() : _explore()),
            if (engine.current != null) _miniPlayer(engine.current!),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          backgroundColor: rail,
          selectedIndex: tab,
          onDestinationSelected: (i) {
            setState(() => tab = i);
            if (i == 1 && results == null) _search();
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.star), label: 'Favoritas'),
            NavigationDestination(icon: Icon(Icons.explore), label: 'Explorar'),
          ],
        ),
      ),
    );
  }

  Widget _favorites() {
    if (library.favorites.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Nada aqui ainda. Favorite uma rádio no Explorar ou cole um link.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return _list(library.favorites);
  }

  Widget _list(List<Station> stations) => ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        itemCount: stations.length,
        itemBuilder: (context, i) {
          final s = stations[i];
          final (back, front) = colorsFor(s.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: back,
              child: ListTile(
                onTap: () => _play(s, stations),
                title: Text(s.name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle(18, front)),
                subtitle: s.info.isEmpty ? null : Text(s.info, style: TextStyle(color: front)),
                trailing: IconButton(
                  icon: Icon(library.has(s) ? Icons.star : Icons.star_border, color: front),
                  onPressed: () => library.toggle(s),
                ),
              ),
            ),
          );
        },
      );

  Widget _explore() {
    final options = byCountry ? _countries : _genres;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: TextField(
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Buscar rádio pelo nome',
            prefixIcon: Icon(Icons.search),
          ),
          onSubmitted: (v) {
            query = v.trim();
            _search();
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(8),
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('País')),
            ButtonSegment(value: false, label: Text('Gênero')),
          ],
          selected: {byCountry},
          onSelectionChanged: (v) {
            byCountry = v.first;
            filter = byCountry ? 'Brasil' : 'Forró';
            query = '';
            _search();
          },
        ),
      ),
      Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: FutureBuilder<List<Station>>(
              future: results,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: _search,
                      child: const Text('Sem conexão. Tentar de novo'),
                    ),
                  );
                }
                final list = snap.data ?? const <Station>[];
                if (list.isEmpty) return const Center(child: Text('Nenhuma rádio achada'));
                return _list(list);
              },
            ),
          ),
          Container(
            width: 46,
            color: rail,
            child: ListView(children: [
              for (final name in options.keys)
                InkWell(
                  onTap: () {
                    filter = name;
                    query = '';
                    _search();
                  },
                  child: Container(
                    color: name == filter && query.isEmpty ? ink : null,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    alignment: Alignment.center,
                    child: RotatedBox(
                      quarterTurns: 1,
                      child: Text(name,
                          style: TextStyle(color: name == filter && query.isEmpty ? bg : muted)),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  String get _nowPlaying {
    if (engine.error != null) return engine.error!;
    if (engine.loading) return 'Sintonizando...';
    if (!engine.playing) return 'Pausado';
    return engine.track.isEmpty ? 'Ao vivo' : engine.track;
  }

  Widget _miniPlayer(Station s) {
    final (back, front) = colorsFor(s.id);
    return Material(
      color: back,
      child: ListTile(
        onTap: _openPlayer,
        title: Text(s.name,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle(16, front)),
        subtitle: Text(_nowPlaying,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: front)),
        trailing: IconButton(
          icon: Icon(engine.playing || engine.loading ? Icons.pause : Icons.play_arrow,
              color: front),
          onPressed: engine.toggle,
        ),
      ),
    );
  }

  void _openPlayer() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([library, engine]),
        builder: (context, _) {
          final s = engine.current!;
          final (back, front) = colorsFor(s.id);
          return Scaffold(
            appBar: AppBar(backgroundColor: bg, title: const Text('● AO VIVO')),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    child: Container(
                      color: back,
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.bottomLeft,
                      child: Text(s.name,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: titleStyle(36, front)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: Text(_nowPlaying, maxLines: 3, style: titleStyle(20))),
                    IconButton(
                      iconSize: 32,
                      icon: Icon(library.has(s) ? Icons.star : Icons.star_border),
                      onPressed: () => library.toggle(s),
                    ),
                  ]),
                  if (s.info.isNotEmpty) Text(s.info, style: const TextStyle(color: muted)),
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    IconButton(
                        iconSize: 40,
                        onPressed: () => _step(-1),
                        icon: const Icon(Icons.skip_previous)),
                    IconButton.filled(
                      iconSize: 48,
                      onPressed: engine.toggle,
                      icon: Icon(engine.playing || engine.loading ? Icons.pause : Icons.play_arrow),
                    ),
                    IconButton(
                        iconSize: 40,
                        onPressed: () => _step(1),
                        icon: const Icon(Icons.skip_next)),
                  ]),
                ]),
              ),
            ),
          );
        },
      ),
    ));
  }

  Future<void> _addLink() async {
    var name = '';
    var url = '';
    String? warning;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bg,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Adicionar link', style: titleStyle(22)),
              TextField(
                decoration: const InputDecoration(labelText: 'Nome'),
                onChanged: (v) => name = v.trim(),
              ),
              TextField(
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: 'Link do stream', errorText: warning),
                onChanged: (v) => url = v.trim(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final uri = Uri.tryParse(url);
                  if (uri == null || !uri.scheme.startsWith('http') || uri.host.isEmpty) {
                    setSheet(() => warning = 'Cole um link que comece com http');
                    return;
                  }
                  final s = Station(
                    id: 'link:$url',
                    name: name.isEmpty ? uri.host : name,
                    url: url,
                    info: 'Meu link',
                    custom: true,
                  );
                  if (!library.has(s)) library.toggle(s);
                  Navigator.pop(context);
                  _play(s, library.favorites);
                },
                child: const Text('Salvar e tocar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
