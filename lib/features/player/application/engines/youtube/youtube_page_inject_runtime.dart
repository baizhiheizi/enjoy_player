/// Runtime slices of the watch-page injection payload: `<video>` event/state
/// push hooks and reactive layout enforcement.
library;

const String kYoutubeInjectEventsScript = r'''  function pushVideoState(video){
    if(!video||isAd()||video.seeking) return;
    var bridge=window.flutter_inappwebview;
    if(!bridge||typeof bridge.callHandler!=='function') return;
    var t=(isFinite(video.currentTime)&&video.currentTime>=0)?video.currentTime:0;
    var d=(isFinite(video.duration)&&video.duration>0)?video.duration:0;
    var r=(isFinite(video.playbackRate)&&video.playbackRate>0)?video.playbackRate:1;
    var s=video.ended?2:(video.paused?0:1);
    if(t>0) savedTime=t;
    bridge.callHandler('onVideoState',JSON.stringify({t:t,d:d,r:r,s:s}));
  }

  function hookVideo(video){
    enableInlinePlayback(video);
    disableTextTracks(video);
    disableYoutubeCaptions();
    video.addEventListener('webkitbeginfullscreen',function(){
      if(typeof video.webkitSetPresentationMode==='function'){
        try{video.webkitSetPresentationMode('inline');}catch(e){}
      }
    },true);
    var events=['play','playing','pause','ended',
                'waiting','canplay','error','loadedmetadata',
                'seeking','seeked','ratechange'];
    events.forEach(function(e){
      video.addEventListener(e,function(){
        if(isAd()) return;
        var args=[e];
        if(e==='loadedmetadata') args.push(video.duration||0);
        if(e==='pause') args.push(pauseContext(video));
        if(e==='seeking'||e==='seeked') args.push(video.currentTime||0);
        if(e==='ratechange') args.push(video.playbackRate||1);
        window.flutter_inappwebview.callHandler(
          'onVideoEvent',args[0],args.length>1?args[1]:null);
        if(e==='playing'||e==='pause'||e==='ended'||
           e==='loadedmetadata'||e==='seeked'||e==='ratechange'){
          pushVideoState(video);
        }
      });
    });
    video.addEventListener('timeupdate',function(){
      if(isAd()) return;
      if(isFinite(video.currentTime)&&video.currentTime>0){
        savedTime=video.currentTime;
      }
      pushVideoState(video);
    });
  }

  function pauseContext(video){
    var ps='?';
    try{
      var p=document.querySelector('#movie_player');
      if(p&&typeof p.getPlayerState==='function') ps=p.getPlayerState();
    }catch(e){}
    var vis='?';
    try{vis=document.visibilityState;}catch(e){}
    var foc='?';
    try{foc=document.hasFocus()?'1':'0';}catch(e){}
    var muted='?';
    try{muted=video.muted?'1':'0';}catch(e){}
    var rs='?';
    try{rs=video.readyState;}catch(e){}
    var buf='?';
    try{
      buf='0';
      for(var i=0;i<video.buffered.length;i++){
        if(video.buffered.start(i)<=video.currentTime&&
           video.currentTime<video.buffered.end(i)){
          buf=(video.buffered.end(i)-video.currentTime).toFixed(1);
          break;
        }
      }
    }catch(e){}
    var vol='?';
    try{vol=(video.volume==null?'?':video.volume);}catch(e){}
    return 'vis='+vis+' foc='+foc+' muted='+muted+' vol='+vol+
           ' pstate='+ps+' rs='+rs+' buf='+buf;
  }

  function syncState(video){
    if(!video||isAd()) return;
    if(video.readyState>=1){
      window.flutter_inappwebview.callHandler(
        'onVideoEvent','loadedmetadata',video.duration||0);
    }
    if(!video.paused && !video.ended){
      window.flutter_inappwebview.callHandler('onVideoEvent','playing');
    }else if(video.ended){
      window.flutter_inappwebview.callHandler('onVideoEvent','ended');
    }else{
      window.flutter_inappwebview.callHandler(
        'onVideoEvent','pause',pauseContext(video));
    }
    pushVideoState(video);
  }

''';

