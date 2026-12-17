#include "update_controller.h"
#include "build_info.h"
#include "archive_download.h"
#include "github_feed.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDir>
#include <QElapsedTimer>
#include <QLocale>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QSysInfo>
#include <algorithm>
#ifdef Q_OS_WIN
#include <windows.h>
#include <shellapi.h>
#endif

namespace {
const QString repository = "https://api.github.com/repos/Nowaterisenough/Sunshine";
const QString releasePrefix = "https://github.com/Nowaterisenough/Sunshine/releases/";
constexpr qint64 maxPackageSize = 1024LL * 1024 * 1024;
bool validDigest(const QString &digest) {
    return QRegularExpression("^sha256:[0-9a-f]{64}$").match(digest).hasMatch();
}
}

UpdateController::Environment UpdateController::environment() {
    Environment result;
    result.commit = QStringLiteral(PANEL_COMMIT);
    result.commitTime = QDateTime::fromString(QStringLiteral(PANEL_COMMIT_TIME), Qt::ISODate);
    result.cachePath = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/updates";
#ifdef Q_OS_WIN
    if (QSysInfo::buildCpuArchitecture() == "x86_64") {
        const QDir host(QCoreApplication::applicationDirPath() + "/../..");
        result.package = !host.exists("sunshine.exe") ? Package::WindowsPanel :
            host.exists("unins000.exe") ? Package::WindowsInstaller : Package::WindowsPortable;
    }
#elif defined(Q_OS_MACOS)
    if (QSysInfo::buildCpuArchitecture() == "arm64") result.package = Package::MacArmPanel;
#endif
    result.openPackage = [](const QString &path, bool install) {
#ifdef Q_OS_WIN
        if (install) {
            // The bootstrap prompts for elevation only after the user confirms the selection.
            const auto native = QDir::toNativeSeparators(path).toStdWString();
            return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", native.c_str(),
                nullptr, nullptr, SW_SHOWNORMAL)) > 32;
        }
#else
        Q_UNUSED(install);
#endif
        return QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(path).absolutePath()));
    };
    return result;
}

UpdateController::UpdateController(QObject *parent) : UpdateController(environment(), nullptr, parent) {}

UpdateController::UpdateController(Environment environment, QNetworkAccessManager *network, QObject *parent)
    : QObject(parent), m_environment(std::move(environment)),
      m_network(network ? network : new QNetworkAccessManager(this)) {
    const QSettings settings;
    m_autoCheck = settings.value("updates/autoCheck", true).toBool();
    m_autoDownload = settings.value("updates/autoDownload", false).toBool();
    m_showButton = settings.value("updates/showButton", true).toBool();
    m_includePrerelease = settings.value("updates/includePrerelease", true).toBool();
    m_channel = settings.value("updates/channel", m_includePrerelease ? "every" : "stable").toString();
    if (m_channel != "every" && m_channel != "daily" && m_channel != "stable") m_channel = "every";
    m_includePrerelease = m_channel == "every";
    m_notesWhen = settings.value("updates/when", "before").toString();
    if (m_notesWhen != "after" && m_notesWhen != "off") m_notesWhen = "before";
    m_installed = panel_history::read(":/updates/changelog.json", currentTag());
    if (m_installed.isEmpty() && !currentTag().isEmpty())
        m_installed = panel_history::read(notesCache(currentTag()), currentTag());
    m_intervalMinutes = settings.value("updates/intervalMinutes", 60).toInt();
    if (!QList<int>{30, 60, 360, 1440}.contains(m_intervalMinutes)) m_intervalMinutes = 60;
    m_lastChecked = settings.value("updates/lastChecked").toString();
    connect(&m_timer, &QTimer::timeout, this, [this] { checkRelease(true); });
}

QString UpdateController::currentVersion() const {
    if (m_environment.commit.isEmpty()) return tr("开发版本");
    return m_environment.commitTime.date().toString("yyyy.MM.dd") + " · " + m_environment.commit.left(7);
}

