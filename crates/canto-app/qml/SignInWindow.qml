import QtQuick
import QtQuick.Effects
import QtQuick.Window
import QtWebEngine

// Apple's own sign-in page. Canto sees neither the address nor the password typed here, only the
// token Apple hands to the page that opened it.
Window {
    id: signIn
    property url page: ""
    signal authorized(string userToken)
    width: 480
    height: 680
    // A plain dialog of the main window: one size, and nothing but a close button
    minimumWidth: width; maximumWidth: width
    minimumHeight: height; maximumHeight: height
    flags: Qt.Dialog | Qt.FramelessWindowHint // the desktop would add its own minimize button
    modality: Qt.ApplicationModal
    property string address: ""
    property bool secure: false
    title: qsTr("Sign in with Apple")
    color: "transparent"
    Shortcut { sequence: "Escape"; onActivated: signIn.close() }

    Item { id: shape; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: 12 } }
    Item {
        id: body
        anchors.fill: parent
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect { maskEnabled: true; maskSource: shape; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
    Rectangle { anchors.fill: parent; color: Theme.bgCanvas }

    // Where this page really comes from, as a browser would show it
    Rectangle {
        id: bar
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 44
        MouseArea { anchors.fill: parent; onPressed: signIn.startSystemMove() }
        IconButton { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } width: 28; height: 28; icon: "close"; iconSize: 12; iconColor: Theme.textSecondary; label: qsTr("Close"); onClicked: signIn.close() }
        color: Theme.dark ? "#2A2A2C" : "#F5F5F7"
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline }
        Row {
            anchors.centerIn: parent
            spacing: 7
            SfIcon { anchors.verticalCenter: parent.verticalCenter; visible: signIn.secure; width: 13; height: 13; name: "lock"; color: Theme.textSecondary }
            Text { anchors.verticalCenter: parent.verticalCenter; text: signIn.address || qsTr("Connecting to Apple…"); font.family: Theme.fontFamily; font.pixelSize: 13; color: Theme.textPrimary }
        }
    }

    Loader {
        anchors { left: parent.left; right: parent.right; top: bar.bottom; bottom: parent.bottom }
        active: signIn.visible && signIn.page.toString().length > 0
        sourceComponent: WebEngineView {
            id: web
            // Nothing is kept: the token is all Canto needs
            profile: WebEngineProfile { offTheRecord: true; httpAcceptLanguage: Qt.locale().name.replace("_", "-") + ",en;q=0.8" }
            onUrlChanged: { var m = /^(https?):\/\/([^\/]+)/.exec(url.toString()); signIn.address = m ? m[2] : ""; signIn.secure = !!m && m[1] === "https" }
            url: signIn.page
            backgroundColor: Theme.dark ? "#121212" : "#FFFFFF"
            // Apple has no dark version of this page, so the engine makes one where everything else is dark
            settings.forceDarkMode: Theme.dark
            userScripts.collection: [
                // Apple asks for passkeys first and waits for the answer. This engine never gives one, which
                // left the page without texts and the sign-in turning forever. Without them it asks for the password.
                { name: "no-passkeys", injectionPoint: WebEngineScript.DocumentCreation, worldId: WebEngineScript.MainWorld, runsOnSubFrames: true, sourceCode: "delete window.PublicKeyCredential;" },
                { name: "canto", injectionPoint: WebEngineScript.DocumentCreation, worldId: WebEngineScript.MainWorld, sourceCode: signIn.script }]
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
    }
    Rectangle { anchors.fill: parent; radius: 12; color: "transparent"; border.width: 1; border.color: Theme.hairlineStrong }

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
