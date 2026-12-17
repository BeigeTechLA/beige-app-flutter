/// Runs [task] for every item with at most [limit] in flight at once.
Future<void> runBounded<T>(
  Iterable<T> items,
  int limit,
  Future<void> Function(T item) task,
) async {
  final iterator = items.iterator;
  Future<void> worker() async {
    while (iterator.moveNext()) {
      await task(iterator.current);
    }
  }

  await Future.wait(List.generate(limit < 1 ? 1 : limit, (_) => worker()));
}