QString UpdateController::packageDescription() const {
    switch (m_environment.package) {
    case Package::WindowsInstaller: return tr("Windows 安装版 · 下载后可覆盖安装，保留配置与配对");
    case Package::WindowsPortable: return tr("Windows 便携版 · 下载后退出程序，解压到原目录");
    case Package::WindowsPanel: return tr("Windows Qt 面板 · 下载后退出面板，替换原目录");
    case Package::MacArmPanel: return tr("macOS Apple 芯片 · 下载后退出面板，解压并替换 App");
    default: return tr("此平台暂无可用更新包");
    }
}

void UpdateController::status(const QString &state, const QString &message) {
    m_state = state; m_message = message; emit changed();
}

void UpdateController::savePreferences() {
    QSettings settings;
    settings.setValue("updates/autoCheck", m_autoCheck);
    settings.setValue("updates/autoDownload", m_autoDownload);
    settings.setValue("updates/showButton", m_showButton);
    settings.setValue("updates/includePrerelease", m_includePrerelease);
    settings.setValue("updates/channel", m_channel);
    settings.setValue("updates/when", m_notesWhen);
    settings.setValue("updates/intervalMinutes", m_intervalMinutes);
    if (m_started && m_autoCheck) m_timer.start(m_intervalMinutes * 60000); else m_timer.stop();
    emit preferencesChanged();
}
void UpdateController::setAutoCheck(bool value) { m_autoCheck = value; savePreferences(); }
void UpdateController::setAutoDownload(bool value) { m_autoDownload = value; savePreferences(); }
void UpdateController::setShowButton(bool value) { m_showButton = value; savePreferences(); }
void UpdateController::setIncludePrerelease(bool value) {
    setChannel(value ? "every" : "stable");
}
void UpdateController::setNotesWhen(const QString &value) {
    if (value != "before" && value != "after" && value != "off") return;
    m_notesWhen = value;
    savePreferences();
}
void UpdateController::setChannel(const QString &value) {
    if (value == m_channel || (value != "daily" && value != "every" && value != "stable")) return;
    if (busy()) cancel();
    m_channel = value;
    m_includePrerelease = value == "every";
    m_available = false; m_asset = {}; m_release = {};
    resetNotes();
    savePreferences(); status("idle", tr("更新渠道已切换，请检查更新"));
}
void UpdateController::setIntervalMinutes(int value) {
    if (!QList<int>{30, 60, 360, 1440}.contains(value)) return;
    m_intervalMinutes = value; savePreferences();
}
void UpdateController::start() {
    if (m_started) return;
    m_started = true;
    const auto tag = currentTag();
    if (!tag.isEmpty()) {
        QSettings settings;
        const auto last = settings.value("updates/lastVersion").toString();
        const bool upgrade = last != tag && panel_history::contains(m_installed, last);
        m_session = updates::Session::record(settings, tag, QDate::currentDate(), upgrade,
                                             settings.value("updates/confirmed").toString() == tag);
        if (m_session.showOnce) QTimer::singleShot(500, this, &UpdateController::automaticNotesPending);
    }
    if (!m_autoCheck) return;
    m_timer.start(m_intervalMinutes * 60000);
    QTimer::singleShot(5000, this, [this] { if (m_autoCheck && m_state == "idle") checkRelease(true); });
}

bool UpdateController::trustedUrl(const QUrl &url) {
    if (!url.isValid() || url.scheme() != "https" || !url.userInfo().isEmpty() || url.port(443) != 443) return false;
    if (url.host() == "api.github.com") return url.path().startsWith("/repos/Nowaterisenough/Sunshine/");
    if (url.host() == "github.com") return url.path().startsWith("/Nowaterisenough/Sunshine/releases/");
    return url.host() == "release-assets.githubusercontent.com" || url.host() == "objects.githubusercontent.com";
}

