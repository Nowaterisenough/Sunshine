#pragma once

#include <QJsonObject>
#include <QJsonArray>
#include <QNetworkAccessManager>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <functional>

class SunshineClient : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
    Q_PROPERTY(bool setupRequired READ setupRequired NOTIFY stateChanged)
    Q_PROPERTY(bool loginRequired READ loginRequired NOTIFY stateChanged)
    Q_PROPERTY(bool dirty READ dirty NOTIFY configChanged)
    Q_PROPERTY(QString notice READ notice NOTIFY noticeChanged)
    Q_PROPERTY(bool noticeIsError READ noticeIsError NOTIFY noticeChanged)
    Q_PROPERTY(int port READ port WRITE setPort NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap config READ config NOTIFY configChanged)
    Q_PROPERTY(QVariantList shares READ shares NOTIFY sharesChanged)
    Q_PROPERTY(QVariantList audioOutputs READ audioOutputs NOTIFY audioOutputsChanged)
    Q_PROPERTY(QVariantList apps READ apps NOTIFY appsChanged)
    Q_PROPERTY(QVariantList clients READ clients NOTIFY clientsChanged)
    Q_PROPERTY(QVariantList sessions READ sessions NOTIFY sessionsChanged)
    Q_PROPERTY(QString logs READ logs NOTIFY logsChanged)
    Q_PROPERTY(QString executable READ executable WRITE setExecutable NOTIFY stateChanged)

public:
    explicit SunshineClient(QObject *parent = nullptr, QNetworkAccessManager *network = nullptr);
    bool connected() const { return m_state == State::Connected; }
    bool busy() const { return m_busy; }
    bool setupRequired() const { return m_state == State::Setup; }
    bool loginRequired() const { return m_state == State::Login; }
    bool dirty() const { return !m_edits.isEmpty(); }
    QString notice() const { return m_notice; }
    bool noticeIsError() const { return m_noticeIsError; }
    int port() const { return m_port; }
    QVariantMap config() const;
    QVariantList shares() const { return m_shares.toVariantList(); }
    QVariantList audioOutputs() const { return m_audioOutputs.toVariantList(); }
    QVariantList apps() const { return m_apps.toVariantList(); }
    QVariantList clients() const { return m_clients.toVariantList(); }
    QVariantList sessions() const { return m_sessions.toVariantList(); }
    QString logs() const { return m_logs; }
    QString executable() const { return m_executable; }
    void setPort(int port);
    void setExecutable(const QString &path);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void refreshSessions();
    Q_INVOKABLE void refreshLogs();
    Q_INVOKABLE void refreshShares();
    Q_INVOKABLE void shareDirectory(const QString &path);
    Q_INVOKABLE void revokeShare(const QString &id);
    Q_INVOKABLE void setValue(const QString &key, const QString &value);
    Q_INVOKABLE QString value(const QString &key, const QString &fallback = {}) const;
    Q_INVOKABLE void discardChanges();
    Q_INVOKABLE void saveConfig();
    Q_INVOKABLE QUrl coverUrl(const QString &path) const;
    Q_INVOKABLE void saveApp(int index, const QVariantMap &fields);
    Q_INVOKABLE void deleteApp(int index);
    Q_INVOKABLE void pair(const QString &pin, const QString &name, const QString &pairingId = {});
    Q_INVOKABLE void unpair(const QString &uuid);
    Q_INVOKABLE void renameClient(const QString &uuid, const QString &name);
    Q_INVOKABLE void setClientEnabled(const QString &uuid, bool enabled);
    Q_INVOKABLE void setup(const QString &username, const QString &password, const QString &confirmation);
    Q_INVOKABLE void login(const QString &username, const QString &password);
    Q_INVOKABLE void stopSessions();
    Q_INVOKABLE void restart();
    Q_INVOKABLE void startHost();
    Q_INVOKABLE void clearNotice();
    Q_INVOKABLE bool exportLogs(const QUrl &url);
    void startPolling();

signals:
    void stateChanged();
    void configChanged();
    void sharesChanged();
    void audioOutputsChanged();
    void appsChanged();
    void appListInvalidated();
    void clientsChanged();
    void pairingSelectionRequired(const QVariantList &requests);
    void sessionsChanged();
    void logsChanged();
    void noticeChanged();
    void operationSucceeded(const QString &operation);

private:
    using Callback = std::function<void(bool, const QJsonObject &, const QByteArray &)>;
    void request(const QByteArray &method, const QString &path, const QJsonObject &body,
                 Callback callback, bool quiet = false, bool text = false);
    bool beginMutation();
    void endMutation();
    void notify(const QString &text, bool error = false);
    void mutate(const QString &path, const QJsonObject &body, const QString &operation);
    void postMutation(const QString &path, const QJsonObject &body, const QString &operation);
    void loadApps();
    void loadClients();
    void updateShares(const QString &id, const QString &path);
    void changeApp(int index, const QVariantMap &fields, bool remove);
    static QJsonObject writableConfig(const QJsonObject &source);

    QNetworkAccessManager *m_network;
    QTimer m_poll;
    QJsonObject m_config;
    QJsonObject m_edits;
    QJsonArray m_shares, m_audioOutputs, m_apps, m_clients, m_sessions;
    QString m_notice, m_logs, m_executable;
    int m_port = 47990;
    int m_generation = 0;
    enum class State { Disconnected, Setup, Login, Connected };
    State m_state = State::Disconnected;
    QByteArray m_authorization;
    bool m_busy = false;
    bool m_noticeIsError = false, m_refreshing = false, m_polling = false, m_loadingLogs = false;
};
