#include "canto_init.h"

#include <QApplication>
#include <QByteArray>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFont>
#include <QFontDatabase>
#include <QCryptographicHash>
#include <QGuiApplication>
#include <QLocale>
#include <QQmlEngine>
#include <QTimer>
#include <QTranslator>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QStringList>
#include <QWindow>
#include <vector>
#ifdef _WIN32
#include <process.h>
#include <windows.h>
#include <shellapi.h>
#else
#include <QtWebEngineQuick/QtWebEngineQuick>
#include <unistd.h>
#endif

#ifdef CANTO_HAVE_KWINDOWEFFECTS
#include <KWindowEffects>
#include <QPainterPath>
#include <QThread>

namespace {
// Ask the compositor to blur what is behind our translucent windows, following
// the rounded corners drawn in QML (Main 12px, mini player 18px).
class WindowBlur : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *obj, QEvent *ev) override {
        const auto type = ev->type();
        if (type == QEvent::Show || type == QEvent::Resize || type == QEvent::Expose
            || type == QEvent::WindowStateChange) {
            auto *w = qobject_cast<QWindow *>(obj);
            if (w && w->isTopLevel() && (w->flags() & Qt::FramelessWindowHint)) {
                const bool full = w->windowStates() & (Qt::WindowMaximized | Qt::WindowFullScreen);
                const qreal r = full ? 0 : (w->width() < 400 ? 18 : 12);
                QPainterPath path;
                path.addRoundedRect(QRectF(0, 0, w->width(), w->height()), r, r);
                KWindowEffects::enableBlurBehind(w, true, QRegion(path.toFillPolygon().toPolygon()));
            }
        }
        return false;
    }
};
}
#endif

#ifndef _WIN32
// The existing file for a path in which "*" may be any one folder; the last in name order wins
static QString newestMatch(const QString &pattern) {
    const int star = pattern.indexOf(QLatin1String("/*/"));
    if (star < 0) return QFileInfo::exists(pattern) ? pattern : QString();
    const QString root = pattern.left(star);
    const QStringList folders = QDir(root).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::Reversed);
    for (const QString &folder : folders) {
        const QString found = newestMatch(root + '/' + folder + pattern.mid(star + 2));
        if (!found.isEmpty()) return found;
    }
    return QString();
}
#endif

// The command line as the system has it; Rust's main gets no argc and argv to pass on
static QStringList arguments() {
#ifdef _WIN32
    int count = 0;
    wchar_t **all = CommandLineToArgvW(GetCommandLineW(), &count);
    QStringList out;
    for (int i = 0; i < count; ++i) out << QString::fromWCharArray(all[i]);
    LocalFree(all);
#else
    QFile file(QStringLiteral("/proc/self/cmdline"));
    if (!file.open(QIODevice::ReadOnly)) return {QStringLiteral("canto")};
    QList<QByteArray> parts = file.readAll().split('\0');
    if (!parts.isEmpty() && parts.last().isEmpty()) parts.removeLast();
    QStringList out;
    for (const QByteArray &p : parts) out << QString::fromLocal8Bit(p);
#endif
    return out.isEmpty() ? QStringList{QStringLiteral("canto")} : out;
}

#ifndef _WIN32
static QString discoverWidevineCdmPath() {
    // Canto does not ship Widevine; it uses the copy that an installed browser brought along.
    // A star stands for one folder name, such as a version or a browser profile.
    const QString tail = QStringLiteral("/_platform_specific/linux_x64/libwidevinecdm.so");
    const QString home = QDir::homePath();
    const QStringList places = {
        "/opt/google/chrome/WidevineCdm" + tail,
        "/usr/lib/chromium/WidevineCdm" + tail,
        "/usr/lib64/chromium-browser/WidevineCdm" + tail,
        QStringLiteral("/usr/lib/qt6/plugins/ppapi/libwidevinecdm.so"),
        "/opt/brave.com/brave/WidevineCdm" + tail,
        "/opt/microsoft/msedge/WidevineCdm" + tail,
        "/opt/vivaldi/WidevineCdm" + tail,
        home + "/.config/google-chrome/WidevineCdm/*" + tail,
        home + "/.config/chromium/WidevineCdm/*" + tail,
        home + "/.config/BraveSoftware/Brave-Browser/WidevineCdm/*" + tail,
        home + "/.config/*/WidevineCdm/*" + tail, // other Chromium based programs
        home + "/.var/app/com.google.Chrome/config/google-chrome/WidevineCdm/*" + tail,
        home + "/.var/app/com.brave.Browser/config/BraveSoftware/Brave-Browser/WidevineCdm/*" + tail,
        home + "/.mozilla/firefox/*/gmp-widevinecdm/*/libwidevinecdm.so",
        home + "/.zen/*/gmp-widevinecdm/*/libwidevinecdm.so",
        home + "/.librewolf/*/gmp-widevinecdm/*/libwidevinecdm.so",
        home + "/snap/firefox/common/.mozilla/firefox/*/gmp-widevinecdm/*/libwidevinecdm.so",
        home + "/.var/app/org.mozilla.firefox/.mozilla/firefox/*/gmp-widevinecdm/*/libwidevinecdm.so",
        home + "/.var/app/app.zen_browser.zen/.zen/*/gmp-widevinecdm/*/libwidevinecdm.so",
    };
    for (const QString &place : places) {
        const QString found = newestMatch(place);
        if (!found.isEmpty()) return found;
    }
    return QString();
}
#endif

