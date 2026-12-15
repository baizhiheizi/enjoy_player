part of 'cloud_library_body.dart';

/// Cursor + loading state for one cloud catalog tab.
class _CloudPagedList {
  final List<RemoteLibraryItem> items = [];
  String? cursor;
  bool loading = false;
  bool done = false;
  int _generation = 0;

  Future<void> load({
    required bool reset,
    required bool Function() isMounted,
    required void Function(VoidCallback fn) setState,
    required Future<List<RemoteLibraryItem>> Function(String? cursor) fetch,
  }) async {
    if (!reset && (loading || done)) return;
    final generation = ++_generation;
    setState(() {
      loading = true;
      if (reset) {
        items.clear();
        cursor = null;
        done = false;
      }
    });
    try {
      final batch = await fetch(cursor);
      if (!isMounted() || generation != _generation) return;
      setState(() {
        items.addAll(batch);
        if (batch.isEmpty) {
          done = true;
        } else {
          cursor = batch.last.rawJson['updatedAt']?.toString();
          if (batch.length < CloudIndexRepository.pageSize) {
            done = true;
          }
        }
      });
    } on Object catch (e, st) {
      _log.warning('Cloud library page fetch failed', e, st);
    } finally {
      if (isMounted() && generation == _generation) {
        setState(() => loading = false);
      }
    }
  }
}
