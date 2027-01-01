import QtQuick
import QtWebEngine

// A web page inside Canto: Apple's player (never seen) and Apple's sign-in. The rest of the interface only
// knows what is declared here; on Windows the same names are served by the web engine of the system.
Item {
    id: page
    property url url: ""
    property bool dark: false
    property color backgroundColor: "transparent"
    property string userAgent: ""
    property string storage: "" // name of what is kept between starts; empty keeps nothing
    property string languages: ""
    property var scripts: [] // [{ name, source, everyFrame }], run before anything of the page
    readonly property url address: web.url
    signal message(string text) // console.log of the page
    signal windowRequested(url target)
    signal closeRequested()
    signal lost() // the process behind the page died; only a new WebPage goes on

    function runJavaScript(code, done) { if (done) web.runJavaScript(code, done); else web.runJavaScript(code) }
    function loadHtml(html, base) { web.loadHtml(html, base) }
    function open(target) { web.url = target }

    WebEngineProfile { id: kept; storageName: page.storage || "none"; offTheRecord: !page.storage; persistentCookiesPolicy: page.storage ? WebEngineProfile.ForcePersistentCookies : WebEngineProfile.NoPersistentCookies }
    WebEngineView {
        id: web
        anchors.fill: parent
        profile: kept
        backgroundColor: page.backgroundColor
        settings.forceDarkMode: page.dark
        onJavaScriptConsoleMessage: function(level, text) { page.message(text) }
        onNewWindowRequested: function(request) { page.windowRequested(request.requestedUrl) }
        onWindowCloseRequested: page.closeRequested()
        onRenderProcessTerminated: page.lost()
        Component.onCompleted: {
            if (page.userAgent) kept.httpUserAgent = page.userAgent
            if (page.languages) kept.httpAcceptLanguage = page.languages
            userScripts.collection = page.scripts.map(function(s) {
                return { name: s.name, sourceCode: s.source, runsOnSubFrames: !!s.everyFrame, injectionPoint: WebEngineScript.DocumentCreation, worldId: WebEngineScript.MainWorld }
            })
            if (page.url.toString()) url = page.url
        }
    }
}
