#include "canto_init.h"

#include <QAbstractNativeEventFilter>
#include <QCoreApplication>
#include <QEvent>
#include <QGuiApplication>
#include <QScreen>
#include <QWindow>
#include <qqml.h>

#include "web_page_windows.h"

#include <dwmapi.h>
#include <shobjidl.h>

namespace {
bool isMainWindow(const QWindow *w) {
    return w && w->title() == QLatin1String("Canto") && (w->flags() & Qt::FramelessWindowHint)
        && !(w->flags() & Qt::WindowStaysOnTopHint);
}

// Canto draws its own frame. Windows still has to know that the main window can be resized and maximized,
// otherwise it cannot be dragged larger, snapped to a side or minimized from the task bar.
class WindowFrame : public QObject, public QAbstractNativeEventFilter {
public:
    using QObject::QObject;

    bool eventFilter(QObject *object, QEvent *event) override {
        if (event->type() != QEvent::Show || !object->isWindowType()) return false;
        auto *w = static_cast<QWindow *>(object);
        if (!w->isTopLevel() || !(w->flags() & Qt::FramelessWindowHint)) return false;
        place(w);
        const HWND hwnd = reinterpret_cast<HWND>(w->winId());
        // The corners and the line around the window are ours, as on Linux
        const DWORD corners = 1 /* DWMWCP_DONOTROUND */, line = 0xFFFFFFFE /* DWMWA_COLOR_NONE */;
        DwmSetWindowAttribute(hwnd, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &corners, sizeof corners);
        DwmSetWindowAttribute(hwnd, 34 /* DWMWA_BORDER_COLOR */, &line, sizeof line);
        if (isMainWindow(w)) {
            SetWindowLongPtrW(hwnd, GWL_STYLE, GetWindowLongPtrW(hwnd, GWL_STYLE)
                              | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX | WS_SYSMENU);
            SetWindowPos(hwnd, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
        }
        return false;
    }

    // Nobody else does it for a window without a frame: it would open in the corner of the screen
    static void place(QWindow *w) {
        if (w->property("cantoPlaced").toBool()) return;
        w->setProperty("cantoPlaced", true);
        const QWindow *over = w->transientParent();
        const QRect screen = (over ? over : w)->screen()->availableGeometry();
        QRect at(QPoint(), w->size());
        if (w->flags() & Qt::WindowStaysOnTopHint) at.moveBottomRight(screen.bottomRight() - QPoint(24, 24)); // mini player
        else at.moveCenter(over && over->isVisible() ? over->geometry().center() : screen.center());
        w->setPosition(qMax(screen.left(), at.left()), qMax(screen.top(), at.top()));
    }

    bool nativeEventFilter(const QByteArray &, void *message, qintptr *result) override {
        auto *msg = static_cast<MSG *>(message);
        if (msg->message != WM_GETMINMAXINFO) return false;
        const QWindow *ours = nullptr;
        for (const QWindow *w : QGuiApplication::topLevelWindows())
            if (isMainWindow(w) && w->handle() && reinterpret_cast<HWND>(w->winId()) == msg->hwnd) ours = w;
        if (!ours) return false;
        // Maximized means the free part of the screen, without a frame hanging over its edges
        MONITORINFO screen = {sizeof screen};
        GetMonitorInfoW(MonitorFromWindow(msg->hwnd, MONITOR_DEFAULTTONEAREST), &screen);
        auto *sizes = reinterpret_cast<MINMAXINFO *>(msg->lParam);
        sizes->ptMaxPosition = {screen.rcWork.left - screen.rcMonitor.left, screen.rcWork.top - screen.rcMonitor.top};
        sizes->ptMaxSize = {screen.rcWork.right - screen.rcWork.left, screen.rcWork.bottom - screen.rcWork.top};
        const qreal scale = ours->devicePixelRatio();
        sizes->ptMinTrackSize = {qRound(ours->minimumWidth() * scale), qRound(ours->minimumHeight() * scale)};
        *result = 0;
        return true;
    }
};
}

void canto_windows_start() {
    // Under this name the task bar, the volume panel and the start menu entry know that they mean the same program
    SetCurrentProcessExplicitAppUserModelID(L"Sleax.Canto");
    CreateMutexW(nullptr, FALSE, L"CantoIsRunning"); // the setup program waits until it is gone
    if (WebPage::available()) qputenv("CANTO_DRM", "1");
}

void canto_windows_ready() {
    qmlRegisterType<WebPage>("com.sleax.canto", 1, 0, "WebPage");
    auto *frame = new WindowFrame(qApp);
    qApp->installEventFilter(frame);
    qApp->installNativeEventFilter(frame);
}

// The system's media controls belong to a window; the main one comes later and may be closed into the tray
extern "C" void *canto_media_window() {
    auto *w = new QWindow;
    w->create();
    return reinterpret_cast<void *>(w->winId());
}