QJsonObject UpdateController::selectAsset(const QJsonArray &assets, Package package) {
    QString pattern;
    switch (package) {
    case Package::WindowsInstaller: pattern = "^Sunshine\\.v[0-9.]+\\.WindowsInstaller\\.exe$"; break;
    case Package::WindowsPortable: pattern = "^Sunshine\\.v[0-9.]+\\.Portable-x64\\.zip$"; break;
    case Package::WindowsPanel: pattern = "^Sunshine-Qt-Panel-6\\.12\\.[0-9]+-win-x64\\.zip$"; break;
    case Package::MacArmPanel: pattern = "^Sunshine-Qt-Panel-6\\.12\\.[0-9]+-macos-arm64\\.zip$"; break;
    default: return {};
    }
    QJsonObject found;
    for (const auto &value : assets) {
        const auto asset = value.toObject();
        if (!QRegularExpression(pattern).match(asset.value("name").toString()).hasMatch()) continue;
        if (!found.isEmpty()) return {}; // An ambiguous release must never launch the wrong package.
        found = asset;
    }
    return found;
}

QNetworkReply *UpdateController::get(const QUrl &url, int timeout, bool notes) {
    QNetworkRequest request(url);
    request.setRawHeader("User-Agent", "Sunshine-Qt-Panel");
    request.setRawHeader("Accept", "application/vnd.github+json");
    request.setTransferTimeout(timeout);
    request.setMaximumRedirectsAllowed(5);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::UserVerifiedRedirectPolicy);
    auto *reply = m_network->get(request);
    reply->setReadBufferSize(128 * 1024);
    connect(reply, &QNetworkReply::redirected, reply, [reply](const QUrl &redirect) {
        if (trustedUrl(redirect)) reply->redirectAllowed(); else reply->abort();
    });
    if (notes) m_notesReply = reply;
    else m_reply = reply;
    return reply;
}

void UpdateController::fetch(const QUrl &url, std::function<void(const QByteArray &)> callback) {
    if (!trustedUrl(url)) { status("error", tr("更新地址不受信任")); return; }
    auto *reply = get(url, 15000);
    const int generation = m_generation;
    auto bytes = std::make_shared<QByteArray>();
    connect(reply, &QIODevice::readyRead, this, [reply, bytes] {
        bytes->append(reply->readAll());
        if (bytes->size() > 4 * 1024 * 1024) reply->abort();
    });
    connect(reply, &QNetworkReply::finished, this, [this, reply, bytes, generation, callback] {
        reply->deleteLater();
        if (generation != m_generation) return;
        m_reply.clear();
        if (reply->error() != QNetworkReply::NoError || reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() != 200) {
            status("error", tr("检查更新失败，请稍后重试：%1").arg(reply->errorString())); return;
        }
        callback(*bytes);
    });
}

void UpdateController::check() {
    checkRelease(false);
}

void UpdateController::checkRelease(bool automatic) {
    if (busy() || m_state == "ready" || notesLoading()) return;
    m_automaticCheck = automatic;
    ++m_generation; m_available = false; m_release = {}; m_asset = {};
    resetNotes();
    status("checking", tr("正在检查更新…"));
    if (m_environment.package == Package::Unsupported) { status("error", packageDescription()); return; }
    if (m_environment.commit.isEmpty() || !m_environment.commitTime.isValid()) {
        status("error", tr("开发构建缺少版本信息，请从发布页获取正式构建")); return;
    }
    fetch(QUrl(repository + "/releases?per_page=100"), [this](const QByteArray &bytes) {
        const auto document = QJsonDocument::fromJson(bytes);
        if (!document.isArray()) { status("error", tr("更新服务器返回了无效数据")); return; }
        QList<QJsonObject> releases;
        const auto cutoff = m_channel == "daily" ? updates::GitHubFeed::cutoff("daily", QDateTime::currentDateTimeUtc()) : QDateTime{};
        for (const auto &value : document.array()) {
            const auto release = value.toObject();
            if (release.value("draft").toBool() || (!m_includePrerelease && release.value("prerelease").toBool())) continue;
            const auto published = QDateTime::fromString(release.value("published_at").toString(), Qt::ISODate);
            if (cutoff.isValid() && (!published.isValid() || published > cutoff)) continue;
            const auto tag = release.value("tag_name").toString();
            if (!panel_history::validTag(tag)) continue;
            releases.append(release);
        }
        std::sort(releases.begin(), releases.end(), [](const auto &a, const auto &b) {
            return a.value("published_at").toString() > b.value("published_at").toString();
        });
        m_lastChecked = QDateTime::currentDateTime().toString("yyyy-MM-dd HH:mm");
        QSettings().setValue("updates/lastChecked", m_lastChecked);
        if (releases.isEmpty()) { status("current", tr("所选渠道暂无 Qt 版本")); return; }
        inspectRelease(releases.first());
    });
}

