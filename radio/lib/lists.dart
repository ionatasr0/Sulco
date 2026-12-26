import 'package:flutter/material.dart';

import 'catalog.dart';
import 'station.dart';
import 'theme.dart';

/// Lista com uma barra que da para pegar e arrastar.
class DragList extends StatefulWidget {
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback? onNearEnd;
  const DragList({super.key, required this.count, required this.itemBuilder, this.onNearEnd});

  @override
  State<DragList> createState() => _DragListState();
}

class _DragListState extends State<DragList> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) widget.onNearEnd?.call();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        interactive: true,
        thickness: 12,
        radius: const Radius.circular(6),
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.only(right: 14),
          itemCount: widget.count,
          itemBuilder: widget.itemBuilder,
        ),
      );
}

/// Radios do catalogo, carregando mais conforme a lista desce.
class RemoteList extends StatefulWidget {
  final Map<String, String> filter;
  final bool paged;
  final Widget? header;
  final Widget Function(Station, List<Station>) row;
  const RemoteList({
    super.key,
    required this.filter,
    required this.row,
    this.paged = true,
    this.header,
  });

  @override
  State<RemoteList> createState() => _RemoteListState();
}

class _RemoteListState extends State<RemoteList> {
  static const _page = 100;
  final List<Station> _items = [];
  int _offset = 0;
  bool _loading = false;
  bool _failed = false;
  bool _more = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || !_more) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final next = await Catalog.search({
        ...widget.filter,
        'limit': '$_page',
        'offset': '$_offset',
      });
      if (!mounted) return;
      final seen = {for (final s in _items) s.id};
      _items.addAll(next.where((s) => !seen.contains(s.id)));
      _offset += _page;
      _more = widget.paged && next.isNotEmpty;
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final top = widget.header == null ? 0 : 1;
    return DragList(
      count: top + _items.length + 1,
      onNearEnd: () {
        if (!_failed) _load();
      },
      itemBuilder: (context, i) {
        if (i < top) return widget.header!;
        if (i - top < _items.length) return widget.row(_items[i - top], _items);
        if (_loading) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (_failed) {
          return ListTile(title: const Text('Sem conexão. Tentar de novo'), onTap: _load);
        }
        if (_items.isEmpty) return const ListTile(title: Text('Nenhuma rádio achada'));
        if (_more) return ListTile(title: const Text('Carregar mais'), onTap: _load);
        return const SizedBox(height: 16);
      },
    );
  }
}

/// Paises ou generos: os favoritos da casa primeiro, depois todos do catalogo.
class ChoiceList extends StatefulWidget {
  final Map<String, String> pinned;
  final Future<List<Choice>> Function() load;
  final void Function(Choice) onPick;
  const ChoiceList({super.key, required this.pinned, required this.load, required this.onPick});

  @override
  State<ChoiceList> createState() => _ChoiceListState();
}

class _ChoiceListState extends State<ChoiceList> {
  late Future<List<Choice>> _all = widget.load();
  String _text = '';

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Filtrar',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _text = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Choice>>(
            future: _all,
            builder: (context, snap) {
              final taken = widget.pinned.values.toSet();
              final list = [
                for (final e in widget.pinned.entries) Choice(e.key, e.value),
                ...?snap.data?.where((c) => !taken.contains(c.value)),
              ].where((c) => c.label.toLowerCase().contains(_text)).toList();
              return DragList(
                count: list.length + 1,
                itemBuilder: (context, i) {
                  if (i == list.length) {
                    if (snap.hasError) {
                      return ListTile(
                        title: const Text('Sem conexão. Carregar a lista completa'),
                        onTap: () => setState(() {
                          _all = widget.load();
                        }),
                      );
                    }
                    return snap.hasData
                        ? const SizedBox(height: 16)
                        : const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          );
                  }
                  final c = list[i];
                  return ListTile(
                    title: Text(c.label,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle(16)),
                    trailing: Text(c.count > 0 ? '${c.count}' : '',
                        style: const TextStyle(color: muted)),
                    shape: const Border(bottom: BorderSide(color: line)),
                    onTap: () => widget.onPick(c),
                  );
                },
              );
            },
          ),
        ),
      ]);
}
