/// Pure-Dart media kind enum shared across library, cloud, and persistence.
library;

enum MediaKind { audio, video }

extension MediaKindX on MediaKind {
  String get storageValue => switch (this) {
    MediaKind.audio => 'audio',
    MediaKind.video => 'video',
  };

  /// Weapp / Dexie `TargetType` string (`Video` | `Audio`).
  String get dexieTargetType => switch (this) {
    MediaKind.video => 'Video',
    MediaKind.audio => 'Audio',
  };

  static MediaKind fromStorage(String kind) {
    switch (kind) {
      case 'video':
        return MediaKind.video;
      default:
        return MediaKind.audio;
    }
  }
}
