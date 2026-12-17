#pragma once

#include <QObject>
#include <QVariantMap>

class ComponentController final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool available READ available CONSTANT)
    Q_PROPERTY(bool canManage READ canManage CONSTANT)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QVariantMap inventory READ inventory NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
public:
    explicit ComponentController(QObject *parent = nullptr);
    bool available() const { return !m_script.isEmpty(); }
    bool canManage() const;
    bool busy() const { return m_busy; }
    QVariantMap inventory() const { return m_inventory; }
    QString message() const { return m_message; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void apply(const QString &component, const QString &action);
signals:
    void changed();
private:
    QString m_script;
    bool m_busy = false;
    QVariantMap m_inventory;
    QString m_message;
};
