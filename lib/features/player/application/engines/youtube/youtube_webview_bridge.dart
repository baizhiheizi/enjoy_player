/// The YouTube JS protocol: every script Dart evaluates into the watch
/// page, the decode of every value the page hands back, and the URL/UA
/// setup the WebView needs behind the [YoutubeJsChannel] seam.
library;

import 'dart:convert';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

export 'youtube_webview_settings.dart';

final _log = logNamed('youtube.webview_bridge');

/// One decoded DOM sample from `YoutubeWebViewBridge.pollScript` or an
/// `onVideoState` push payload.
typedef YoutubePollSample = ({
  Duration position,
  Duration? duration,
  bool paused,
  bool ended,
  double playbackRate,
});

const double kYoutubeMinPlaybackRate = 0.25;
const double kYoutubeMaxPlaybackRate = 2.0;

double normalizeYoutubePlaybackRate(double? raw) {
  if (raw == null || !raw.isFinite || raw <= 0) return 1.0;
  return raw.clamp(kYoutubeMinPlaybackRate, kYoutubeMaxPlaybackRate);
}

YoutubePollSample? decodeYoutubePollSample(Object? result) {
  if (result == null) return null;
  final Map<String, dynamic> json;
  try {
    json = jsonDecode(result.toString()) as Map<String, dynamic>;
  } on Object {
    return null;
  }

  final rawSeconds = json['t'];
  final rawState = json['s'];
  if (rawSeconds is! num || rawState is! num) return null;
  final state = rawState.toInt();
  const kStatePaused = 0;
  const kStatePlaying = 1;
  const kStateEnded = 2;
  if (state != kStatePaused && state != kStatePlaying && state != kStateEnded) {
    return null;
  }

  final seconds = rawSeconds.toDouble();
  if (!seconds.isFinite || seconds < 0) return null;
  final position = Duration(milliseconds: (seconds * 1000).round());
  final jsPaused = state == kStatePaused;
  final jsEnded = state == kStateEnded;

  Duration? newDuration;
  final rawDur = json['d'];
  final dur = rawDur is num ? rawDur.toDouble() : 0;
  if (dur > 0 && dur.isFinite) {
    newDuration = Duration(milliseconds: (dur * 1000).round());
  }

  final rawRate = json['r'];
  final playbackRate = normalizeYoutubePlaybackRate(
    rawRate is num ? rawRate.toDouble() : null,
  );

  return (
    position: position,
    duration: newDuration,
    paused: jsPaused,
    ended: jsEnded,
    playbackRate: playbackRate,
  );
}

class YoutubeWebViewBridge {
  YoutubeWebViewBridge._();

  static WebUri get idleUri => WebUri('about:blank');

  static WebUri watchUri(String videoId) =>
      WebUri('https://m.youtube.com/watch?v=$videoId');

  /// Locates the `<video>` element inside YouTube's player container.
  static const String locateVideo = '''
      var p=document.querySelector('.html5-video-player');
      var v=p?p.querySelector('video'):null;
      if(!v) v=document.querySelector('video');
  ''';

  static const String _findVideoAndPlayer =
      '''
      $locateVideo
      var mp=document.querySelector('#movie_player')||p;
      if(!mp||typeof mp.playVideo!=='function') mp=null;
  ''';

  static const String _startPlaybackBody = '''
      var attempt=(window.__enjoyYtPlayAttempt||0)+1;
      window.__enjoyYtPlayAttempt=attempt;
      function rejected(error){
        if(window.__enjoyYtPlayAttempt!==attempt) return;
        var name=error&&error.name?error.name:'UnknownError';
        var message=error&&error.message?error.message:'';
        var bridge=window.flutter_inappwebview;
        if(bridge&&typeof bridge.callHandler==='function'){
          bridge.callHandler(
            'onVideoEvent','playRejected',name+(message?': '+message:''));
        }
      }
      if(mp){
        try{mp.playVideo();}catch(e){}
      } else {
        try{
          var result=v.play();
          if(result&&typeof result.catch==='function') result.catch(rejected);
        }catch(error){rejected(error);}
      }
  ''';

  static const String _pauseBody = '''
      window.__enjoyYtPlayAttempt=(window.__enjoyYtPlayAttempt||0)+1;
      if(mp){try{mp.pauseVideo();}catch(e){}}
      else if(v){v.pause();}
  ''';

  static const String playScript =
      '''
    (function(){
      $_findVideoAndPlayer
      if(!v) return;
      $_startPlaybackBody
    })();
  ''';

  /// Atomic toggle based on the live `<video>` element; returns `'play'`,
  /// `'pause'`, or `null` when no `<video>` was found.
  static const String playOrPauseScript =
      '''
    (function(){
      $_findVideoAndPlayer
      if(!v) return null;
      var paused=v.paused||v.ended;
      if(mp&&typeof mp.isPaused==='function'){
        try{paused=!!mp.isPaused();}catch(e){}
      }
      if(paused){
        $_startPlaybackBody
        return 'play';
      } else {
        $_pauseBody
        return 'pause';
      }
    })();
  ''';

  static const String pauseScript =
      '''
    (function(){
      $_findVideoAndPlayer
      $_pauseBody
    })();
  ''';

  static const String stopScript =
      '''
    (function(){
      $_findVideoAndPlayer
      $_pauseBody
      if(v){v.currentTime=0;}
    })();
  ''';

  /// Re-asserts the pinned focus state in the watch page.
  static const String focusWindowScript = '''
    (function(){
      try{document.hasFocus=function(){return true;};}catch(e){}
      try{window.dispatchEvent(new Event('focus'));}catch(e){}
      try{return document.hasFocus();}catch(e){return null;}
    })();
  ''';

