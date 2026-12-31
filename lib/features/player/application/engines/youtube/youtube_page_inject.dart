/// Injected on each YouTube mobile watch [onLoadStop] to hide chrome and push
/// HTML5 `<video>` events and state snapshots back to Dart.
library;

import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_page_inject_runtime.dart';

export 'youtube_page_inject_runtime.dart';

const String kYoutubeInjectBootstrapScript = r'''(function(){
  if(window.__enjoyYtMwc){return;}
  window.__enjoyYtMwc=1;

  try{document.hasFocus=function(){return true;};}catch(e){}
  try{window.dispatchEvent(new Event('focus'));}catch(e){}

  function mainVideo(){
    var p=document.querySelector('.html5-video-player');
    if(!p) return document.querySelector('video');
    return p.querySelector('video')||document.querySelector('video');
  }

  var v=null;
  var player=null;
  var mids=[];
  var chain=[];
  var curVid=(new URL(location.href)).searchParams.get('v')||'';

  var wasAd=false;
  var savedTime=0;
  var reloading=false;
  var enforcePending=false;

  function isAd(){
    return player && player.classList.contains('ad-showing');
  }

  function enableInlinePlayback(video){
    video.setAttribute('playsinline','');
    video.setAttribute('webkit-playsinline','');
    video.playsInline=true;
    if(typeof video.webkitSetPresentationMode==='function'){
      try{video.webkitSetPresentationMode('inline');}catch(e){}
    }
  }

''';

const String kYoutubeInjectCaptionsScript =
    r'''  function installInlineGuards(){
    if(window.__enjoyYtInlineGuards){return;}
    window.__enjoyYtInlineGuards=1;
    var style=document.createElement('style');
    style.id='__enjoyYtInlineStyle';
    style.textContent=[
      '.ytp-fullscreen-button,.ytp-size-button,.fullscreen-icon',
      '{display:none!important;pointer-events:none!important;}',
      'button[aria-label*="Fullscreen"],button[aria-label*="全屏"]',
      '{display:none!important;pointer-events:none!important;}',
      '.ytp-caption-window-container,.caption-window,',
      '.ytp-caption-window-bottom,.ytp-caption-window-top,',
      '.ytp-caption-window-rollup,.ytp-caption-segment,',
      '.player-captions-container,.captions-text',
      '{display:none!important;visibility:hidden!important;',
      'pointer-events:none!important;opacity:0!important;}'
    ].join('');
    document.head.appendChild(style);
  }

  function disableTextTracks(video){
    if(!video||!video.textTracks) return;
    try{
      for(var i=0;i<video.textTracks.length;i++){
        video.textTracks[i].mode='disabled';
      }
    }catch(e){}
  }

  var captionSel='.ytp-caption-window-container,.caption-window,'+
    '.ytp-caption-window-bottom,.ytp-caption-window-top,'+
    '.ytp-caption-window-rollup,.ytp-caption-segment,'+
    '.player-captions-container,.captions-text';

  var STAMP='__enjoyYtStyled';

  function styleOnce(el,props,mark){
    if(!el) return;
    if(el[STAMP]){
      if(!mark) return;
      try{
        if(el.style.getPropertyValue(mark)===props[mark]) return;
      }catch(e){return;}
    }
    el[STAMP]=1;
    for(var k in props){
      if(Object.prototype.hasOwnProperty.call(props,k)){
        el.style.setProperty(k,props[k],'important');
      }
    }
  }

  function hideCaptionDom(){
    var root=player||document;
    var nodes=root.querySelectorAll
      ? root.querySelectorAll(captionSel)
      : [];
    for(var i=0;i<nodes.length;i++){
      styleOnce(nodes[i],{
        display:'none',
        visibility:'hidden',
        opacity:'0',
        'pointer-events':'none'
      },'display');
    }
  }

  function disableYoutubeCaptions(){
    if(isAd()) return;
    var p=player||document.querySelector('.html5-video-player');
    if(!p) return;
    var hasCaptionDom=!!(
      p.querySelector(captionSel)||
      document.querySelector('.ytp-caption-window-container,.caption-window')
    );
    if(!hasCaptionDom && typeof p.getOption!=='function') return;
    if(!hasCaptionDom){
      try{
        var track=p.getOption('captions','track');
        if(!track||!track.languageCode) return;
      }catch(e){return;}
    }
    try{
      if(typeof p.unloadModule==='function'){
        p.unloadModule('captions');
        p.unloadModule('cc');
      }
    }catch(e){}
    try{
      if(typeof p.setOption==='function'){
        p.setOption('captions','track',{});
        p.setOption('cc','track',{});
      }
    }catch(e){}
  }

''';

const String kYoutubeInjectSetupScript = r'''  function setup(){
    v=mainVideo();
    if(!v){setTimeout(setup,300);return;}

    player=v.closest('.html5-video-player')||v.parentElement;
    rebuildMids();

    chain=[];
    var tmp=player;
    while(tmp){chain.push(tmp);tmp=tmp.parentElement;}

    installInlineGuards();
    enforce();
    installLayoutObservers();

    setInterval(enforce,1000);

    v.autoplay=false;
    v.removeAttribute('autoplay');
    v.loop=false;

    hookVideo(v);

    var origPush=history.pushState.bind(history);
    var origReplace=history.replaceState.bind(history);
    history.pushState=function(s,t,u){
      if(u && typeof u==='string' && u.indexOf('/watch')>=0){
        try{
          var nv=(new URL(u,location.href)).searchParams.get('v');
          if(nv && nv!==curVid) return;
        }catch(e){}
      }
      origPush(s,t,u);
    };
    history.replaceState=function(s,t,u){
      if(u && typeof u==='string' && u.indexOf('/watch')>=0){
        try{
          var nv=(new URL(u,location.href)).searchParams.get('v');
          if(nv && nv!==curVid) return;
        }catch(e){}
      }
      origReplace(s,t,u);
    };

    syncState(v);
  }
  setup();
})();
''';

const String kYoutubeMobileWatchInjectScript =
    kYoutubeInjectBootstrapScript +
    kYoutubeInjectCaptionsScript +
    kYoutubeInjectEventsScript +
    kYoutubeInjectEnforcementScript +
    kYoutubeInjectSetupScript;

Future<void> injectYoutubeMobileWatchPage(YoutubeJsChannel channel) {
  return channel.evaluate(kYoutubeMobileWatchInjectScript);
}
