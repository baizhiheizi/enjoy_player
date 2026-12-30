/// Canonical string protocol between the watch-page JavaScript and Dart.
library;

/// Event names carried on the `onVideoEvent` handler.
abstract final class YoutubeVideoEventName {
  /// Optimistic play request (may still be followed by a DOM `pause`).
  static const String play = 'play';

  /// Playback actually started (`<video>` `playing`).
  static const String playing = 'playing';

  /// DOM pause (transport waits for poll-streak confirmation).
  static const String pause = 'pause';

  /// A programmatic play promise rejected (autoplay policy).
  static const String playRejected = 'playRejected';

  /// End of media.
  static const String ended = 'ended';

  /// Buffering (`<video>` `waiting`).
  static const String waiting = 'waiting';

  /// Enough data to play (`<video>` `canplay`).
  static const String canplay = 'canplay';

  /// Metadata known; second arg carries the duration in seconds.
  static const String loadedmetadata = 'loadedmetadata';

  /// Element error.
  static const String error = 'error';

  /// Seek started (`<video>` `seeking`); second arg carries current time (s).
  static const String seeking = 'seeking';

  /// Seek finished (`<video>` `seeked`); second arg carries current time (s).
  static const String seeked = 'seeked';

  /// Playback rate changed (`<video>` `ratechange`); second arg carries rate.
  static const String ratechange = 'ratechange';

  /// Every name the Dart side switches over.
  static const Set<String> all = {
    play,
    playing,
    pause,
    playRejected,
    ended,
    waiting,
    canplay,
    loadedmetadata,
    error,
    seeking,
    seeked,
    ratechange,
  };
}

/// Handler names registered by [YoutubeWebViewController] via
/// `addJavaScriptHandler` and called from the page via `callHandler`.
abstract final class YoutubeJsHandlerName {
  static const String onVideoEvent = 'onVideoEvent';
  static const String onVideoState = 'onVideoState';
  static const String onAdReload = 'onAdReload';

  static const Set<String> all = {onVideoEvent, onVideoState, onAdReload};
}

/// Fired once per mount the first time playback is observed running.
typedef YoutubeFirstPlayingFn = void Function();
