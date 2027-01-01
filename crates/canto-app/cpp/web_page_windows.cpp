#include "web_page_windows.h"

#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQuickWindow>

// Qt defines this for every compiler; Microsoft's header takes it for a sign of clang
#pragma push_macro("__has_attribute")
#undef __has_attribute
#include <WebView2EnvironmentOptions.h>
#pragma pop_macro("__has_attribute")
#include <shlwapi.h>

#include "canto_init.h"

using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;
using Microsoft::WRL::Make;

namespace {
const wchar_t *wide(const QString &s) { return reinterpret_cast<const wchar_t *>(s.utf16()); }

// Text the engine hands over and expects us to free
struct Text {
    LPWSTR p = nullptr;
    ~Text() { CoTaskMemFree(p); }
    QString string() const { return p ? QString::fromWCharArray(p) : QString(); }
};

HWND makeHost(HWND parent) {
    [[maybe_unused]] static const ATOM kind = [] {
        WNDCLASSW c = {};
        c.lpfnWndProc = DefWindowProcW;
        c.hInstance = GetModuleHandleW(nullptr);
        c.lpszClassName = L"CantoWebPage";
        return RegisterClassW(&c);
    }();
    return CreateWindowExW(0, L"CantoWebPage", L"", WS_CHILD | WS_VISIBLE | WS_CLIPCHILDREN, 0, 0, 1, 1, parent,
                           nullptr, GetModuleHandleW(nullptr), nullptr);
}
}

WebPage::WebPage(QQuickItem *parent) : QQuickItem(parent) {}

WebPage::~WebPage() {
    if (m_controller) m_controller->Close();
    if (m_host) DestroyWindow(m_host);
}

bool WebPage::available() {
    Text version;
    return SUCCEEDED(GetAvailableCoreWebView2BrowserVersionString(nullptr, &version.p)) && version.p;
}

void WebPage::componentComplete() {
    QQuickItem::componentComplete();
    start();
}

void WebPage::start() {
    auto options = Make<CoreWebView2EnvironmentOptions>();
    // A page nobody sees must keep its clock: it plays the music
    options->put_AdditionalBrowserArguments(
        L"--autoplay-policy=no-user-gesture-required --disable-background-timer-throttling "
        L"--disable-renderer-backgrounding --disable-backgrounding-occluded-windows "
        L"--disable-features=HardwareMediaKeyHandling,ThirdPartyStoragePartitioning,TrackingProtection3pcd,"
        L"CalculateNativeWinOcclusion,IntensiveWakeUpThrottling");
    const QString language = m_languages.section(QLatin1Char(','), 0, 0);
    if (!language.isEmpty()) options->put_Language(wide(language));
    // One folder for each set of options: two sets cannot share one
    const QString folder = QDir::toNativeSeparators(canto_data_folder() + QStringLiteral("/web/")
                                                    + (m_storage.isEmpty() ? QStringLiteral("private") : m_storage));
    QPointer<WebPage> self(this);
    const HRESULT asked = CreateCoreWebView2EnvironmentWithOptions(
        nullptr, wide(folder), options.Get(),
        Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>(
            [self](HRESULT failed, ICoreWebView2Environment *environment) -> HRESULT {
                if (!self) return S_OK;
                if (FAILED(failed) || !environment) {
                    qWarning("WebView2 did not start: 0x%08lx", failed);
                    return S_OK;
                }
                self->m_environment = environment;
                HWND parent = HWND_MESSAGE;
                if (self->isVisible() && self->window())
                    parent = self->m_host = makeHost(reinterpret_cast<HWND>(self->window()->winId()));
                auto done = Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>(
                    [self](HRESULT failed, ICoreWebView2Controller *controller) -> HRESULT {
                        if (!self && controller) controller->Close();
                        else if (self && controller) self->created(controller);
                        else qWarning("WebView2 made no page: 0x%08lx", failed);
                        return S_OK;
                    });
                ComPtr<ICoreWebView2Environment10> newer;
                ComPtr<ICoreWebView2ControllerOptions> wishes;
                if (SUCCEEDED(self->m_environment.As(&newer)) && SUCCEEDED(newer->CreateCoreWebView2ControllerOptions(&wishes))) {
                    wishes->put_IsInPrivateModeEnabled(self->m_storage.isEmpty());
                    return newer->CreateCoreWebView2ControllerWithOptions(parent, wishes.Get(), done.Get());
                }
                return environment->CreateCoreWebView2Controller(parent, done.Get());
            }).Get());
    if (FAILED(asked)) qWarning("WebView2 is missing: 0x%08lx", asked);
}

void WebPage::created(ICoreWebView2Controller *controller) {
    m_controller = controller;
    m_controller->get_CoreWebView2(&m_view);
    prepare();
    place();
    if (m_host) {
        // Follows the window it belongs to, which may also move to a screen with another scale
        m_moved = connect(window(), &QQuickWindow::afterAnimating, this, &WebPage::place);
        connect(window(), &QWindow::activeChanged, this, [this] {
            if (window() && window()->isActive() && m_controller) m_controller->MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC);
        });
    }
    if (!m_waiting) navigate();
}