QString canto_data_folder() {
#ifdef _WIN32
    wchar_t home[MAX_PATH]; // set from Rust, which the C library does not notice
    const DWORD length = GetEnvironmentVariableW(L"CANTO_HOME", home, MAX_PATH);
    if (length && length < MAX_PATH) return QDir::fromNativeSeparators(QString::fromWCharArray(home, int(length)));
    return QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
#else
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
#endif
}

extern "C" void canto_on_link(const char *url);

// `canto --quit`, used by the setup program on Windows
static const QByteArray QUIT = QByteArrayLiteral("canto:quit");

static void openMessage(const QByteArray &msg) {
    // "<activation token>\n<link>", both may be empty
    const int nl = msg.indexOf('\n');
    if (nl < 0) return;
    const QByteArray token = msg.left(nl), link = msg.mid(nl + 1).trimmed();
    if (link == QUIT) { QCoreApplication::quit(); return; }
    if (!link.isEmpty()) canto_on_link(link.constData());
    if (!token.isEmpty()) qputenv("XDG_ACTIVATION_TOKEN", token); // Wayland needs it to raise us
    for (QWindow *w : QGuiApplication::topLevelWindows()) {
        if (w->title() == QLatin1String("Canto")) {
            if (w->windowStates() & Qt::WindowMinimized) w->showNormal();
            else if (!w->isVisible()) w->show(); // it was put away into the tray
            w->raise();
            w->requestActivate();
        }
    }
}

// One window per library: a second start (for example from a music.apple.com link) hands its
// link to the running one and leaves. Returns true when this process should exit.
static bool handOverToRunningInstance() {
    const QStringList args = QCoreApplication::arguments();
    const bool quit = args.value(1) == QLatin1String("--quit");
    const QString link = quit ? QString::fromLatin1(QUIT) : args.value(1).startsWith(QLatin1String("--")) ? QString() : args.value(1);
    const QByteArray msg = qgetenv("XDG_ACTIVATION_TOKEN") + '\n' + link.toUtf8();
    const QString dir = canto_data_folder();
    const QString name = QStringLiteral("canto-")
        + QString::fromLatin1(QCryptographicHash::hash(dir.toUtf8(), QCryptographicHash::Sha1).toHex().left(12));

    QLocalSocket running;
    running.connectToServer(name);
    if (running.waitForConnected(300)) {
        running.write(msg);
        running.waitForBytesWritten(1000);
        running.disconnectFromServer();
        return true;
    }
    if (quit) return true;
    auto *server = new QLocalServer(qApp);
    server->setSocketOptions(QLocalServer::UserAccessOption);
    QLocalServer::removeServer(name); // left behind by a crash
    server->listen(name);
    QObject::connect(server, &QLocalServer::newConnection, server, [server] {
        while (QLocalSocket *c = server->nextPendingConnection()) {
            QObject::connect(c, &QLocalSocket::disconnected, c, [c] {
                openMessage(c->read(4096));
                c->deleteLater();
            });
        }
    });
    if (!link.isEmpty()) canto_on_link(link.toUtf8().constData());
    return false;
}

