#pragma once

#include <QColor>
#include <QJSValue>
#include <QQuickItem>
#include <QUrl>
#include <QVariantList>

#include <wrl.h>
#include <WebView2.h>

// qml/WebPage.qml for Windows, with the same names. Qt's own web engine comes without AAC there, so it cannot
// play Apple's stream; WebView2 is part of Windows and can.
class WebPage : public QQuickItem {
    Q_OBJECT
    Q_PROPERTY(QUrl url MEMBER m_url NOTIFY wishesChanged)
    Q_PROPERTY(bool dark MEMBER m_dark NOTIFY wishesChanged)
    Q_PROPERTY(QColor backgroundColor MEMBER m_background NOTIFY wishesChanged)
    Q_PROPERTY(QString userAgent MEMBER m_userAgent NOTIFY wishesChanged)
    Q_PROPERTY(QString storage MEMBER m_storage NOTIFY wishesChanged)
    Q_PROPERTY(QString languages MEMBER m_languages NOTIFY wishesChanged)
    Q_PROPERTY(QVariantList scripts MEMBER m_scripts NOTIFY wishesChanged)
    Q_PROPERTY(QUrl address READ address NOTIFY addressChanged)

public:
    explicit WebPage(QQuickItem *parent = nullptr);
    ~WebPage() override;

    QUrl address() const { return m_address; }
    Q_INVOKABLE void runJavaScript(const QString &code, const QJSValue &done = QJSValue());
    Q_INVOKABLE void loadHtml(const QString &html, const QString &base);
    Q_INVOKABLE void open(const QUrl &target);

    // Whether this computer has WebView2 at all
    static bool available();

signals:
    void wishesChanged();
    void addressChanged();
    void message(const QString &text);
    void windowRequested(const QUrl &target);
    void closeRequested();
    void lost();

protected:
    void componentComplete() override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private:
    void start();
    void created(ICoreWebView2Controller *controller);
    void prepare();
    void navigate();
    void place();

    QUrl m_url, m_address;
    bool m_dark = false;
    QColor m_background = Qt::transparent;
    QString m_userAgent, m_storage, m_languages;
    QVariantList m_scripts;

    QByteArray m_html; // what loadHtml() serves under m_url
    int m_waiting = 0; // scripts the engine has not taken yet
    HWND m_host = nullptr; // holds the page inside our window; none for a page that is never seen
    QMetaObject::Connection m_moved;
    Microsoft::WRL::ComPtr<ICoreWebView2Environment> m_environment;
    Microsoft::WRL::ComPtr<ICoreWebView2Controller> m_controller;
    Microsoft::WRL::ComPtr<ICoreWebView2> m_view;
};