void UpdateController::inspectRelease(const QJsonObject &release) {
    m_release = release;
    const auto tag = latestVersion();
    const auto commit = release.value("target_commitish").toString();
    if (!QRegularExpression("^[0-9a-f]{40}$").match(commit).hasMatch() || !commit.startsWith(tag.mid(3))) {
        status("error", tr("发布版本信息不完整，请在发布页确认")); return;
    }
    if (commit == m_environment.commit) { status("current", tr("已是最新版本")); return; }
    // Publication dates can be newer than a local build even for old binaries.
    // GitHub's ancestry comparison prevents a late re-publication from downgrading it.
    fetch(QUrl(repository + "/compare/" + m_environment.commit + "..." + commit), [this, tag](const QByteArray &bytes) {
        const auto comparison = QJsonDocument::fromJson(bytes).object();
        const auto relation = comparison.value("status").toString();
        if (relation == "behind" || relation == "identical") { status("current", tr("当前版本已包含最新发布的更改")); return; }
        if (relation != "ahead") { status("error", tr("发布版本与当前分支不兼容，请在发布页确认")); return; }
        m_asset = selectAsset(m_release.value("assets").toArray(), m_environment.package);
        const auto url = m_asset.value("browser_download_url").toString();
        const auto size = m_asset.value("size").toInteger();
        if (m_asset.isEmpty() || url != releasePrefix + "download/" + tag + "/" + packageName() ||
            QUrl(url).fileName() != packageName() || !trustedUrl(QUrl(url)) ||
            !validDigest(m_asset.value("digest").toString()) || size <= 0 || size > maxPackageSize) {
            m_asset = {}; status("error", tr("此版本缺少匹配的安装包或 SHA-256 校验信息")); return;
        }
        m_available = true;
        m_pending = {panel_history::legacy(tag, releaseNotes())};
        m_downloadPath = m_environment.cachePath + "/" + tag + "/" + packageName();
        m_digest = QByteArray::fromHex(m_asset.value("digest").toString().mid(7).toLatin1());
        if (verifiedFile()) {
            m_progress = 1;
            status("ready", tr("已下载，SHA-256 校验通过"));
            return;
        }
        status("available", tr("有新版本可用"));
        const QSettings settings;
        const bool due = updates::Session::downloadDue(settings.value("updates/fetchedAt").toDateTime(),
                                                        QDateTime::currentDateTimeUtc());
        if (m_autoDownload && (!m_automaticCheck || (due && settings.value("updates/cancelled").toString() != tag)))
            download();
    });
}

