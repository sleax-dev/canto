import QtQuick
import QtQuick.Window
import QtWebEngine

// Apple's own sign-in page. Canto sees neither the address nor the password typed here, only the
// token Apple hands to the page that opened it.
Window {
    id: signIn
    property url page: ""
    signal authorized(string userToken)
    width: 480
    height: 700
    minimumWidth: 400
    title: qsTr("Sign in with Apple")
    color: Theme.bgCanvas

    Loader {
        anchors.fill: parent
        active: signIn.visible && signIn.page.toString().length > 0
        sourceComponent: WebEngineView {
            id: web
            // Nothing is kept: the token is all Canto needs
            profile: WebEngineProfile { offTheRecord: true }
            url: signIn.page
            backgroundColor: Theme.bgCanvas
            // Apple draws this page light only; the engine turns it dark like the rest of Canto
            settings.forceDarkMode: Theme.dark
            userScripts.collection: [{ name: "canto", injectionPoint: WebEngineScript.DocumentCreation, worldId: WebEngineScript.MainWorld, sourceCode: signIn.script }]
            onJavaScriptConsoleMessage: function(level, message) {
                if (message.indexOf("canto-token:") === 0) { signIn.close(); signIn.authorized(message.substring(12)) }
                else if (message === "canto-closed") signIn.close()
            }
            onNewWindowRequested: function(request) {
                // Apple's own steps stay here; help pages and the like open in the browser
                if (/^https:\/\/([a-z0-9-]+\.)*apple\.com\//.test(request.requestedUrl)) request.openIn(web)
                else Qt.openUrlExternally(request.requestedUrl)
            }
            onWindowCloseRequested: signIn.close()
        }
    }
    Rectangle {
        id: waiting
        anchors.centerIn: parent
        visible: !signIn.page.toString().length
        width: 22; height: 22; radius: 11; color: Theme.bgSurface2
        SequentialAnimation on scale { running: waiting.visible; loops: Animation.Infinite; NumberAnimation { to: 1.3; duration: 600; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine } }
    }

    // Apple's page expects to have been opened by a web player and reports to its `opener`
    readonly property string script: '
(function() {
  if (location.hostname !== "authorize.music.apple.com" && location.hostname !== "music.apple.com") return;
  var sent = false;
  var info = JSON.stringify({ thirdPartyIconURL: "", thirdPartyName: "Canto", thirdPartyParameters: {}, thirdPartyToken: ' + JSON.stringify(signIn.devToken) + ' });
  function done(token) {
    if (sent || typeof token !== "string" || token.trim().length < 20) return false;
    sent = true;
    console.log("canto-token:" + token.trim());
    return true;
  }
  function decode(text) {
    try { var p = JSON.parse(atob(text)); return !!(p && p.musicUserToken) && done(p.musicUserToken); } catch (_) { return false; }
  }
  function look() {
    try {
      if (location.hash.length > 180 && decode(location.hash.slice(1))) return true;
      var kept = sessionStorage.getItem("ap");
      if (kept && decode(kept)) return true;
      var q = new URLSearchParams(location.search);
      if (!q.get("error") && q.get("musicUserToken")) return done(q.get("musicUserToken"));
    } catch (_) {}
    return false;
  }
  var opener = {
    authorize: done,
    decline: function() { console.log("canto-closed"); },
    close: function() { if (!look() && !sent) console.log("canto-closed"); },
    thirdPartyInfo: function() { return info; },
    postMessage: function(raw) {
      try {
        var m = typeof raw === "string" ? JSON.parse(raw) : raw, answer = true;
        if (m.method === "authorize" && Array.isArray(m.params)) done(m.params[0]);
        else if (m.method === "thirdPartyInfo") answer = info;
        else if (m.method === "close") opener.close();
        if (m.jsonrpc === "2.0" && m.id !== undefined) window.postMessage({ jsonrpc: "2.0", id: m.id, result: answer }, location.origin);
      } catch (_) {}
    }
  };
  if (!window.name) window.name = "apple-music-service-view";
  Object.defineProperty(window, "opener", { get: function() { return opener; }, configurable: true });
  Object.defineProperty(window, "close", { value: function() { opener.close(); }, configurable: true });
  addEventListener("hashchange", look);
  look();
  setInterval(look, 250);
})();'
    property string devToken: ""
}
