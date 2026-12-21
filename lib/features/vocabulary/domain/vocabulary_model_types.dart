/// Value enums and content locators for the vocabulary / SRS feature.
library;

/// Word-level SRS status. Wire strings: `new` | `learning` | `reviewing` | `mastered`.
enum VocabularyStatus {
  /// Wire value `new`.
  new_('new'),
  learning('learning'),
  reviewing('reviewing'),
  mastered('mastered');

  const VocabularyStatus(this.wire);
  final String wire;

  static VocabularyStatus fromWire(String value) {
    for (final s in values) {
      if (s.wire == value) return s;
    }
    throw ArgumentError.value(value, 'value', 'Unknown VocabularyStatus');
  }
}

/// Flashcard rating: 0 don't know, 1 know, 2 know well.
enum VocabularyRating {
  dontKnow(0),
  know(1),
  knowWell(2);

  const VocabularyRating(this.value);
  final int value;

  static VocabularyRating fromValue(int value) {
    for (final r in values) {
      if (r.value == value) return r;
    }
    throw ArgumentError.value(value, 'value', 'VocabularyRating must be 0|1|2');
  }
}

/// Context source. Wire: `Video` | `Audio` | `Ebook`.
enum VocabularySourceType {
  video('Video'),
  audio('Audio'),
  ebook('Ebook');

  const VocabularySourceType(this.wire);
  final String wire;

  static VocabularySourceType fromWire(String value) {
    for (final s in values) {
      if (s.wire == value) return s;
    }
    throw ArgumentError.value(value, 'value', 'Unknown VocabularySourceType');
  }
}

/// Locator for video/audio content (milliseconds).
final class MediaLocator {
  const MediaLocator({required this.start, required this.duration});

  factory MediaLocator.fromJson(Map<String, Object?> json) {
    if (json['type'] != type) {
      throw FormatException(
        'Expected MediaLocator type "media", got ${json['type']}',
      );
    }
    return MediaLocator(
      start: (json['start'] as num).toInt(),
      duration: (json['duration'] as num).toInt(),
    );
  }

  /// Always `"media"` on the wire.
  static const String type = 'media';

  /// Start offset in milliseconds.
  final int start;

  /// Duration in milliseconds.
  final int duration;

  Map<String, Object?> toJson() => {
    'type': type,
    'start': start,
    'duration': duration,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaLocator &&
          start == other.start &&
          duration == other.duration;

  @override
  int get hashCode => Object.hash(start, duration);
}

/// Readium-shaped ebook locator (schema-ready; UI deferred).
final class EbookLocator {
  const EbookLocator({
    required this.href,
    required this.locatorType,
    this.title,
    this.locations,
    this.text,
  });

  factory EbookLocator.fromJson(Map<String, Object?> json) {
    if (json['type'] != type) {
      throw FormatException(
        'Expected EbookLocator type "ebook", got ${json['type']}',
      );
    }
    final loc = json['locations'];
    return EbookLocator(
      href: json['href']! as String,
      locatorType: json['locatorType']! as String,
      title: json['title'] as String?,
      locations: loc is Map<String, Object?>
          ? EbookLocatorLocations.fromJson(loc)
          : loc is Map
          ? EbookLocatorLocations.fromJson(Map<String, Object?>.from(loc))
          : null,
      text: json['text'] as String?,
    );
  }

  factory EbookLocator.manual(String sourceId) =>
      EbookLocator(href: 'urn:uuid:$sourceId', locatorType: 'text/plain');

  static const String type = 'ebook';

  bool get isManual =>
      locatorType == 'text/plain' && href.startsWith('urn:uuid:');

  final String href;
  final String locatorType;
  final String? title;
  final EbookLocatorLocations? locations;
  final String? text;

  Map<String, Object?> toJson() => {
    'type': type,
    'href': href,
    'locatorType': locatorType,
    if (title != null) 'title': title,
    if (locations != null) 'locations': locations!.toJson(),
    if (text != null) 'text': text,
  };
}

final class EbookLocatorLocations {
  const EbookLocatorLocations({
    this.fragments,
    this.progression,
    this.totalProgression,
    this.position,
  });

  factory EbookLocatorLocations.fromJson(Map<String, Object?> json) {
    final frags = json['fragments'];
    return EbookLocatorLocations(
      fragments: frags is List ? frags.cast<String>() : null,
      progression: (json['progression'] as num?)?.toDouble(),
      totalProgression: (json['totalProgression'] as num?)?.toDouble(),
      position: (json['position'] as num?)?.toInt(),
    );
  }

  final List<String>? fragments;
  final double? progression;
  final double? totalProgression;
  final int? position;

  Map<String, Object?> toJson() => {
    if (fragments != null) 'fragments': fragments,
    if (progression != null) 'progression': progression,
    if (totalProgression != null) 'totalProgression': totalProgression,
    if (position != null) 'position': position,
  };
}
