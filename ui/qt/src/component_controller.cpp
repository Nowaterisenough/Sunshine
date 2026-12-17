#include "component_controller.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QProcess>
#include <QSettings>
#include <QTimer>
#ifdef Q_OS_WIN
#include <QWinEventNotifier>
#include <windows.h>
#include <shellapi.h>

static QString powershell() {
    wchar_t system[MAX_PATH]{};
    GetSystemDirectoryW(system, MAX_PATH);
    return QString::fromWCharArray(system) + "\\WindowsPowerShell\\v1.0\\powershell.exe";
}
#endif

ComponentController::ComponentController(QObject *parent) : QObject(parent) {
#ifdef Q_OS_WIN
    const QDir root(QCoreApplication::applicationDirPath() + "/../..");
    const auto script = root.absoluteFilePath("scripts/manage-components.ps1");
    if (root.exists("sunshine.exe") && QFileInfo(script).isFile())
        m_script = QDir::toNativeSeparators(script);
#endif
}

bool ComponentController::canManage() const {
#ifdef Q_OS_WIN
    const QSettings install("HKEY_LOCAL_MACHINE\\SOFTWARE\\AlkaidLab\\Sunshine", QSettings::Registry64Format);
    const QString location = install.value("InstallDir").toString();
    return available() && !location.isEmpty() && QFileInfo(location + "/scripts/manage-components.ps1") == QFileInfo(m_script);
#else
    return false;
#endif
}

void ComponentController::refresh() {
#ifdef Q_OS_WIN
    if (!available() || m_busy) return;
    m_busy = true;
    emit changed();
    auto *probe = new QProcess(this);
    connect(probe, &QProcess::errorOccurred, this, [this, probe](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart) return;
        probe->deleteLater();
        m_busy = false;
        m_inventory.clear();
        m_message = tr("无法启动 Windows 组件检测。");
        emit changed();
    });
    connect(probe, &QProcess::finished, this, [this, probe](int code, QProcess::ExitStatus status) {
        probe->deleteLater();
        m_busy = false;
        m_inventory.clear();
        if (code == 0 && status == QProcess::NormalExit)
            m_inventory = QJsonDocument::fromJson(probe->readAllStandardOutput()).toVariant().toMap();
        if (m_inventory.isEmpty()) m_message = tr("检测失败，请刷新重试。");
        emit changed();
    });
    probe->start(powershell(), {"-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", m_script, "-Action", "Status"});
    QTimer::singleShot(45000, probe, &QProcess::kill);
#endif
}

void ComponentController::apply(const QString &component, const QString &action) {
#ifdef Q_OS_WIN
    if (!available() || m_busy || !QStringList{"vdd", "gamepad", "vmouse", "cable", "ds5"}.contains(component)
        || !QStringList{"Install", "Repair", "Remove"}.contains(action)) return;
    // Only the local, registered installation can request elevated maintenance.
    if (!canManage()) {
        m_message = tr("请从本机 Sunshine 安装版打开组件管理。");
        emit changed();
        return;
    }
    const auto exe = powershell().toStdWString();
    const auto args = QStringLiteral("-NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"%1\" -Action %2 -Component %3")
        .arg(m_script, action, component).toStdWString();
    SHELLEXECUTEINFOW request{};
    request.cbSize = sizeof(request);
    request.fMask = SEE_MASK_NOCLOSEPROCESS | SEE_MASK_NOASYNC;
    request.lpVerb = L"runas";
    request.lpFile = exe.c_str();
    request.lpParameters = args.c_str();
    request.nShow = SW_HIDE;
    if (!ShellExecuteExW(&request) || !request.hProcess) {
        m_message = GetLastError() == ERROR_CANCELLED ? tr("已取消操作。") : tr("启动组件维护失败。");
        emit changed();
        return;
    }
    m_busy = true;
    m_message = tr("正在处理组件，请稍候…");
    emit changed();
    auto *wait = new QWinEventNotifier(request.hProcess, this);
    connect(wait, &QObject::destroyed, [handle = request.hProcess] { CloseHandle(handle); });
    connect(wait, &QWinEventNotifier::activated, this, [this, wait](HANDLE process) {
        wait->setEnabled(false);
        wait->deleteLater();
        DWORD code = 1;
        GetExitCodeProcess(process, &code);
        switch (code) {
        case 0: m_message = tr("组件操作完成。"); break;
        case 3010: m_message = tr("请重启 Windows 以完成操作。"); break;
        case 1618: m_message = tr("其他组件操作正在进行，请稍后重试。"); break;
        case 13: m_message = tr("未能确认设备状态，请刷新或重启后再试。"); break;
        default: m_message = tr("组件操作失败（%1），请检查网络及安装文件后重试。").arg(code);
        }
        m_busy = false;
        refresh();
    });
#else
    Q_UNUSED(component)
    Q_UNUSED(action)
#endif
}