extern "C" void canto_pre_init() {
#ifdef _WIN32
    canto_windows_start();
#else
    QCoreApplication::setAttribute(Qt::AA_ShareOpenGLContexts);

    QString flags = qEnvironmentVariable("QTWEBENGINE_CHROMIUM_FLAGS");
    const QString widevine = discoverWidevineCdmPath();
    auto appendFlag = [&flags](const QString &flag) {
        if (!flags.contains(flag)) {
            if (!flags.isEmpty()) flags += " ";
            flags += flag;
        }
    };
    if (!widevine.isEmpty()) {
        appendFlag("--widevine-path=" + widevine);
        qputenv("CANTO_DRM", "1");
    }
    appendFlag("--autoplay-policy=no-user-gesture-required");
    appendFlag("--disable-blink-features=AutomationControlled");
    appendFlag("--disable-features=ThirdPartyStoragePartitioning,TrackingProtection3pcd,HardwareMediaKeyHandling");
    qputenv("QTWEBENGINE_CHROMIUM_FLAGS", flags.toUtf8());

    QtWebEngineQuick::initialize();
#endif
    QQuickStyle::setStyle(QStringLiteral("Basic"));
}

// "system", "en" or "tr". The interface is written in English; Turkish is a translation of it.
// Returns whether the interface is now Turkish.
extern "C" bool canto_set_language(const char *choice) {
    static QTranslator *current = nullptr;
    const QByteArray wanted(choice);
    const bool tr = wanted == "tr" || (wanted != "en" && QLocale::system().language() == QLocale::Turkish);
    delete current; // also uninstalls it
    current = new QTranslator(qApp);
    // The English file only holds plural forms
    if (current->load(tr ? QStringLiteral(":/canto/i18n/canto_tr.qm") : QStringLiteral(":/canto/i18n/canto_en.qm")))
        QCoreApplication::installTranslator(current);
    QLocale::setDefault(QLocale(tr ? QLocale::Turkish : QLocale::English));
    for (QWindow *w : QGuiApplication::topLevelWindows())
        if (QQmlEngine *engine = qmlEngine(w)) { engine->retranslate(); break; }
    return tr;
}

// Leaves after a few seconds: with 0 if the window came up, otherwise with 1
extern "C" void canto_finish_self_test() {
    QTimer::singleShot(4000, qApp, [] {
        bool up = false;
        for (const QWindow *w : QGuiApplication::topLevelWindows())
            up = up || (w->title() == QLatin1String("Canto") && w->isVisible());
        fprintf(up ? stdout : stderr, "Canto %s %s\n", CANTO_VERSION, up ? "starts" : "did not open its window");
        fflush(nullptr);
        _exit(up ? 0 : 1);
    });
}

// A full QApplication: the tray menu of KDE and others is made of widgets
extern "C" void canto_create_application() {
    static int argc = 0;
    static std::vector<QByteArray> texts;
    static std::vector<char *> argv;
    for (const QString &a : arguments()) texts.push_back(a.toLocal8Bit());
    for (QByteArray &t : texts) argv.push_back(t.data());
    argc = int(argv.size());
    argv.push_back(nullptr);
    new QApplication(argc, argv.data()); // lives as long as the process
}

extern "C" int canto_exec() {
    const int code = QCoreApplication::exec();
    // From now on a new start is on its own, instead of handing over to a program that is leaving
    delete qApp->findChild<QLocalServer *>();
    return code;
}

extern "C" void canto_post_app_init() {
    QCoreApplication::setApplicationName(QStringLiteral("Canto"));
    QCoreApplication::setOrganizationName(QStringLiteral("Sleax"));
    QCoreApplication::setApplicationVersion(QStringLiteral(CANTO_VERSION));
    QGuiApplication::setDesktopFileName(QStringLiteral("canto"));
    if (handOverToRunningInstance()) _exit(0);
#ifdef _WIN32
    canto_windows_ready();
#endif
    // The main window decides; closing the sign-in window must not end music playing in the tray
    QGuiApplication::setQuitOnLastWindowClosed(false);

#ifdef CANTO_HAVE_KWINDOWEFFECTS
    // Only go translucent when the compositor will really blur, never plain see-through.
    // It reports that capability asynchronously, so wait briefly (100 ms cap).
    bool canBlur = KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
    for (int i = 0; i < 20 && !canBlur; ++i) {
        QThread::msleep(5);
        QCoreApplication::processEvents();
        canBlur = KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
    }
    if (canBlur) {
        qputenv("CANTO_WINDOW_BLUR", "1");
        qApp->installEventFilter(new WindowBlur(qApp));
    }
#endif

    QFontDatabase::addApplicationFont(QStringLiteral(":/canto/fonts/InterVariable.ttf"));
    const bool sf = QFontDatabase::families().contains(QStringLiteral("SF Pro Text"));
    QFont font(sf ? QStringLiteral("SF Pro Text") : QStringLiteral("Inter Variable"));
    font.setPixelSize(13);
    QGuiApplication::setFont(font);
}
