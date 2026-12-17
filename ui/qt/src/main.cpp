#include "sunshine_client.h"
#include "pairing_controller.h"
#include "update_controller.h"
#include "component_controller.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QCryptographicHash>
#include <QDir>
#include <QFontDatabase>
#include <QFontInfo>
#include <QIcon>
#include <QJsonDocument>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QMenu>
#include <QPainter>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRawFont>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QSslSocket>
#include <QSvgRenderer>
#include <QSystemTrayIcon>
#include <QTemporaryDir>

static QIcon vectorIcon(const QString &resource) {
    QSvgRenderer renderer(resource);
    QIcon icon;
    for (const int size : {16, 20, 24, 32, 48, 64, 128, 256, 512}) {
        QPixmap image(size, size);
        image.fill(Qt::transparent);
        { QPainter painter(&image); renderer.render(&painter); }
        icon.addPixmap(image);
    }
    return icon;
}

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    QCoreApplication::setOrganizationName("Sunshine");
    QCoreApplication::setApplicationName("SunshinePanel");
    QCoreApplication::setApplicationVersion("qt-" + UpdateController::environment().commit.left(12));
    QQuickStyle::setStyle("Basic");
    // Plain QML Text and Controls share one family, including CJK glyphs.
#ifdef Q_OS_WIN
    const int fontId = QFontDatabase::addApplicationFont(
        QCoreApplication::applicationDirPath() + "/fonts/NotoSansCJKsc-Regular.otf");
    const QStringList fontCandidates = QFontDatabase::applicationFontFamilies(fontId);
    if (fontId < 0 || fontCandidates.isEmpty()) {
        qCritical("The bundled Noto Sans SC font is missing or invalid.");
        return 6;
    }
#elif defined(Q_OS_MACOS)
    const QStringList fontCandidates{"PingFang SC", "Helvetica Neue"};
#else
    const QStringList fontCandidates{"Noto Sans CJK SC", "Noto Sans", "DejaVu Sans"};
#endif
    auto panelFont = QFontDatabase::systemFont(QFontDatabase::GeneralFont);
    for (const auto &family : fontCandidates) {
        if (QFontDatabase::hasFamily(family)) { panelFont = QFont(family); break; }
    }
    panelFont.setPixelSize(14);
    panelFont.setStyleHint(QFont::SansSerif);
    app.setFont(panelFont);
#ifdef Q_OS_WIN
    if (!QRawFont::fromFont(panelFont).supportsCharacter(0x4e2dU)) {
        qCritical("The panel font cannot render Chinese text.");
        return 6;
    }
#endif

    QCommandLineParser parser;
    parser.setApplicationDescription("Sunshine native control panel (Qt 6.12)");
    parser.addHelpOption(); parser.addVersionOption();
    parser.addOption({"hidden", "Start in the system tray."});
    parser.addOption({"remove-autostart", "Remove the legacy per-user startup entry (installer compatibility)."});
    parser.addOption({"url", "Open a local Sunshine management page.", "url"});
    parser.addOption({"port", "Local Sunshine HTTPS management port.", "port"});
    parser.addOption({"page", "Initial page (0-7, 8 for local Windows components).", "index", "0"});
    parser.addOption({"section", "Initial streaming settings section (0-3).", "index", "0"});
    parser.addOption({"screenshot", "Save a window image for visual verification.", "path"});
    parser.addOption({"pairing-screenshot", "Save the automatic pairing popup for verification.", "path"});
    parser.addOption({"quit-after", "Exit after N milliseconds (UI smoke tests).", "milliseconds"});
    parser.addOption({"smoke-test", "Use isolated temporary settings and IPC for UI tests."});
    parser.addOption({"notes-range", "Show bundled release notes in smoke tests.", "count"});
    parser.addOption({"size", "Initial window size, for example 820x580.", "size"});
    parser.addOption({"dark", "Start with the dark theme (visual verification)."});
    parser.addOption({"light", "Start with the light theme (visual verification)."});
    parser.process(app);
    if (parser.isSet("remove-autostart")) {
#ifdef Q_OS_WIN
        QSettings startup("HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run", QSettings::NativeFormat);
        startup.remove("Sunshine GUI Desktop");
        startup.sync();
        return startup.status() == QSettings::NoError ? 0 : 1;
#else
        return 0;
#endif
    }

    QTemporaryDir testProfile;
    if (parser.isSet("smoke-test")) {
        qInfo("Panel font: %s", qPrintable(app.font().toString()));
        QSettings::setDefaultFormat(QSettings::IniFormat);
        QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, testProfile.path());
    }
    const auto runtime = parser.isSet("smoke-test") ? testProfile.path() : QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    QDir().mkpath(runtime);
    const auto socketName = "sunshine-panel-" + QString::fromLatin1(QCryptographicHash::hash(runtime.toUtf8(), QCryptographicHash::Sha256).toHex().left(20));
    QLockFile lock(runtime + "/panel.lock");
    lock.setStaleLockTime(0);
    if (!lock.tryLock()) {
        QLocalSocket socket;
        socket.connectToServer(socketName);
        if (!socket.waitForConnected(1500)) return 1;
        socket.write(QJsonDocument(QJsonObject{{"hidden", parser.isSet("hidden")},
            {"url", parser.value("url")}}).toJson(QJsonDocument::Compact) + '\n');
        socket.waitForBytesWritten(1000);
        return 0;
    }