  static Future<void> refocusWindow(YoutubeJsChannel? channel) async {
    await channel?.evaluate(focusWindowScript);
  }

  /// Data-gated play for immediate-pause recovery.
  static const String playWhenReadyScript =
      '''
    (function(){
      $_findVideoAndPlayer
      if(!v) return;
      var attempt=(window.__enjoyYtPlayAttempt||0)+1;
      window.__enjoyYtPlayAttempt=attempt;
      var tries=0;
      function ahead(){
        try{
          for(var i=0;i<v.buffered.length;i++){
            if(v.buffered.start(i)<=v.currentTime&&v.currentTime<v.buffered.end(i)){
              return v.buffered.end(i)-v.currentTime;
            }
          }
        }catch(e){}
        return 0;
      }
      function step(){
        if(window.__enjoyYtPlayAttempt!==attempt) return;
        if(tries++>20) return;
        if(v.readyState>=3&&ahead()>=1){
          try{
            if(mp){mp.playVideo();}
            else{
              var r=v.play();
              if(r&&typeof r.catch==='function') r.catch(function(){});
            }
          }catch(e){}
          return;
        }
        setTimeout(step,250);
      }
      step();
    })();
  ''';

  static Future<void> playWhenReady(YoutubeJsChannel? channel) async {
    await channel?.evaluate(playWhenReadyScript);
  }

  static Future<void> play(YoutubeJsChannel? channel) async {
    await channel?.evaluate(playScript);
  }

  static Future<String?> playOrPause(YoutubeJsChannel? channel) async {
    final result = await channel?.evaluate(playOrPauseScript);
    return result is String ? result : null;
  }

  static Future<void> pause(YoutubeJsChannel? channel) async {
    await channel?.evaluate(pauseScript);
  }

  static Future<void> seekToSeconds(
    YoutubeJsChannel? channel,
    double seconds,
  ) async {
    await channel?.evaluate('''
        (function(){
          $_findVideoAndPlayer
          if(v) v.currentTime=$seconds;
        })();
      ''');
  }

  static Future<void> stop(YoutubeJsChannel? channel) async {
    await channel?.evaluate(stopScript);
  }

  static Future<void> setPlaybackRate(
    YoutubeJsChannel? channel,
    double speed,
  ) async {
    await channel?.evaluate('''
        (function(){
          $_findVideoAndPlayer
          if(v) v.playbackRate=$speed;
        })();
      ''');
  }

  /// Idempotent volume/mute script preferring the page player API.
  static String setVolumeScript(double volume) =>
      '''
        (function(){
          $_findVideoAndPlayer
          var vol=$volume;
          if(v){
            var wantMuted=(vol<=0.001);
            var volDelta=(typeof v.volume==='number')?Math.abs(v.volume-vol):1;
            var stateMatches=wantMuted?(v.muted===true):(v.muted===false&&volDelta<=0.001);
            if(stateMatches) return;
          }
          if(mp){
            try{
              if(vol<=0.001){
                if(typeof mp.mute==='function'){mp.mute();}
                else{mp.setVolume(0);}
              }else{
                if(typeof mp.unMute==='function'){mp.unMute();}
                mp.setVolume(Math.round(vol*100));
              }
            }catch(e){}
            return;
          }
          if(v){v.volume=vol;v.muted=(vol<=0.001);}
        })();
      ''';

  static Future<void> setVolume(
    YoutubeJsChannel? channel,
    double volume,
  ) async {
    await channel?.evaluate(setVolumeScript(volume));
  }

  static Future<void> loadWatchPage(
    YoutubeJsChannel? channel,
    String videoId,
  ) async {
    await channel?.loadUri(watchUri(videoId));
  }

  static Future<void> loadIdlePage(YoutubeJsChannel? channel) async {
    await channel?.loadUri(idleUri);
  }

  /// Re-applies `playsinline` on the active `<video>` (iOS WKWebView safety net).
  static Future<void> forceInlinePlayback(YoutubeJsChannel? channel) async {
    await channel?.evaluate('''
        (function(){
          $_findVideoAndPlayer
          if(!v) return;
          v.setAttribute('playsinline','');
          v.setAttribute('webkit-playsinline','');
          v.playsInline=true;
          if(typeof v.webkitSetPresentationMode==='function'){
            try{v.webkitSetPresentationMode('inline');}catch(e){}
          }
        })();
      ''');
  }

  /// Polls the HTML5 `<video>` element for position / duration / state / rate.
  static const String pollScript =
      '''
      (function(){
        $locateVideo
        if(!v) return null;
        if(p && p.classList.contains('ad-showing')) return null;
        var s=v.paused?0:(v.ended?2:1);
        return JSON.stringify({
          t:v.currentTime||0,
          d:(v.duration && isFinite(v.duration))?v.duration:0,
          r:(v.playbackRate && isFinite(v.playbackRate))?v.playbackRate:1,
          s:s
        });
      })();
    ''';

  /// Decodes a [pollScript] or `onVideoState` payload.
  static YoutubePollSample? decodePollSample(Object? result) =>
      decodeYoutubePollSample(result);

  /// One fallback poll tick. No-ops when disposed or channel is gone.
  static Future<void> poll({
    required bool disposed,
    required YoutubeJsChannel? channel,
    required void Function({
      required Duration position,
      Duration? newDuration,
      required bool jsPaused,
      required bool jsEnded,
    })
    onResult,
  }) async {
    if (disposed || channel == null) return;
    try {
      final sample = decodePollSample(await channel.evaluate(pollScript));
      if (sample == null) return;
      onResult(
        position: sample.position,
        newDuration: sample.duration,
        jsPaused: sample.paused,
        jsEnded: sample.ended,
      );
    } on Object catch (e, st) {
      _log.finest('poll failed', e, st);
    }
  }
}
