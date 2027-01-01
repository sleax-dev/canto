import QtQuick
import com.sleax.canto

// Completely invisible background MusicKit JS v3 Widevine player
// Zero descriptor/play-state race bugs, high-frequency 120ms sync for 60fps word-by-word karaoke lyrics!
Item {
    id: hiddenPlayer
    visible: false
    width: 1
    height: 1

    property bool appleSignedIn: false
    property string storefront: "tr"
    property string devToken: ""
    property string userToken: ""
    property string commandJson: "{}"
    property int lastSeq: 0
    // Catalog id MusicKit is really playing, to check against what was asked for
    property string nowPlayingId: ""
    property real volume: 0.85

    onVolumeChanged: if (webLoader.item) webLoader.item.applyVolume()
    property var eq: ({ enabled: false, bands: [] })
    onEqChanged: if (webLoader.item) webLoader.item.applyEq()

    // The equalizer for Apple's stream: filters between the player and the speakers of the page.
    // It only changes what is heard. Until it is switched on the first time nothing is touched.
    readonly property string eqScript: '
window.__cantoEq = function(next) {
  if (next) window.__CANTO_EQ = next;
  var eq = window.__CANTO_EQ, el = window.__CANTO_EL, g = window.__CANTO_GRAPH;
  if (!eq || !el || (!eq.on && !g)) return;
  if (!g) {
    var ctx = new AudioContext();
    g = window.__CANTO_GRAPH = { ctx: ctx, pre: ctx.createGain(), sources: new WeakMap(), bands: [] };
    var last = g.pre;
    [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000].forEach(function(hz) {
      var f = ctx.createBiquadFilter();
      f.type = "peaking"; f.frequency.value = hz; f.Q.value = 1.41;
      last.connect(f); last = f; g.bands.push(f);
    });
    last.connect(ctx.destination);
    g.out = last;
  }
  if (!g.sources.has(el)) {
    var s = g.ctx.createMediaElementSource(el);
    s.connect(g.pre);
    g.sources.set(el, s);
  }
  if (g.ctx.state !== "running") g.ctx.resume();
  var top = 0, now = g.ctx.currentTime;
  g.bands.forEach(function(f, i) {
    var db = eq.on ? (eq.gains[i] || 0) : 0;
    top = Math.max(top, db);
    f.gain.setTargetAtTime(db, now, 0.03);
  });
  g.pre.gain.setTargetAtTime(Math.pow(10, -top / 20), now, 0.03); // room for the raised bands, so nothing clips
};'

    // Starting songs. MusicKit is fast when it is told in time what comes: a prepared song starts in half a
    // second instead of 1.2, and one that follows in its own queue joins without any silence.
    readonly property string engineScript: '
window.__CANTO_NEXT = null; window.__CANTO_ADV = ""; window.__CANTO_WANT = false; window.__CANTO_PREP = {};
// The certificate for protected playback is the same every time, but must not be cached by the browser.
// Asked for once at the start, it is there when the first song needs it.
(function() {
  var url = "https://play.itunes.apple.com/WebObjects/MZPlay.woa/wa/widevineCert", real = window.fetch, kept = null;
  window.__cantoCertificate = function() {
    if (!kept) kept = real.call(window, url).then(function(r) { if (!r.ok) throw 0; return r.arrayBuffer(); }).catch(function() { kept = null; return null; });
    return kept;
  };
  window.__cantoFetch = function(url, range) { return real.call(window, url, { headers: { Range: range } }); };
  window.fetch = function(what, how) {
    var args = arguments, address = String(what && what.url || what), range = how && how.headers && how.headers.get && how.headers.get("Range");
    if (range) return window.__cantoPiece(address, range).then(function(bytes) { return new Response(bytes.slice(0), { status: 206 }); });
    if (!kept || address.split("?")[0] !== url) return real.apply(window, args);
    return kept.then(function(bytes) { return bytes ? new Response(bytes.slice(0), { status: 200 }) : real.apply(window, args); });
  };
})();
// The pieces of a song that have arrived. At every jump MusicKit asks for the first and then for the wanted one
// again; from here both come at once. Still protected, in memory only, and never more than a few songs.
window.__CANTO_FILES = []; window.__CANTO_FILE = "";
window.__cantoPiece = function(url, range) {
  var files = window.__CANTO_FILES, name = url.split("?")[0], file = files.filter(function(f) { return f.name === name; })[0];
  if (file) files.splice(files.indexOf(file), 1); else file = { name: name, size: 0, pieces: {} };
  files.push(file);
  if (!file.pieces[range]) {
    file.pieces[range] = window.__cantoFetch(url, range).then(function(r) { if (!r.ok) throw new Error("piece " + r.status); return r.arrayBuffer(); });
    file.pieces[range].then(function(bytes) {
      file.size += bytes.byteLength;
      for (var i = 0, sum = files.reduce(function(n, f) { return n + f.size; }, 0); i < files.length - 1 && sum > 2e7; )
        if (files[i].name === window.__CANTO_FILE) i++; else sum -= files.splice(i, 1)[0].size;
    }, function() { delete file.pieces[range]; });
  }
  return file.pieces[range];
};
// The rest of the playing song, one piece after the other
window.__cantoFill = async function() {
  var p = window.__cantoPlayback(), b = p && p._currentPlayer && p._currentPlayer._buffer, list = b && b.segments;
  var name = list && list.length && list[0].range && list[0].url ? list[0].url.split("?")[0] : "";
  if (!name || name === window.__CANTO_FILE) return;
  window.__CANTO_FILE = name;
  for (var i = 0; i < list.length && window.__CANTO_FILE === name; i++) try { await window.__cantoPiece(list[i].url, list[i].range); } catch (_) { await new Promise(function(r) { setTimeout(r, 2000); }); }
};
// Permission to play a prepared song, which otherwise takes most of the time after a click. MusicKit does the
// same shortly before the end of a song. Only while music plays here already: it must not stop another device.
window.__cantoKeys = function(item, text) {
  var mk = window.__CANTO_MK, p = window.__cantoPlayback(), ext = p && p._currentPlayer && p._currentPlayer.extension, session = ext && ext.session;
  if (!mk || !mk.isPlaying || !session || !session.loadKeys) return;
  var keys = item.__cantoKeys || (text.match(/#EXT-X-KEY:[^\\n]*/g) || []).map(function(line) {
    return { keyFormat: (/KEYFORMAT="(.*?)"/.exec(line) || [])[1] || "", dataUri: (/URI="(.*?)"/.exec(line) || [])[1] || "" };
  }).filter(function(k) { return k.dataUri; });
  if (!keys.length) return;
  item.__cantoKeys = keys;
  if (keys.some(function(k) { return session.mediaKeySessions && session.mediaKeySessions[k.dataUri]; })) return;
  session.loadKeys(keys, item).catch(function() {});
  setTimeout(function() { // not played after all
    var now = mk.nowPlayingItem, q = mk.queue, next = q && q.items && q.items[q.position + 1];
    if ((now && now.id === item.id) || (next && next.id === item.id)) return;
    session.clearSessions(keys).catch(function() {});
  }, 240000);
};
// The list of pieces of a prepared song and the two it begins with
window.__cantoWarm = async function(item) {
  var found = (item && item.assets || []).filter(function(a) { return String(a.flavor).indexOf("28:") === 0; })[0];
  if (!found || !found.URL) return;
  try {
    var text = await (await fetch(found.URL)).text(), head = /#EXT-X-MAP:URI="([^"]*)",BYTERANGE="([0-9]+)@([0-9]+)"/.exec(text), first = /#EXT-X-BYTERANGE:([0-9]+)@([0-9]+)/.exec(text);
    window.__cantoKeys(item, text);
    if (!head || !first) return;
    var file = found.URL.replace(found.URL.split("/").pop(), head[1]);
    [[head[2], head[3]], [first[1], first[2]]].forEach(function(r) { window.__cantoPiece(file, "bytes=" + Number(r[1]) + "-" + (Number(r[1]) + Number(r[0]) - 1)).catch(function() {}); });
  } catch (_) {}
};
window.__cantoItem = function(s) {
  // With the facts Canto already has, MusicKit does not ask for them first
  if (!s || !s.id || String(s.id).indexOf("i.") === 0 || !s.title) return null;
  if (window.__CANTO_PREP[s.id]) return window.__CANTO_PREP[s.id];
  return new MusicKit.MediaItem({ id: String(s.id), type: "songs", attributes: {
    name: s.title, artistName: s.artist || "", albumName: s.album || "", durationInMillis: s.ms || 0,
    contentRating: s.explicit ? "explicit" : undefined, playParams: { id: String(s.id), kind: "song" },
    artwork: { url: s.art || "", width: 600, height: 600 } } });
};
window.__cantoOptions = function(s) {
  var item = window.__cantoItem(s);
  return item ? { items: [item] } : String(s.id).indexOf("i.") === 0 ? { librarySong: s.id } : { song: s.id };
};
window.__cantoPlayback = function() { var mk = window.__CANTO_MK, s = mk && mk._services; return s && s.mediaItemPlayback; };
// Keys and the first seconds of a song that will probably be played next
window.__cantoPrepare = async function(s) {
  var known = window.__CANTO_PREP, p = window.__cantoPlayback(), item = window.__cantoItem(s);
  if (!p || !p.prepareToPlay || !item || known[s.id]) return;
  if (window.__CANTO_PREPARING) { window.__CANTO_PREP_NEXT = s; return; }
  window.__CANTO_PREPARING = true;
  try {
    await p.prepareToPlay(item);
    window.__cantoWarm(item);
    var ids = Object.keys(known);
    if (ids.length > 12) delete known[ids[0]];
    known[s.id] = item;
    setTimeout(function() { delete known[s.id]; }, 240000); // the addresses in it do not live forever
  } catch (_) { window.__CANTO_REFUSED[s.id] = Date.now(); }
  window.__CANTO_PREPARING = false;
  var waiting = window.__CANTO_PREP_NEXT;
  window.__CANTO_PREP_NEXT = null;
  if (waiting) window.__cantoPrepare(waiting);
};
// Skipping twice or going back: these are ready too, once the playing song has what it needs
window.__CANTO_NEAR = []; window.__CANTO_REFUSED = {};
setInterval(function() {
  var mk = window.__CANTO_MK;
  if (!mk || !mk.isPlaying || mk.currentPlaybackTime < 2) return;
  window.__cantoFill();
  // A song that was played gives its permission back; going back to it wants one again
  window.__CANTO_NEAR.forEach(function(n) { var item = window.__CANTO_PREP[n.id]; if (item && item.__cantoKeys) window.__cantoKeys(item); });
  var s = window.__CANTO_PREPARING ? null : window.__CANTO_NEAR.filter(function(n) { return n && n.id && !window.__CANTO_PREP[n.id] && !(Date.now() - window.__CANTO_REFUSED[n.id] < 300000); })[0];
  if (s) window.__cantoPrepare(s);
}, 1000);
// The song that was open when Canto was closed: ready, but silent
window.__cantoRestore = async function(s, at) {
  var mk = window.__CANTO_MK;
  if (!mk || window.__CANTO_PLAY_SEQ || !window.__cantoItem(s)) return;
  try {
    await mk.setQueue({ items: [window.__cantoItem(s)], startTime: at || 0, startPlaying: false });
    var p = window.__cantoPlayback();
    if (p && p.prepareToPlay) { await p.prepareToPlay(mk.queue.items[0]); window.__cantoWarm(mk.queue.items[0]); }
    if (!window.__CANTO_PLAY_SEQ) window.__CANTO_RESTORED = { id: String(s.id), at: at || 0 };
  } catch (_) {}
};
// MusicKit mixes up two orders that overlap: the old song could go on under the new title. One at a time,
// and whatever was overtaken while it waited is dropped.
window.__cantoInTurn = function(job) {
  var run = (window.__CANTO_TURN || Promise.resolve()).then(job);
  window.__CANTO_TURN = Promise.race([run.catch(function() {}), new Promise(function(r) { setTimeout(r, 5000); })]);
  return run;
};
window.__cantoPlaySong = function(s, at) {
  var mk = window.__CANTO_MK; if (!mk || !s || !s.id) return;
  var wasRadio = window.__CANTO_RADIO, restored = window.__CANTO_RESTORED, mySeq = ++window.__CANTO_PLAY_SEQ;
  var mine = function() { return mySeq === window.__CANTO_PLAY_SEQ; };
  window.__CANTO_RADIO = false; window.__CANTO_RESTORED = null;
  window.__CANTO_ENDED = false; window.__CANTO_WAS_PLAYING = false;
  window.__CANTO_NEXT = null; window.__CANTO_ADV = ""; window.__CANTO_ERR = "";
  window.__CANTO_WANT = true; window.__CANTO_ORDER = Date.now();
  window.__CANTO_SEEK = at > 0 ? { to: at, at: Date.now() } : null;
  var live = function() { window.__CANTO_HAS_QUEUE = true; window.__CANTO_LIVE_SEQ = mySeq; };
  return window.__cantoInTurn(async function() {
  if (!mine()) return;
  try {
    var q = mk.queue, following = q && q.items && q.items[q.position + 1];
    if (restored && restored.id === String(s.id) && Math.abs(restored.at - (at || 0)) < 1.5) { window.__CANTO_WAY = "restored"; live(); await mk.play(); return; }
    // A prepared song joins the queue and is skipped to: a new queue would ask for its permission again
    if (!wasRadio && !(at > 0) && window.__CANTO_HAS_QUEUE && mk.queue.items.length < 60 && [0, 4, 5, 10].indexOf(mk.playbackState) < 0 && window.__CANTO_PREP[s.id] && !(following && following.id === String(s.id))) {
      await mk.playNext({ items: [window.__CANTO_PREP[s.id]] }, true);
      if (!mine()) return;
      following = mk.queue.items[mk.queue.position + 1];
    }
    if (!wasRadio && !(at > 0) && following && following.id === String(s.id) && following.isPreparedToPlay) {
      window.__CANTO_WAY = "prepared";
      await mk.skipToNextItem();
      if (!mine()) return;
      live();
      if (!mk.isPlaying) await mk.play();
      return;
    }
  } catch (_) { if (!mine()) return; }
  // What Canto knows, then what the catalog says, then the same song under another id
  window.__CANTO_WAY = "queue";
  var ways = [window.__cantoOptions(s)], isLib = String(s.id).indexOf("i.") === 0;
  if (ways[0].items) ways.push({ song: s.id });
  for (var n = 0; n < ways.length; n++) {
    try {
      await window.__cantoSafeStop(mk);
      if (!mine()) return;
      var o = ways[n]; o.startPlaying = true;
      if (at > 0) o.startTime = at;
      await mk.setQueue(o);
      if (!mine()) return;
      live();
      var st = Number(mk.playbackState || 0);
      if (!mk.isPlaying && (st === 0 || st === 3 || st === 4 || st === 5 || st === 10)) await mk.play();
      var first = mk.queue.items[0], now = mk.nowPlayingItem;
      if (mine() && first && now && now.id !== first.id) throw new Error("another song is playing");
      return;
    } catch (e) {
      if (!mine()) return;
      delete window.__CANTO_PREP[s.id];
      var msg = (e && e.message) ? String(e.message) : String(e), code = (e && (e.errorCode || e.reason || e.name)) || "";
      if (n === ways.length - 1 && !isLib && !window.__CANTO_TRIED_EQ && /CONTENT_EQUIVALENT|CONTENT_UNAVAILABLE/.test(code + msg)) {
        try {
          window.__CANTO_TRIED_EQ = true;
          var res = await mk.api.music("/v1/catalog/" + window.__CANTO_SF + "/songs", { "filter[equivalents]": s.id });
          var eq = res && res.data && res.data.data && res.data.data[0];
          if (eq && eq.id && eq.id !== String(s.id)) ways.push({ song: eq.id });
        } catch (_) {}
      }
      if (code === "CONTENT_RESTRICTED" || n >= ways.length - 1) { window.__CANTO_TRIED_EQ = false; window.__CANTO_WANT = false; window.__CANTO_ERR = code + ": " + msg; return; }
      await new Promise(function(r) { setTimeout(r, 200); });
    }
  }
  });
};
// MusicKit holds every jump back for 250 ms, in case another one follows. The jump itself takes 20.
window.__cantoSeek = function(mk, to) {
  var p = window.__cantoPlayback() && window.__cantoPlayback()._currentPlayer;
  if (p && p._buffer && p._buffer.seek && !p.__cantoQuick) {
    p.__cantoQuick = true;
    var slow = p.seekToTime;
    p.seekToTime = async function(at) {
      var b = this._buffer;
      if (!b || !b.seek) return slow.apply(this, arguments);
      if (await b.seek(at) && this.isSeamlessAudioTransitionsEnabled) this.onTimeUpdate();
    };
  }
  return mk.seekToTime(to);
};
// What follows in the queue of Canto. Waits until the playing song has what it needs.
window.__cantoSetNext = function(s) {
  clearTimeout(window.__CANTO_NEXT_TIMER);
  var mk = window.__CANTO_MK, seq = window.__CANTO_PLAY_SEQ;
  if (!mk || !seq) return;
  var apply = async function() {
    if (seq !== window.__CANTO_PLAY_SEQ || window.__CANTO_RADIO) return;
    if (window.__CANTO_LIVE_SEQ !== seq || !mk.isPlaying || mk.currentPlaybackTime < 1) { window.__CANTO_NEXT_TIMER = setTimeout(apply, 700); return; }
    if (s && !window.__CANTO_PREP[s.id]) await window.__cantoPrepare(s); // with its permission, so a skip is instant
    if (seq !== window.__CANTO_PLAY_SEQ) return;
    var q = mk.queue, there = q.items[q.position + 1], item = s && window.__cantoItem(s);
    if (there && item && there.id === item.id) { window.__CANTO_NEXT = item.id; return; }
    window.__CANTO_NEXT = null;
    try {
      if (item) await window.__cantoInTurn(async function() {
        if (seq !== window.__CANTO_PLAY_SEQ) return;
        await mk.playNext({ items: [item] }, true);
        if (seq === window.__CANTO_PLAY_SEQ) window.__CANTO_NEXT = item.id;
      });
      else if (there) q.splice(q.position + 1, q.items.length);
    } catch (_) {}
  };
  window.__CANTO_NEXT_TIMER = setTimeout(apply, 900);
};
// Position inside the song. After a seamless change the clock of the element simply runs on.
window.__cantoPosition = function(mk) {
  var pos = Number(mk.currentPlaybackTime || 0), el = window.__CANTO_EL, off = 0;
  try { off = Number(window.__cantoPlayback()._currentPlayer._buffer.currentTimestampOffset) || 0; } catch (_) {}
  if (el && Math.abs(el.currentTime - off - pos) < 1.5) pos = Math.max(0, el.currentTime - off);
  return pos;
};
window.__cantoWatch = function(mk) {
  window.__cantoCertificate();
  mk.addEventListener("nowPlayingItemDidChange", function(ev) {
    var id = ev && ev.item && ev.item.id;
    if (!id || window.__CANTO_RADIO || window.__CANTO_NEXT !== id) return;
    window.__CANTO_NEXT = null; window.__CANTO_SEEK = null; window.__CANTO_ENDED = false;
    window.__CANTO_ADV = id;
  });
  mk.addEventListener("playbackStateDidChange", function(ev) {
    var st = ev ? ev.state : -1;
    if (st === 2) window.__CANTO_WAS_PLAYING = true;
    if ((st === 5 || st === 10) && window.__CANTO_WAS_PLAYING) window.__cantoOver();
  });
};
// The end of a song. With another one queued MusicKit goes on by itself; only if it does not, Canto does.
window.__cantoOver = function() {
  window.__CANTO_WAS_PLAYING = false;
  var seq = window.__CANTO_PLAY_SEQ, next = window.__CANTO_NEXT;
  if (!next) { window.__CANTO_ENDED = true; window.__CANTO_WANT = false; return; }
  setTimeout(function() { if (seq === window.__CANTO_PLAY_SEQ && window.__CANTO_NEXT === next) { window.__CANTO_NEXT = null; window.__CANTO_ENDED = true; } }, 3000);
};
'

    signal playbackStateReported(bool playing, real posMs, real durMs, bool audible)
    signal advanced(string id) // MusicKit went on to the next song by itself
    property var nextSong: null
    property var restoredSong: null // {song, at}
    onNextSongChanged: if (webLoader.item) webLoader.item.applyNext()
    property var nearSongs: [] // the one after the next, and the one before
    onNearSongsChanged: if (webLoader.item) webLoader.item.applyNear()
    function prepare(song) { if (webLoader.item) webLoader.item.prepare(song) }
    signal trackEnded()
    signal radioItem(string id, string title, string artist, string artwork)
    signal playbackError(string message)

    onCommandJsonChanged: {
        if (!appleSignedIn || !webLoader.item) return
        try {
            var cmd = JSON.parse(commandJson)
            if (cmd.action === "playStation") nowPlayingId = ""
            if (!cmd.seq || cmd.seq === lastSeq) return
            lastSeq = cmd.seq
            webLoader.item.executeCommand(cmd)
        } catch (e) {}
    }

    // When the page dies (memory ran out, a driver crashed) a new one goes on where the old one was
    property var order: null // what started the music last
    property real place: 0 // ms
    property bool sounding: false
    property bool gone: false
    property bool reloading: false
    function revive() {
        gone = !!order
        born = Date.now()
        reloading = true
        Qt.callLater(function() {
            hiddenPlayer.reloading = false
            if (hiddenPlayer.gone && hiddenPlayer.sounding && webLoader.item) webLoader.item.executeCommand({ action: "play" })
        })
    }

    // A page that has been open for hours gets slow. It is made new while nobody listens, with the song ready.
    property double born: Date.now()
    property double quietSince: Date.now()
    onSoundingChanged: quietSince = Date.now()
    Timer {
        interval: 60000; repeat: true
        running: hiddenPlayer.appleSignedIn && !hiddenPlayer.sounding
        onTriggered: if (hiddenPlayer.order && Date.now() - hiddenPlayer.born > 7200000 && Date.now() - hiddenPlayer.quietSince > 300000) hiddenPlayer.revive()
    }

    Loader {
        id: webLoader
        active: !hiddenPlayer.reloading && hiddenPlayer.appleSignedIn && hiddenPlayer.devToken.length > 20 && hiddenPlayer.userToken.length > 20
        sourceComponent: Item {
            width: 1
            height: 1
            property bool mkReady: false
            onMkReadyChanged: if (mkReady) { audioWeb.runJavaScript(hiddenPlayer.eqScript); applyEq() }
            function applyEq() {
                if (!mkReady) return
                var gains = (hiddenPlayer.eq.bands || []).map(function(b) { return b.gainDb })
                audioWeb.runJavaScript("window.__cantoEq(" + JSON.stringify({ on: !!hiddenPlayer.eq.enabled, gains: gains }) + ")")
            }
            function probe(js, done) { audioWeb.runJavaScript(js, done) }
            property var pendingCmd: null

            WebPage {
                id: audioWeb
                anchors.fill: parent
                storage: "canto-musickit-audio"
                onLost: hiddenPlayer.revive()
                userAgent: "Mozilla/5.0 (" + (Qt.platform.os === "windows" ? "Windows NT 10.0; Win64; x64" : "X11; Linux x86_64") + ") AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36"

                Component.onCompleted: {
                    var dt = JSON.stringify(hiddenPlayer.devToken)
                    var ut = JSON.stringify(hiddenPlayer.userToken)
                    var sf = JSON.stringify(hiddenPlayer.storefront || "tr")
                    var html = "<!doctype html><html><head><meta charset='utf-8'>" +
                        "<script>" +
                        "window.__CANTO_DEV=" + dt + ";" +
                        "window.__CANTO_MUT=" + ut + ";" +
                        "window.__CANTO_SF=" + sf + ";" +
                        "window.__CANTO_READY=false;" +
                        "window.__CANTO_ENDED=false;" +
                        "window.__CANTO_LAST=0;" +
                        "window.__CANTO_ERR='';" +
                        "window.__CANTO_PLAY_SEQ=0;" +
                        "window.__CANTO_LIVE_SEQ=0;" +
                        "window.__CANTO_WAS_PLAYING=false;" +
                        "window.__CANTO_HAS_QUEUE=false;" +
                        // MusicKit only learns the account country from authorize(); without it it assumes
                        // "us" and rejects every song with CONTENT_EQUIVALENT. Seed it before it loads.
                        "try {" +
                        "  var team = JSON.parse(atob(window.__CANTO_DEV.split('.')[1].replace(/-/g,'+').replace(/_/g,'/'))).iss;" +
                        "  localStorage.setItem(('music.' + team + '.itua').toLowerCase(), window.__CANTO_SF);" +
                        // Same gap for explicit songs: unanswered, MusicKit guesses "restricted" from the country
                        // (tr is on its list) and drops them. A real account restriction is still enforced by Apple.
                        "  localStorage.setItem(('music.' + team + '.itre').toLowerCase(), '0');" +
                        "  document.cookie = 'itua=' + window.__CANTO_SF + '; path=/';" +
                        "} catch(e) {}" +
                        // MusicKit reports whole seconds; lyrics need the media element's own clock
                        "window.__CANTO_EL = null;" +
                        "(function() { var p = HTMLMediaElement.prototype, play = p.play;" +
                        "  p.play = function() { window.__CANTO_EL = this; if (window.__cantoEq) window.__cantoEq(); return play.apply(this, arguments); }; })();" +
                        "window.__cantoSafeStop = async function(mk) {" +
                        "  try {" +
                        "    if (window.__CANTO_HAS_QUEUE && mk && (mk.isPlaying || mk.playbackState === 2 || mk.playbackState === 3)) {" +
                        "      await mk.stop();" +
                        "    }" +
                        "  } catch(_) {}" +
                        "};" +
                        hiddenPlayer.engineScript +
                        "window.__cantoPlayStation = async function(stationId) {" +
                        "  var mk = window.__CANTO_MK; if(!mk || !stationId) return;" +
                        "  window.__CANTO_RADIO = true; window.__CANTO_NEXT = null; window.__CANTO_ADV = ''; window.__CANTO_SEEK = null; window.__CANTO_WANT = true; window.__CANTO_ORDER = Date.now(); window.__CANTO_RESTORED = null;" +
                        "  var mySeq = ++window.__CANTO_PLAY_SEQ;" +
                        "  window.__CANTO_ENDED = false;" +
                        "  window.__CANTO_WAS_PLAYING = false;" +
                        "  try {" +
                        "    await window.__cantoInTurn(async function() {" +
                        "    if (mySeq !== window.__CANTO_PLAY_SEQ) return;" +
                        "    await window.__cantoSafeStop(mk);" +
                        "    await mk.setQueue({ station: stationId, startPlaying: true });" +
                        "    if (mySeq !== window.__CANTO_PLAY_SEQ) return;" +
                        "    window.__CANTO_HAS_QUEUE = true;" +
                        "    window.__CANTO_LIVE_SEQ = mySeq;" +
                        "    var st = Number(mk.playbackState || 0);" +
                        "    if (!mk.isPlaying && (st === 0 || st === 3 || st === 4)) { await mk.play(); }" +
                        "    });" +
                        "  } catch(e) {" +
                        "    if (mySeq === window.__CANTO_PLAY_SEQ) window.__CANTO_ERR = String(e && e.message || e);" +
                        "  }" +
                        "};" +
                        "window.__cantoReport = function(){ try { " +
                        "  var err = window.__CANTO_ERR || ''; if (err) window.__CANTO_ERR = '';" +
                        "  if(!window.__CANTO_READY || !window.__CANTO_MK) return err ? JSON.stringify({ ready: false, err: err }) : '';" +
                        "  var mk = window.__CANTO_MK;" +
                        "  var pos = window.__cantoPosition(mk), el = window.__CANTO_EL;" +
                        // MusicKit keeps reporting the old position until the seek lands (when paused: until play)
                        "  var sk = window.__CANTO_SEEK;" +
                        "  if (sk && Math.abs(pos - sk.to) > 2 && (!mk.isPlaying || Date.now() - sk.at < 5000)) pos = sk.to;" +
                        "  else window.__CANTO_SEEK = null;" +
                        "  var dur = Number(mk.currentPlaybackDuration || 0);" +
                        // While it loads it is still "playing" for the user, but nothing can be heard yet
                        "  var st = Number(mk.playbackState || 0), playing = !!mk.isPlaying || (window.__CANTO_WANT && st !== 3 && st !== 5 && st !== 10 && Date.now() - (window.__CANTO_ORDER || 0) < 15000);" +
                        "  var now = el ? el.currentTime : 0;" +
                        "  var audible = !!mk.isPlaying && !!el && !el.paused && !el.seeking && el.readyState > 2 && !window.__CANTO_SEEK && now !== window.__CANTO_LAST;" +
                        "  window.__CANTO_LAST = now;" +
                        // Until the new song is queued, MusicKit still reports the position of the old one
                        "  if (window.__CANTO_LIVE_SEQ !== window.__CANTO_PLAY_SEQ) return err ? JSON.stringify({ ready: true, loading: true, err: err }) : '';" +
                        "  var ended = !!window.__CANTO_ENDED;" +
                        "  if (!ended && !window.__CANTO_NEXT && window.__CANTO_WAS_PLAYING && !playing && dur > 5 && pos >= dur - 0.6) {" +
                        "    ended = true; window.__CANTO_WAS_PLAYING = false;" +
                        "  }" +
                        "  if (ended) window.__CANTO_ENDED = false;" +
                        "  var adv = window.__CANTO_ADV; window.__CANTO_ADV = '';" +
                        "  return JSON.stringify({ ready: true, playing: playing, audible: audible, adv: adv, pos: Math.round(pos*1000), dur: Math.round(dur*1000), ended: ended, err: err, id: String((mk.nowPlayingItem && mk.nowPlayingItem.id) || '')," +
                        "    item: window.__CANTO_RADIO && mk.nowPlayingItem ? { title: mk.nowPlayingItem.title || (mk.nowPlayingItem.attributes || {}).name || '', artist: mk.nowPlayingItem.artistName || ''," +
                        "      art: String(((mk.nowPlayingItem.attributes || {}).artwork || {}).url || '').replace('{w}', '600').replace('{h}', '600').replace('{f}', 'jpg').replace('{c}', 'bb') } : null });" +
                        "} catch(e){ return ''; } };" +
                        "document.addEventListener('musickitloaded', async function() {" +
                        "  try {" +
                        "    var mk = await MusicKit.configure({" +
                        "      developerToken: window.__CANTO_DEV," +
                        "      storefrontId: window.__CANTO_SF," +
                        "      suppressErrorDialog: true," +
                        "      bitrate: MusicKit.PlaybackBitrate ? MusicKit.PlaybackBitrate.HIGH : 256," +
                        "      app: { name: 'Canto', build: '0.5.0' }" +
                        "    });" +
                        "    try { mk.storefrontId = window.__CANTO_SF; } catch(e) {}" +
                        // Must come before the token: applying it reads this flag
                        "    try { mk.restrictedEnabled = false; } catch(e) {}" +
                        "    try { mk.musicUserToken = window.__CANTO_MUT; } catch(e) {}" +
                        "    if (mk.api && mk.api.musicUserToken !== undefined) mk.api.musicUserToken = window.__CANTO_MUT;" +
                        "    window.__cantoWatch(mk);" +
                        "    window.__CANTO_MK = mk;" +
                        "    window.__CANTO_READY = true;" +
                        "  } catch(e) { window.__CANTO_ERR = String(e && e.message || e); }" +
                        "});" +
                        "</script>" +
                        "<script src='https://js-cdn.music.apple.com/musickit/v3/musickit.js' async></script>" +
                        "</head><body></body></html>"
                    audioWeb.loadHtml(html, "https://music.apple.com/")
                }
            }

            function applyVolume() {
                if (!mkReady) return
                audioWeb.runJavaScript("(function(){ var mk = window.__CANTO_MK; if(mk) mk.volume = " + Number(hiddenPlayer.volume) + "; })();")
            }

            function executeCommand(cmd) {
                if (hiddenPlayer.gone && cmd.action === "seek") { hiddenPlayer.place = cmd.seconds * 1000; return }
                if (hiddenPlayer.gone && cmd.action === "play") cmd = Object.assign({}, hiddenPlayer.order, { at: hiddenPlayer.place / 1000 })
                if (cmd.action === "playSong" || cmd.action === "playStation") { hiddenPlayer.order = cmd; hiddenPlayer.gone = false }
                if (!mkReady) {
                    pendingCmd = cmd
                    return
                }
                var js = ""
                if (cmd.action === "playSong" && cmd.id) {
                    js = "window.__cantoPlaySong(" + JSON.stringify(cmd.song || { id: String(cmd.id) }) + "," + Number(cmd.at || 0) + ");"
                } else if (cmd.action === "playStation" && cmd.id) {
                    js = "window.__cantoPlayStation(" + JSON.stringify(String(cmd.id)) + ");"
                } else if (cmd.action === "play") {
                    js = "(function(){ var mk = window.__CANTO_MK; window.__CANTO_WANT = true; if(mk && window.__CANTO_HAS_QUEUE && !mk.isPlaying) mk.play().catch(function(e){ window.__CANTO_ERR = String(e); }); })();"
                } else if (cmd.action === "pause") {
                    js = "(function(){ var mk = window.__CANTO_MK; window.__CANTO_WANT = false; if(mk && (mk.isPlaying || mk.playbackState === 1 || mk.playbackState === 8 || mk.playbackState === 9)) mk.pause(); })();"
                } else if (cmd.action === "seek") {
                    js = "(function(){ var mk = window.__CANTO_MK; if(mk && window.__CANTO_HAS_QUEUE) { window.__CANTO_SEEK = { to: " + Number(cmd.seconds || 0) + ", at: Date.now() }; window.__cantoSeek(mk, " + Number(cmd.seconds || 0) + "); } })();"
                }
                if (js.length > 0) audioWeb.runJavaScript(js)
            }

            function applyNext() {
                if (mkReady) audioWeb.runJavaScript("window.__cantoSetNext(" + JSON.stringify(hiddenPlayer.nextSong || null) + ")")
            }
            function applyNear() {
                if (mkReady) audioWeb.runJavaScript("window.__CANTO_NEAR = " + JSON.stringify(hiddenPlayer.nearSongs))
            }
            function prepare(song) {
                if (mkReady) audioWeb.runJavaScript("window.__cantoPrepare(" + JSON.stringify(song) + ")")
            }

            // 120ms poll interval for tight word-by-word synced Apple Music lyrics!
            Timer {
                interval: 120
                running: hiddenPlayer.appleSignedIn
                repeat: true
                onTriggered: {
                    audioWeb.runJavaScript("window.__cantoReport ? window.__cantoReport() : ''",
                        function(res) {
                            if (res && res.length > 2) {
                                try {
                                    var st = JSON.parse(res)
                                    if (st.err && st.err.length > 0) {
                                        hiddenPlayer.playbackError(st.err)
                                    }
                                    if (st.ready && !mkReady) {
                                        mkReady = true
                                        applyVolume()
                                        if (pendingCmd) {
                                            var c = pendingCmd
                                            pendingCmd = null
                                            executeCommand(c)
                                        } else if (hiddenPlayer.gone && hiddenPlayer.order.song) {
                                            audioWeb.runJavaScript("window.__cantoRestore(" + JSON.stringify(hiddenPlayer.order.song) + "," + hiddenPlayer.place / 1000 + ")")
                                        } else if (hiddenPlayer.restoredSong) {
                                            audioWeb.runJavaScript("window.__cantoRestore(" + JSON.stringify(hiddenPlayer.restoredSong.song) + "," + Number(hiddenPlayer.restoredSong.at) + ")")
                                        }
                                        applyNext()
                                        applyNear()
                                    }
                                    if (st.ready && !st.loading && !hiddenPlayer.gone) {
                                        var moved = hiddenPlayer.nowPlayingId !== (st.id || "")
                                        hiddenPlayer.nowPlayingId = st.id || ""
                                        if (st.item && moved && st.item.title) hiddenPlayer.radioItem(st.id, st.item.title, st.item.artist, st.item.art)
                                        hiddenPlayer.place = st.pos || 0
                                        hiddenPlayer.sounding = !!st.playing
                                        if (st.adv && hiddenPlayer.nextSong) hiddenPlayer.order = { action: "playSong", id: String(hiddenPlayer.nextSong.id), song: hiddenPlayer.nextSong }
                                        if (st.adv) hiddenPlayer.advanced(st.adv)
                                        hiddenPlayer.playbackStateReported(!!st.playing, st.pos || 0, st.dur || 0, !!st.audible)
                                        if (st.ended) hiddenPlayer.trackEnded()
                                    }
                                } catch(e) {}
                            }
                        }
                    )
                }
            }
        }
    }
}