#ifdef Q_OS_MACOS
    // Official Qt kits also ship an OpenSSL plugin without its external libraries.
    if (!QSslSocket::setActiveBackend("securetransport")) {
        qCritical("The deployed macOS Secure Transport TLS plugin is unavailable.");
        return 5;
    }
#endif
    SunshineClient client;
    PairingController pairing;
    auto updateEnvironment = UpdateController::environment();
    if (parser.isSet("smoke-test")) updateEnvironment.cachePath = testProfile.path() + "/updates";
    UpdateController updates(updateEnvironment, nullptr);
    ComponentController components;
    if (parser.isSet("port")) client.setPort(parser.value("port").toInt());
    QQmlApplicationEngine engine;
    const bool trayAvailable = QSystemTrayIcon::isSystemTrayAvailable();
    engine.setInitialProperties({{"host", QVariant::fromValue(&client)}, {"updates", QVariant::fromValue(&updates)},
        {"components", QVariant::fromValue(&components)},
        {"trayAvailable", trayAvailable}, {"forceDark", parser.isSet("dark")}, {"forceLight", parser.isSet("light")},
        {"settingsCategory", qBound(0, parser.value("section").toInt(), 3)},
        {"initialPage", qBound(0, parser.value("page").toInt(), components.available() ? 8 : 7)}});
    engine.loadFromModule("Sunshine.Panel", "Main");
    if (engine.rootObjects().isEmpty()) return 2;
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    if (!window) return 3;
    engine.setInitialProperties({{"pairing", QVariant::fromValue(&pairing)}});
    engine.loadFromModule("Sunshine.Panel", "PairingWindow");
    if (engine.rootObjects().size() != 2) return 2;
    auto *pairingWindow = qobject_cast<QQuickWindow *>(engine.rootObjects().last());
    if (!pairingWindow) return 3;
    pairingWindow->setPersistentGraphics(false);
    pairingWindow->setPersistentSceneGraph(false);
    if (parser.isSet("smoke-test")) {
        const auto resolvedFamily = QFontInfo(window->property("font").value<QFont>()).family();
        qInfo("QML window font resolved: %s", qPrintable(resolvedFamily));
#ifdef Q_OS_WIN
        if (!resolvedFamily.startsWith("Noto Sans CJK SC")) return 6;
#endif
    }
    if (parser.isSet("size")) {
        const auto dimensions = parser.value("size").split('x');
        if (dimensions.size() == 2) window->resize(qMax(720, dimensions[0].toInt()), qMax(480, dimensions[1].toInt()));
    }
    app.setWindowIcon(vectorIcon(QStringLiteral(":/brand/sunshine.svg")));
    app.setQuitOnLastWindowClosed(!trayAvailable);

    auto showWindow = [window] { window->show(); window->raise(); window->requestActivate(); };
    auto quitPanel = [&] { window->setProperty("quitting", true); app.quit(); };
    QObject::connect(&updates, &UpdateController::installerStarted, &app, quitPanel);
    auto navigate = [&](const QString &urlText) {
        if (!urlText.isEmpty()) {
            const QUrl url(urlText);
            if ((url.host() == "127.0.0.1" || url.host() == "localhost" || url.host() == "::1") &&
                (url.scheme() == "https" || url.scheme() == "http")) {
                if (url.port() > 0) client.setPort(url.port());
                const QStringList paths = {"/", "/apps", "/pin", "/config", "/troubleshooting", "/about", "/welcome"};
                const auto index = paths.indexOf(url.path());
                if (index >= 0) window->setProperty("pageIndex", index);
            }
        }
        showWindow();
    };
    QLocalServer server;
    server.setSocketOptions(QLocalServer::UserAccessOption);
    QLocalServer::removeServer(socketName);
    if (!server.listen(socketName)) return 4;
    QObject::connect(&server, &QLocalServer::newConnection, &app, [&] {
        while (auto *socket = server.nextPendingConnection()) {
            QObject::connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
            QObject::connect(socket, &QLocalSocket::readyRead, &app, [&, socket] {
                if (socket->bytesAvailable() > 8192) { socket->disconnectFromServer(); return; }
                if (!socket->canReadLine()) return;
                const auto document = QJsonDocument::fromJson(socket->readLine());
                if (document.isObject() && !document.object().value("hidden").toBool())
                    navigate(document.object().value("url").toString());
                socket->disconnectFromServer();
            });
        }
    });

    QMenu menu;
    menu.addAction(QObject::tr("打开 Sunshine"), &app, showWindow);
    auto *completePairing = menu.addAction(QObject::tr("填写连接码"));
    completePairing->setEnabled(false);
    menu.addAction(QObject::tr("刷新主机状态"), &client, &SunshineClient::refresh);
    menu.addAction(QObject::tr("检查更新"), &app, [&] {
        window->setProperty("pageIndex", 5); showWindow(); updates.check();
    });
    menu.addSeparator();
    menu.addAction(QObject::tr("退出控制面板"), &app, quitPanel);
    auto trayIcon = app.windowIcon();
