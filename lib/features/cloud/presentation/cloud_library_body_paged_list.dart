part of 'cloud_library_body.dart';

/// Page cursor and loading state for one cloud catalog tab.
class _CloudPagedList {
  final List<RemoteLibraryItem> items = [];
  final Set<String> _seenIds = <String>{};
  int nextPage = 1;
  int resetGeneration = 0;
  bool loading = false;
  bool done = false;
  Object? error;
  bool _singlePage = true;
  int _generation = 0;

  Future<void> load({
    required bool reset,
    required CloudSortOrder sortOrder,
    required bool Function() isMounted,
    required void Function(VoidCallback fn) setState,
    required Future<List<RemoteLibraryItem>> Function(int page) fetch,
  }) async {
    if (!reset && (loading || done)) return;
    final generation = ++_generation;
    setState(() {
      loading = true;
      error = null;
    });
    final requestPage = reset ? 1 : nextPage;
    try {
      final batch = await fetch(requestPage);
      if (!isMounted() || generation != _generation) return;
      setState(() {
        if (reset) {
          resetGeneration++;
          items.clear();
          _seenIds.clear();
          done = false;
          _singlePage = true;
        }
        final added = <RemoteLibraryItem>[
          for (final item in batch)
            if (_seenIds.add(item.id)) item,
        ];
        if (!reset && added.isNotEmpty) {
          _singlePage = false;
        }
        items.addAll(added);
        nextPage = requestPage + 1;
        if (batch.isEmpty ||
            added.isEmpty ||
            batch.length < kCloudIndexPageSize) {
          done = true;
        }
        if (done && _singlePage) {
          items.sort(sortOrder.compareItems);
        }
      });
    } on Object catch (e, st) {
      _log.warning('Cloud library page fetch failed', e, st);
      if (isMounted() && generation == _generation) {
        setState(() => error = e);
      }
    } finally {
      if (isMounted() && generation == _generation) {
        setState(() => loading = false);
      }
    }
  }
}
