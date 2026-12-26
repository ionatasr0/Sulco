import 'package:flutter/material.dart';

import 'catalog.dart';
import 'library.dart';
import 'lists.dart';
import 'radio_engine.dart';
import 'station.dart';
import 'theme.dart';
import 'widgets.dart';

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

const _tabs = ['Favoritas', 'Top 100', 'Países', 'Gêneros', 'Busca'];

class Home extends StatefulWidget {
  final Library library;
  final RadioEngine engine;
  const Home({super.key, required this.library, required this.engine});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;

  /// Pais ou genero aberto; nulo mostra a lista para escolher.
  Choice? country;
  Choice? genre;
  String query = '';

  /// Lista de onde saiu a radio atual, para Anterior e Proxima.
  List<Station> queue = [];

  Library get library => widget.library;
  RadioEngine get engine => widget.engine;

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
            NowPlaying(library: library, engine: engine),
            TunerPanel(engine: engine, onStep: _step),
            _tabBar(),
            Expanded(child: _body()),
          ]),
        ),
      ),
    );
  }

  Widget _tabBar() => Container(
        color: rail,
        child: Row(children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => tab = i),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  color: tab == i ? ink : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(_tabs[i], style: TextStyle(color: tab == i ? bg : muted)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _row(Station s, List<Station> from) => StationRow(
        station: s,
        selected: s.id == engine.current?.id,
        favorite: library.has(s),
        onTap: () => _play(s, from),
        onStar: () => library.toggle(s),
      );

  Widget _back(String title, VoidCallback onBack) => ListTile(
        leading: const Icon(Icons.arrow_back),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle(18)),
        onTap: () => setState(onBack),
      );

  Widget _body() {
    switch (tab) {
      case 0:
        final favorites = library.favorites;
        return DragList(
          key: const ValueKey('favoritas'),
          count: favorites.length + 1,
          itemBuilder: (context, i) => i > 0
              ? _row(favorites[i - 1], favorites)
              : ListTile(
                  leading: const Icon(Icons.add_link),
                  title: const Text('Adicionar link'),
                  subtitle: favorites.isEmpty
                      ? const Text('Favorite uma rádio com a estrela ou cole um link.')
                      : null,
                  onTap: _addLink,
                ),
        );
      case 1:
        return RemoteList(
            key: const ValueKey('top'), filter: const {}, paged: false, row: _row);
      case 2:
        final c = country;
        if (c == null) {
          return ChoiceList(
            key: const ValueKey('paises'),
            pinned: _countries,
            load: Catalog.countries,
            onPick: (v) => setState(() => country = v),
          );
        }
        return RemoteList(
          key: ValueKey('pais:${c.value}'),
          filter: {'countrycode': c.value},
          header: _back(c.label, () => country = null),
          row: _row,
        );
      case 3:
        final g = genre;
        if (g == null) {
          return ChoiceList(
            key: const ValueKey('generos'),
            pinned: _genres,
            load: Catalog.genres,
            onPick: (v) => setState(() => genre = v),
          );
        }
        return RemoteList(
          key: ValueKey('genero:${g.value}'),
          filter: {'tag': g.value},
          header: _back(g.label, () => genre = null),
          row: _row,
        );
      default:
        return Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextFormField(
              initialValue: query,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Nome da rádio',
                prefixIcon: Icon(Icons.search),
              ),
              onFieldSubmitted: (v) => setState(() => query = v.trim()),
            ),
          ),
          Expanded(
            child: query.isEmpty
                ? const SizedBox.shrink()
                : RemoteList(key: ValueKey('busca:$query'), filter: {'name': query}, row: _row),
          ),
        ]);
    }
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