const String kYoutubeInjectEnforcementScript = r'''  function rebuildMids(){
    mids=[];
    if(!v||!player) return;
    var tmp=v.parentElement;
    while(tmp && tmp!==player){mids.push(tmp);tmp=tmp.parentElement;}
  }

  var mo=null;

  function observeLayoutTargets(){
    if(!mo) return;
    mo.disconnect();
    try{
      mo.observe(document.documentElement,
                 {childList:true,subtree:true,attributes:false});
    }catch(e){}
    var pinned=[];
    if(player) pinned.push(player);
    if(v) pinned.push(v);
    for(var i=0;i<mids.length;i++){pinned.push(mids[i]);}
    for(i=0;i<pinned.length;i++){
      try{
        mo.observe(pinned[i],{
          childList:false,
          subtree:false,
          attributes:true,
          attributeFilter:['class','style']
        });
      }catch(e){}
    }
  }

  function installLayoutObservers(){
    if(typeof MutationObserver!=='function') return;
    try{mo=new MutationObserver(scheduleEnforce);}catch(e){mo=null;return;}
    observeLayoutTargets();
  }

  function scheduleEnforce(){
    if(enforcePending||reloading) return;
    enforcePending=true;
    setTimeout(function(){
      enforcePending=false;
      enforce();
    },50);
  }

  function applyLayout(){
    styleOnce(document.documentElement,
              {overflow:'hidden',background:'#000'},'overflow');
    styleOnce(document.body,
              {margin:'0',padding:'0',overflow:'hidden',background:'#000'},
              'margin');

    if(player){
      styleOnce(player,{
        position:'fixed',
        top:'0',
        left:'0',
        width:'100vw',
        height:'100vh',
        'z-index':'999999',
        overflow:'hidden',
        background:'#000',
        margin:'0',
        padding:'0',
        transform:'none',
        display:'block',
        visibility:'visible',
        opacity:'1'
      },'position');
    }

    mids.forEach(function(el){
      styleOnce(el,{
        width:'100%',
        height:'100%',
        display:'block',
        visibility:'visible',
        opacity:'1',
        position:'absolute',
        top:'0',
        left:'0',
        overflow:'hidden',
        'max-height':'none',
        'max-width':'none',
        'min-height':'0',
        margin:'0',
        padding:'0',
        transform:'none',
        background:'#000'
      },'min-height');
    });

    if(v){
      styleOnce(v,{
        width:'100%',
        height:'100%',
        position:'absolute',
        top:'0',
        left:'0',
        display:'block',
        visibility:'visible',
        'object-fit':'contain',
        margin:'0',
        padding:'0',
        transform:'none',
        background:'#000'
      },'object-fit');
    }

    for(var i=0;i<chain.length;i++){
      var parent=chain[i].parentElement;
      if(!parent) continue;
      Array.from(parent.children).forEach(function(sib){
        if(sib===chain[i]) return;
        var tag=sib.tagName;
        if(tag==='STYLE'||tag==='SCRIPT'||tag==='LINK'
           ||tag==='META'||tag==='HEAD') return;
        styleOnce(sib,{display:'none'},'display');
      });
    }
  }

  function enforce(){
    if(reloading) return;

    var adNow=isAd();
    if(!adNow && v && isFinite(v.currentTime) && v.currentTime>0){
      savedTime=v.currentTime;
    }

    if(!wasAd && adNow){
      wasAd=true;
    } else if(wasAd && !adNow){
      wasAd=false;
      reloading=true;
      window.flutter_inappwebview.callHandler('onAdReload',savedTime);
      window.flutter_inappwebview.callHandler('onVideoEvent','waiting');
      var url='https://m.youtube.com/watch?v='+curVid+(Math.floor(savedTime)>0?'&t='+Math.floor(savedTime)+'s':'');
      location.href=url;
      return;
    }

    var currentV=mainVideo();
    if(currentV && currentV!==v){
      v=currentV;
      hookVideo(v);
      rebuildMids();
      enableInlinePlayback(v);
      v.autoplay=false;
      v.removeAttribute('autoplay');
      v.loop=false;
      observeLayoutTargets();
      setTimeout(function(){syncState(v);},200);
    }
    if(!v) return;

    enableInlinePlayback(v);
    disableTextTracks(v);
    hideCaptionDom();
    disableYoutubeCaptions();

    applyLayout();
  }

''';
