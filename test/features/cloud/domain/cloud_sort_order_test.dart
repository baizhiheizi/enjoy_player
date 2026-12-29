import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:enjoy_player/features/cloud/domain/remote_library_item.dart';
import 'package:flutter_test/flutter_test.dart';

RemoteLibraryItem _item({
  required String id,
  required String title,
  DateTime? updatedAt,
  DateTime? createdAt,
  Map<String, dynamic>? rawJson,
}) {
  return RemoteLibraryItem(
    id: id,
    isVideo: false,
    title: title,
    durationSeconds: 60,
    language: 'en',
    provider: 'user',
    createdAt: createdAt,
    updatedAt: updatedAt,
    rawJson: rawJson ?? {'id': id},
  );
}

void main() {
  group('CloudSortOrder', () {
    test('defaults to newestFirst with expected wire params', () {
      expect(CloudSortOrder.defaultOrder, CloudSortOrder.newestFirst);
      expect(CloudSortOrder.newestFirst.sortParam, 'updated_at');
      expect(CloudSortOrder.newestFirst.directionParam, 'desc');
      expect(CloudSortOrder.oldestFirst.sortParam, 'updated_at');
      expect(CloudSortOrder.oldestFirst.directionParam, 'asc');
      expect(CloudSortOrder.titleAsc.sortParam, 'title');
      expect(CloudSortOrder.titleAsc.directionParam, 'asc');
      expect(CloudSortOrder.titleDesc.sortParam, 'title');
      expect(CloudSortOrder.titleDesc.directionParam, 'desc');
    });

    test(
      'sorts by updatedAt with createdAt and id tie-breakers and nulls last',
      () {
        final t1 = DateTime.utc(2026, 1, 1, 10, 0);
        final t2 = DateTime.utc(2026, 1, 1, 11, 0);
        final t3 = DateTime.utc(2026, 1, 1, 12, 0);

        final items = [
          _item(id: 'null-id', title: 'Missing'),
          _item(id: 'a', title: 'Old', updatedAt: t1, createdAt: t1),
          _item(id: 'b', title: 'Tie 1', updatedAt: t2, createdAt: t1),
          _item(id: 'c', title: 'Tie 2', updatedAt: t2, createdAt: t2),
          _item(id: 'd', title: 'Tie 2b', updatedAt: t2, createdAt: t2),
          _item(
            id: 'e',
            title: 'Raw',
            rawJson: {'id': 'e', 'updatedAt': t3.toIso8601String()},
          ),
        ];

        final newest = [...items]
          ..sort(CloudSortOrder.newestFirst.compareItems);
        expect(newest.map((e) => e.id).toList(), [
          'e',
          'd',
          'c',
          'b',
          'a',
          'null-id',
        ]);

        final oldest = [...items]
          ..sort(CloudSortOrder.oldestFirst.compareItems);
        expect(oldest.map((e) => e.id).toList(), [
          'a',
          'b',
          'c',
          'd',
          'e',
          'null-id',
        ]);
      },
    );

    test(
      'sorts by title case-insensitively with exact title and id tie-breakers',
      () {
        final items = [
          _item(id: '1', title: 'charlie'),
          _item(id: '2', title: 'Beta'),
          _item(id: '3', title: 'beta'),
          _item(id: '4', title: 'Alpha'),
          _item(id: '0', title: 'beta'),
        ];

        final asc = [...items]..sort(CloudSortOrder.titleAsc.compareItems);
        expect(asc.map((e) => e.id).toList(), ['4', '2', '0', '3', '1']);

        final desc = [...items]..sort(CloudSortOrder.titleDesc.compareItems);
        expect(desc.map((e) => e.id).toList(), ['1', '3', '0', '2', '4']);
      },
    );

    test(
      'falls back to snake_case rawJson timestamps when camelCase is absent or empty',
      () {
        final t1 = DateTime.utc(2026, 1, 1, 10, 0);
        final t2 = DateTime.utc(2026, 1, 1, 11, 0);
        final t3 = DateTime.utc(2026, 1, 1, 12, 0);

        final snakeOnly = _item(
          id: 'snake',
          title: 'Snake',
          rawJson: {
            'id': 'snake',
            'updated_at': t2.toIso8601String(),
            'created_at': t1.toIso8601String(),
          },
        );
        final emptyCamel = _item(
          id: 'empty-camel',
          title: 'Empty Camel',
          rawJson: {
            'id': 'empty-camel',
            'updatedAt': '',
            'updated_at': t3.toIso8601String(),
            'createdAt': '',
            'created_at': t2.toIso8601String(),
          },
        );

        expect(snakeOnly.effectiveUpdatedAt, t2);
        expect(snakeOnly.effectiveCreatedAt, t1);
        expect(emptyCamel.effectiveUpdatedAt, t3);
        expect(emptyCamel.effectiveCreatedAt, t2);
      },
    );
  });
}
