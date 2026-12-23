/// Numbers such as APL-2026-0012, counted per year in the order things were
/// created: the same numbers the web console shows (lib/utils/text.ts).
Map<String, String> sequenceNumbers(Iterable<({String id, DateTime createdAt})> items, String prefix) {
  final sorted = items.toList()
    ..sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  final perYear = <int, int>{};
  return {
    for (final item in sorted)
      item.id: '$prefix-${item.createdAt.year}-'
          '${(perYear[item.createdAt.year] = (perYear[item.createdAt.year] ?? 0) + 1).toString().padLeft(4, '0')}',
  };
}
