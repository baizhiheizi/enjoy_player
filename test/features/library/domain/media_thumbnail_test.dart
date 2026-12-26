import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/domain/media_thumbnail.dart';
import 'package:flutter_test/flutter_test.dart';

Media _media({String provider = 'user', String? thumbnailPath}) {
  return Media(
    id: 'm-1',
    kind: MediaKind.video,
    title: 'Sample',
    sourceUri: 'file:///m.mp4',
    thumbnailPath: thumbnailPath,
    durationMs: 1000,
    language: 'en',
    contentHash: 'dQw4w9WgXcQ',
    fileSize: 1,
    provider: provider,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  group('localThumbnailPathForMedia', () {
    test('null when a remote YouTube URL supersedes local artwork', () {
      expect(
        localThumbnailPathForMedia(
          _media(provider: 'youtube', thumbnailPath: '/tmp/a.jpg'),
        ),
        isNull,
      );
    });

    test('keeps the stored path for non-YouTube providers', () {
      expect(
        localThumbnailPathForMedia(_media(thumbnailPath: '/tmp/a.jpg')),
        '/tmp/a.jpg',
      );
    });

    test('keeps a YouTube row with no remote artwork resolvable', () {
      expect(
        localThumbnailPathForMedia(_media(provider: 'youtube')),
        isNull,
        reason: 'no stored thumbnail path to resolve',
      );
    });
  });
}
