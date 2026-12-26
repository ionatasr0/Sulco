import 'disc.dart';

/// Um lugar na fila. A chave diferencia a mesma faixa colocada duas vezes.
class Entry {
  Entry(this.track, {this.manual = false}) : key = _next++;
  static int _next = 0;

  final Track track;

  /// Colocada à mão pelo usuário (toca antes do resto do disco).
  final bool manual;
  final int key;
}

/// Quantas faixas escolhidas à mão vêm logo depois da atual.
int manualAhead(List<Entry> items, int index) {
  var n = 0;
  while (index + 1 + n < items.length && items[index + 1 + n].manual) {
    n++;
  }
  return n;
}

/// Onde entra uma faixa nova. A ordem é sempre: atual, escolhidas, resto do disco.
int manualSlot(List<Entry> items, int index, {required bool next}) {
  if (items.isEmpty) return 0;
  return next ? index + 1 : index + 1 + manualAhead(items, index);
}

/// Troca o disco sem perder o que o usuário tinha escolhido.
List<Entry> withDisc(List<Track> tracks, int start, List<Entry> chosen) => [
      for (final t in tracks.take(start + 1)) Entry(t),
      ...chosen,
      for (final t in tracks.skip(start + 1)) Entry(t),
    ];