// Everything the page tells us is passed on later: whoever listens may close the page, and the engine does not
// allow that while it is calling us
void WebPage::prepare() {
    QPointer<WebPage> self(this);
    const auto later = [self](auto what) {
        if (self) QMetaObject::invokeMethod(self.data(), what, Qt::QueuedConnection);
    };
    EventRegistrationToken token;

    ComPtr<ICoreWebView2Settings> settings;
    m_view->get_Settings(&settings);
    settings->put_AreDevToolsEnabled(FALSE);
    settings->put_IsStatusBarEnabled(FALSE);
    settings->put_IsZoomControlEnabled(FALSE);
    ComPtr<ICoreWebView2Settings3> more;
    if (SUCCEEDED(settings.As(&more))) {
        if (!m_userAgent.isEmpty()) more->put_UserAgent(wide(m_userAgent));
        more->put_AreBrowserAcceleratorKeysEnabled(FALSE);
    }
    ComPtr<ICoreWebView2Controller2> colored;
    if (SUCCEEDED(m_controller.As(&colored)))
        colored->put_DefaultBackgroundColor({BYTE(m_background.alpha() == 255 ? 255 : 0), BYTE(m_background.red()),
                                             BYTE(m_background.green()), BYTE(m_background.blue())});
    if (m_dark)
        m_view->CallDevToolsProtocolMethod(L"Emulation.setAutoDarkModeOverride", L"{\"enabled\":true}", nullptr);

    // console.log is how our scripts talk to us
    QStringList sources{QStringLiteral(
        "(function(){var log=console.log;console.log=function(){log.apply(console,arguments);"
        "try{chrome.webview.postMessage(Array.prototype.map.call(arguments,String).join(' '))}catch(_){}}})();")};
    for (const QVariant &entry : std::as_const(m_scripts)) {
        const QVariantMap script = entry.toMap();
        const QString source = script.value(QStringLiteral("source")).toString();
        sources << (script.value(QStringLiteral("everyFrame")).toBool()
                        ? source
                        : QStringLiteral("if(window===window.top){") + source + QStringLiteral("\n}"));
    }
    m_waiting = int(sources.size());
    for (const QString &source : std::as_const(sources))
        m_view->AddScriptToExecuteOnDocumentCreated(
            wide(source), Callback<ICoreWebView2AddScriptToExecuteOnDocumentCreatedCompletedHandler>(
                              [self](HRESULT, LPCWSTR) -> HRESULT {
                                  if (self && --self->m_waiting == 0) self->navigate();
                                  return S_OK;
                              }).Get());

    m_view->add_WebMessageReceived(
        Callback<ICoreWebView2WebMessageReceivedEventHandler>(
            [self, later](ICoreWebView2 *, ICoreWebView2WebMessageReceivedEventArgs *args) -> HRESULT {
                Text text;
                if (SUCCEEDED(args->TryGetWebMessageAsString(&text.p)))
                    later([self, said = text.string()] { emit self->message(said); });
                return S_OK;
            }).Get(), &token);
    m_view->add_SourceChanged(
        Callback<ICoreWebView2SourceChangedEventHandler>(
            [self, later](ICoreWebView2 *view, ICoreWebView2SourceChangedEventArgs *) -> HRESULT {
                Text where;
                view->get_Source(&where.p);
                later([self, address = QUrl(where.string())] {
                    if (self->m_address == address) return;
                    self->m_address = address;
                    emit self->addressChanged();
                });
                return S_OK;
            }).Get(), &token);
    m_view->add_NewWindowRequested(
        Callback<ICoreWebView2NewWindowRequestedEventHandler>(
            [self, later](ICoreWebView2 *, ICoreWebView2NewWindowRequestedEventArgs *args) -> HRESULT {
                Text target;
                args->get_Uri(&target.p);
                args->put_Handled(TRUE);
                later([self, url = QUrl(target.string())] { emit self->windowRequested(url); });
                return S_OK;
            }).Get(), &token);
    m_view->add_WindowCloseRequested(
        Callback<ICoreWebView2WindowCloseRequestedEventHandler>(
            [self, later](ICoreWebView2 *, IUnknown *) -> HRESULT {
                later([self] { emit self->closeRequested(); });
                return S_OK;
            }).Get(), &token);
    m_view->add_ProcessFailed(
        Callback<ICoreWebView2ProcessFailedEventHandler>(
            [self, later](ICoreWebView2 *, ICoreWebView2ProcessFailedEventArgs *args) -> HRESULT {
                COREWEBVIEW2_PROCESS_FAILED_KIND kind;
                args->get_ProcessFailedKind(&kind);
                if (kind == COREWEBVIEW2_PROCESS_FAILED_KIND_BROWSER_PROCESS_EXITED
                    || kind == COREWEBVIEW2_PROCESS_FAILED_KIND_RENDER_PROCESS_EXITED)
                    later([self] { emit self->lost(); });
                return S_OK;
            }).Get(), &token);
    // The page has the keyboard while it is open, so Escape arrives here
    m_controller->add_AcceleratorKeyPressed(
        Callback<ICoreWebView2AcceleratorKeyPressedEventHandler>(
            [self, later](ICoreWebView2Controller *, ICoreWebView2AcceleratorKeyPressedEventArgs *args) -> HRESULT {
                UINT key = 0;
                COREWEBVIEW2_KEY_EVENT_KIND kind;
                args->get_VirtualKey(&key);
                args->get_KeyEventKind(&kind);
                if (key == VK_ESCAPE && kind == COREWEBVIEW2_KEY_EVENT_KIND_KEY_DOWN)
                    later([self] { emit self->closeRequested(); });
                return S_OK;
            }).Get(), &token);
    m_view->add_NavigationCompleted(
        Callback<ICoreWebView2NavigationCompletedEventHandler>(
            [self](ICoreWebView2 *, ICoreWebView2NavigationCompletedEventArgs *) -> HRESULT {
                if (self && self->m_host && self->window() && self->window()->isActive())
                    self->m_controller->MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC);
                return S_OK;
            }).Get(), &token);
    m_view->add_WebResourceRequested(
        Callback<ICoreWebView2WebResourceRequestedEventHandler>(
            [self](ICoreWebView2 *, ICoreWebView2WebResourceRequestedEventArgs *args) -> HRESULT {
                if (!self || self->m_html.isEmpty()) return S_OK;
                ComPtr<IStream> body;
                body.Attach(SHCreateMemStream(reinterpret_cast<const BYTE *>(self->m_html.constData()), UINT(self->m_html.size())));
                ComPtr<ICoreWebView2WebResourceResponse> answer;
                self->m_environment->CreateWebResourceResponse(
                    body.Get(), 200, L"OK", L"Content-Type: text/html; charset=utf-8\r\nCache-Control: no-store", &answer);
                return args->put_Response(answer.Get());
            }).Get(), &token);
}