void UpdateController::download() {
    if (!m_available || busy() || m_state == "ready") return;
    const auto folder = m_environment.cachePath + "/" + latestVersion();
    if (!QDir().mkpath(folder)) { status("error", tr("无法创建更新下载目录")); return; }
    if (verifiedFile()) { m_progress = 1; status("ready", tr("下载完成，SHA-256 校验通过")); return; }
    m_file = std::make_unique<QSaveFile>(m_downloadPath);
    if (!m_file->open(QIODevice::WriteOnly)) { status("error", tr("无法写入下载文件")); return; }
    m_bytes = 0; m_progress = 0; m_transferRate.clear();
    status("downloading", tr("正在下载更新…"));
    const int generation = ++m_generation;
    auto hash = std::make_shared<QCryptographicHash>(QCryptographicHash::Sha256);
    auto *reply = get(QUrl(m_asset.value("browser_download_url").toString()), 60000);
    QElapsedTimer elapsed;
    elapsed.start();
    const auto consume = [this, reply, hash, generation, elapsed] {
        if (generation != m_generation) return;
        if (!reply->bytesAvailable()) return;
        const auto bytes = reply->readAll();
        m_bytes += bytes.size();
        if (m_bytes > m_asset.value("size").toInteger() || m_file->write(bytes) != bytes.size()) {
            m_bytes = -1;
            if (!reply->isFinished()) reply->abort();
            return;
        }
        hash->addData(bytes);
        m_progress = double(m_bytes) / double(m_asset.value("size").toInteger());
        m_transferRate = QLocale().formattedDataSize(m_bytes * 1000 / qMax<qint64>(1, elapsed.elapsed())) + "/s";
        emit changed();
    };
    connect(reply, &QIODevice::readyRead, this, consume);
    connect(reply, &QNetworkReply::finished, this, [this, reply, hash, generation, consume] {
        reply->deleteLater();
        if (generation != m_generation) return;
        consume();
        if (generation != m_generation) return;
        m_reply.clear();
        const bool valid = reply->error() == QNetworkReply::NoError &&
            reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200 &&
            m_bytes == m_asset.value("size").toInteger() && hash->result() == m_digest;
        if (!valid || !m_file->commit()) {
            m_file->cancelWriting(); m_file.reset();
            status("error", tr("下载失败或校验不通过，请重试")); return;
        }
        m_file.reset(); m_progress = 1;
        QSettings settings;
        settings.setValue("updates/fetchedAt", QDateTime::currentDateTimeUtc());
        settings.remove("updates/cancelled");
        status("ready", tr("下载完成，SHA-256 校验通过"));
    });
}

bool UpdateController::verifiedFile() const {
    return !QFileInfo(m_downloadPath).isSymLink() &&
        updates::ArchiveDownload::matches(m_downloadPath, m_asset.value("size").toInteger(), m_digest.toHex());
}

void UpdateController::cancel() {
    if (!busy()) return;
    if (m_state == "downloading") QSettings().setValue("updates/cancelled", latestVersion());
    ++m_generation;
    if (m_reply) { m_reply->abort(); m_reply.clear(); }
    if (m_file) { m_file->cancelWriting(); m_file.reset(); }
    m_progress = 0;
    status(m_available ? "available" : "idle", tr("已取消，可稍后重试"));
}

void UpdateController::openDownloaded() {
    if (m_state != "ready") return;
    if (!verifiedFile()) { status("error", tr("下载文件已变化，请重新下载")); return; }
    if (!m_environment.openPackage || !m_environment.openPackage(m_downloadPath, canInstall())) {
        status("ready", tr("未能打开更新包，或已取消系统授权；可以重试")); return;
    }
    if (canInstall()) {
        QSettings().setValue("updates/confirmed", latestVersion());
        emit installerStarted();
    }
}

void UpdateController::openRelease() {
    const auto url = m_release.value("html_url").toString();
    QDesktopServices::openUrl(QUrl(url.startsWith(releasePrefix + "tag/qt-") && trustedUrl(QUrl(url)) ? url : releasePrefix));
}

QString UpdateController::currentTag() const {
    const auto tag = "qt-" + m_environment.commit.left(12);
    return panel_history::validTag(tag) ? tag : QString{};
}

QString UpdateController::notesCache(const QString &tag) const {
    return m_environment.cachePath + "/" + tag + "/changelog.json";
}

void UpdateController::resetNotes() {
    if (auto *reply = m_notesReply.data()) {
        m_notesReply.clear();
        reply->abort();
    }
    m_pending.clear();
    m_notesError.clear();
    emit notesChanged();
}

bool UpdateController::takeAutomaticNotes() {
    if (!m_session.showOnce || m_notesWhen == "off") return false;
    m_session.showOnce = false;
    return !notesView(0, true, false, {}).value("rows").toList().isEmpty();
}

