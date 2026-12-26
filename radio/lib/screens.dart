import 'package:flutter/material.dart';

import 'catalog.dart';
import 'library.dart';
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
  String? country;
  String? genre;
  String query = '';
  Future<List<Station>>? results;

  /// Lista de onde saiu a radio atual, para Anterior e Proxima.
  List<Station> queue = [];

  Library get library => widget.library;
  RadioEngine get engine => widget.engine;

  Map<String, String>? get _filter => switch (tab) {
        1 => {'limit': '100'},
        2 when country != null => {'countrycode': _countries[country]!},
        3 when genre != null => {'tag': _genres[genre]!},
        4 when query.isNotEmpty => {'name': query},
        _ => null,
      };

  void _load() {
    final f = _filter;
    setState(() {
      results = f == null ? null : Catalog.search(f);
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
                onTap: () {
                  tab = i;
                  _load();
                },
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

  Widget _body() {
    switch (tab) {
      case 0:
        return _stations(library.favorites, header: [
          ListTile(
            leading: const Icon(Icons.add_link),
            title: const Text('Adicionar link'),
            onTap: _addLink,
          ),
          if (library.favorites.isEmpty)
            const ListTile(title: Text('Favorite uma rádio com a estrela ou cole um link.')),
        ]);
      case 2:
        return country == null
            ? _choices(_countries.keys, (name) => country = name)
            : _remote(back: country, onBack: () => country = null);
      case 3:
        return genre == null
            ? _choices(_genres.keys, (name) => genre = name)
            : _remote(back: genre, onBack: () => genre = null);
      case 4:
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
              onFieldSubmitted: (v) {
                query = v.trim();
                _load();
              },
            ),
          ),
          Expanded(child: _remote()),
        ]);
      default:
        return _remote();
    }
  }

  Widget _choices(Iterable<String> names, void Function(String) pick) => ListView(children: [
        for (final name in names)
          ListTile(
            title: Text(name, style: titleStyle(18)),
            trailing: const Icon(Icons.chevron_right),
            shape: const Border(bottom: BorderSide(color: line)),
            onTap: () {
              pick(name);
              _load();
            },
          ),
      ]);

  Widget _remote({String? back, VoidCallback? onBack}) {
    final header = <Widget>[
      if (back != null)
        ListTile(
          leading: const Icon(Icons.arrow_back),
          title: Text(back, style: titleStyle(18)),
          onTap: () {
            onBack!();
            _load();
          },
        ),
    ];
    return FutureBuilder<List<Station>>(
      key: ObjectKey(results),
      future: results,
      builder: (context, snap) {
        if (results == null) return const SizedBox.shrink();
        final done = snap.connectionState == ConnectionState.done;
        return _stations(snap.data ?? const <Station>[], header: [
          ...header,
          if (!done)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (snap.hasError)
            ListTile(title: const Text('Sem conexão. Tentar de novo'), onTap: _load)
          else if (snap.data!.isEmpty)
            const ListTile(title: Text('Nenhuma rádio achada')),
        ]);
      },
    );
  }

  Widget _stations(List<Station> stations, {List<Widget> header = const []}) => ListView.builder(
        itemCount: header.length + stations.length,
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          final s = stations[i - header.length];
          return StationRow(
            station: s,
            selected: s.id == engine.current?.id,
            favorite: library.has(s),
            onTap: () => _play(s, stations),
            onStar: () => library.toggle(s),
          );
        },
      );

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