void WebPage::navigate() {
    if (!m_view || m_waiting || !m_url.isValid() || m_url.isEmpty()) return;
    const QString target = QString::fromUtf8(m_url.toEncoded());
    if (!m_html.isEmpty()) m_view->AddWebResourceRequestedFilter(wide(target), COREWEBVIEW2_WEB_RESOURCE_CONTEXT_DOCUMENT);
    m_view->Navigate(wide(target));
}

// The page gets the real address and with it the storage and rights of that site, but our own text
void WebPage::loadHtml(const QString &html, const QString &base) {
    m_html = html.toUtf8();
    m_url = QUrl(base);
    navigate();
}

void WebPage::open(const QUrl &target) {
    m_url = target;
    m_html.clear();
    navigate();
}

void WebPage::runJavaScript(const QString &code, const QJSValue &done) {
    if (!m_view) return;
    QPointer<WebPage> self(this);
    m_view->ExecuteScript(wide(code), Callback<ICoreWebView2ExecuteScriptCompletedHandler>(
        [self, done](HRESULT failed, LPCWSTR json) -> HRESULT {
            if (!self || FAILED(failed) || !done.isCallable()) return S_OK;
            const QByteArray list = '[' + (json ? QString::fromWCharArray(json).toUtf8() : QByteArray("null")) + ']';
            const QVariant value = QJsonDocument::fromJson(list).array().at(0).toVariant();
            QMetaObject::invokeMethod(self.data(), [self, done, value] {
                if (QQmlEngine *engine = qmlEngine(self.data())) done.call({engine->toScriptValue(value)});
            }, Qt::QueuedConnection);
            return S_OK;
        }).Get());
}

void WebPage::itemChange(ItemChange change, const ItemChangeData &data) {
    QQuickItem::itemChange(change, data);
    if (change == ItemVisibleHasChanged && m_host) ShowWindow(m_host, data.boolValue ? SW_SHOWNA : SW_HIDE);
    if (change == ItemSceneChange && m_moved) disconnect(m_moved);
}

void WebPage::place() {
    if (!m_host || !m_controller || !window()) return;
    const qreal scale = window()->effectiveDevicePixelRatio();
    const QRectF scene = mapRectToScene(boundingRect());
    // The page lies above everything Qt draws. One pixel less leaves the line around the window visible.
    const int line = qCeil(scale), left = qRound(scene.left() * scale) + line, top = qRound(scene.top() * scale);
    const int width = qRound(scene.right() * scale) - line - left, height = qRound(scene.bottom() * scale) - line - top;
    RECT now;
    GetWindowRect(m_host, &now);
    MapWindowPoints(HWND_DESKTOP, GetParent(m_host), reinterpret_cast<POINT *>(&now), 2);
    if (now.left == left && now.top == top && now.right - now.left == width && now.bottom - now.top == height) return;
    SetWindowPos(m_host, nullptr, left, top, width, height, SWP_NOZORDER | SWP_NOACTIVATE);
    // Round at the bottom like the window; the corners above belong to the title bar
    const int round = qRound(22 * scale);
    SetWindowRgn(m_host, CreateRoundRectRgn(0, -round, width + 1, height + 1, round, round), TRUE);
    m_controller->put_Bounds({0, 0, width, height});
}
