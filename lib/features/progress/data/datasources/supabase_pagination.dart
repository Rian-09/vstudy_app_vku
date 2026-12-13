Future<List<T>> fetchAllPages<T>({
  required Future<List<T>> Function(int from, int to) fetchPage,
  int pageSize = 500,
}) async {
  if (pageSize < 1) {
    throw ArgumentError.value(pageSize, 'pageSize');
  }

  final rows = <T>[];
  var from = 0;
  while (true) {
    final page = await fetchPage(from, from + pageSize - 1);
    rows.addAll(page);
    if (page.length < pageSize) return rows;
    from += pageSize;
  }
}