#ifdef Q_OS_MACOS
    trayIcon = vectorIcon(QStringLiteral(":/qt/qml/Sunshine/Panel/assets/sunshine-tray.svg"));
    trayIcon.setIsMask(true);
#endif
    QSystemTrayIcon tray(trayIcon);
    tray.setToolTip("Sunshine"); tray.setContextMenu(&menu);
    auto placePairing = [&] {
        const QRect anchor = tray.geometry();
        auto *screen = anchor.isEmpty() ? window->screen() : QGuiApplication::screenAt(anchor.center());
        if (!screen) screen = QGuiApplication::primaryScreen();
        if (screen) {
            const auto available = screen->availableGeometry();
            pairingWindow->setScreen(screen);
            const int x = anchor.isEmpty() ? available.right() - pairingWindow->width() - 12 : anchor.center().x() - pairingWindow->width() / 2;
            const int y = !anchor.isEmpty() && anchor.center().y() < available.center().y()
                ? qMax(available.top() + 12, anchor.bottom() + 8) : available.bottom() - pairingWindow->height() - 12;
            pairingWindow->setPosition(qBound(available.left() + 8, x, qMax(available.left() + 8, available.right() - pairingWindow->width() - 8)),
                qBound(available.top() + 8, y, qMax(available.top() + 8, available.bottom() - pairingWindow->height() - 8)));
        }
    };
    auto showPairing = [&] {
        if (!pairing.pending()) return;
        placePairing();
        QMetaObject::invokeMethod(pairingWindow, "present");
        if (parser.isSet("smoke-test")) qInfo("Pairing popup opened");
    };
    QObject::connect(pairingWindow, &QQuickWindow::heightChanged, &app, [&] {
        if (pairingWindow->isVisible()) placePairing();
    });
    QObject::connect(&pairing, &PairingController::requestReceived, &app, showPairing);
    QObject::connect(completePairing, &QAction::triggered, &app, showPairing);
    QObject::connect(&tray, &QSystemTrayIcon::messageClicked, &app, showPairing);
    QObject::connect(&pairing, &PairingController::changed, &app, [&] {
        completePairing->setEnabled(pairing.pending());
        tray.setToolTip(pairing.pending() ? QObject::tr("Sunshine · 等待填写连接码") : "Sunshine");
    });
    QObject::connect(&pairing, &PairingController::pinSubmitted, &app, [&] {
        if (trayAvailable) tray.showMessage(QObject::tr("连接码已提交"), QObject::tr("请在 Moonlight 上确认配对结果。"), QSystemTrayIcon::Information, 4000);
        QTimer::singleShot(1500, &client, &SunshineClient::refresh);
    });
    bool hostWasConnected = client.connected();
    QObject::connect(&client, &SunshineClient::stateChanged, &app, [&] {
        pairing.setPort(client.port());
        if (client.connected() && !hostWasConnected) pairing.reconnectIfIdle();
        hostWasConnected = client.connected();
    });
    QObject::connect(&tray, &QSystemTrayIcon::activated, &app, [&](QSystemTrayIcon::ActivationReason reason) {
        if (reason == QSystemTrayIcon::Trigger && pairing.pending()) showPairing();
        else if (reason == QSystemTrayIcon::Trigger || reason == QSystemTrayIcon::DoubleClick) showWindow();
    });
    if (trayAvailable) tray.show();
    if (parser.isSet("hidden") && (trayAvailable || parser.isSet("smoke-test"))) window->hide();
    else navigate(parser.value("url"));
    client.startPolling();
    pairing.start(client.port());
    if (!parser.isSet("smoke-test")) updates.start();
    else if (parser.isSet("notes-range")) {
        const int count = parser.value("notes-range").toInt();
        if (!QList<int>{0, 10, 20, 50, 100}.contains(count)) return 7;
        window->setProperty("previewRange", count);
    }

    if (parser.isSet("screenshot")) {
        const QString path = parser.value("screenshot");
        const auto capture = [window, path] { window->grabWindow().save(path); };
        if (components.busy()) {
            QObject::connect(&components, &ComponentController::changed, &app, [&components, capture, window] {
                if (!components.busy()) QTimer::singleShot(150, window, capture);
            });
        } else {
            QTimer::singleShot(1800, &app, capture);
        }
    }
    if (parser.isSet("pairing-screenshot")) {
        const QString path = parser.value("pairing-screenshot");
        QTimer::singleShot(1800, &app, [window, pairingWindow, path] {
            qInfo("Pairing popup visible: %s", pairingWindow->isVisible() ? "true" : "false");
            qInfo("Main window visible: %s", window->isVisible() ? "true" : "false");
            if (pairingWindow->isVisible()) pairingWindow->grabWindow().save(path);
        });
    }
    if (parser.isSet("quit-after"))
        QTimer::singleShot(qMax(2000, parser.value("quit-after").toInt()), &app, quitPanel);
    return app.exec();
}
