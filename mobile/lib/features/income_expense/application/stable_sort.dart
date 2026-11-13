/// Returns a sorted copy. Equal elements keep their input order, as the web's
/// `Array.prototype.sort` does; Dart's `List.sort` makes no such promise.
List<T> stableSorted<T>(Iterable<T> items, int Function(T left, T right) compare) {
  final indexed = <(int, T)>[];
  for (final item in items) {
    indexed.add((indexed.length, item));
  }
  indexed.sort((left, right) {
    final result = compare(left.$2, right.$2);
    return result != 0 ? result : left.$1.compareTo(right.$1);
  });
  return indexed.map((entry) => entry.$2).toList(growable: false);
}