void UpdateController::quietToday(bool quiet) {
    if (quiet) QSettings().setValue("updates/quietDay", QDate::currentDate());
    else QSettings().remove("updates/quietDay");
}

void UpdateController::openNotesPage(const QString &tag) {
    const bool published = panel_history::validTag(tag) && (tag == latestVersion() || tag != currentTag());
    QDesktopServices::openUrl(QUrl(published ? releasePrefix + "tag/" + tag : releasePrefix));
}

QVariantMap UpdateController::notesView(int before, bool installedOnly, bool expanded, const QStringList &interests) const {
    const bool pending = m_available && !installedOnly && !before;
    return panel_history::view(pending ? m_pending : m_installed, pending ? currentTag() : m_session.after,
                               qBound(0, before, 100), pending, expanded, interests);
}

void UpdateController::loadNotes(bool installedOnly, bool refresh) {
    // Log requests have an independent reply and never change the selected package.
    const bool pending = !installedOnly && m_available;
    const auto tag = pending ? latestVersion() : currentTag();
    if (!panel_history::validTag(tag)) return;
    if (auto *old = m_notesReply.data()) {
        m_notesReply.clear();
        old->abort();
    }
    m_notesError.clear();
    if (!pending && !refresh && !m_installed.isEmpty()) {
        emit notesChanged();
        return;
    }
    const QUrl url(releasePrefix + "download/" + tag + "/changelog.json");
    QByteArray digest;
    if (pending) {
        const auto assets = m_release.value("assets").toArray();
        for (const auto &item : assets) {
            const auto a = item.toObject();
            if (a.value("name") != "changelog.json") continue;
            const auto hash = a.value("digest").toString();
            if (!digest.isEmpty() || a.value("browser_download_url").toString() != url.toString() ||
                !validDigest(hash) || a.value("size").toInteger() <= 0 || a.value("size").toInteger() > 4 * 1024 * 1024) {
                m_notesError = tr("日志附件信息无效，已保留发行说明");
                emit notesChanged();
                return;
            }
            digest = hash.mid(7).toLatin1();
        }
        if (digest.isEmpty()) {
            // Legacy releases have a body but no structured asset.
            emit notesChanged();
            return;
        }
    }
    const auto cache = notesCache(tag);
    if (!refresh && !digest.isEmpty()) {
        QFile file(cache);
        if (file.open(QIODevice::ReadOnly) && file.size() <= 4 * 1024 * 1024) {
            const auto bytes = file.readAll();
            if (QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex() == digest) {
                auto history = panel_history::decode(bytes, tag);
                if (!history.isEmpty()) {
                    m_pending = std::move(history);
                    emit notesChanged();
                    return;
                }
            }
        }
    }
    auto *reply = get(url, 15000, true);
    auto bytes = std::make_shared<QByteArray>();
    connect(reply, &QIODevice::readyRead, this, [reply, bytes] {
        bytes->append(reply->readAll());
        if (bytes->size() > 4 * 1024 * 1024) reply->abort();
    });
    connect(reply, &QNetworkReply::finished, this, [this, reply, bytes, pending, tag, cache, digest] {
        reply->deleteLater();
        if (reply != m_notesReply) return;
        m_notesReply.clear();
        updates::History history;
        if (reply->error() == QNetworkReply::NoError && reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200) {
            bytes->append(reply->readAll());
            if (bytes->size() <= 4 * 1024 * 1024 && (digest.isEmpty() ||
                QCryptographicHash::hash(*bytes, QCryptographicHash::Sha256).toHex() == digest))
                history = panel_history::decode(*bytes, tag);
        }
        if (history.isEmpty()) {
            m_notesError = tr("无法读取完整的更新记录");
        } else {
            (pending ? m_pending : m_installed) = std::move(history);
            QDir().mkpath(QFileInfo(cache).absolutePath());
            QSaveFile out(cache);
            if (out.open(QIODevice::WriteOnly) && out.write(*bytes) == bytes->size()) out.commit();
        }
        emit notesChanged();
    });
    emit notesChanged();
}
