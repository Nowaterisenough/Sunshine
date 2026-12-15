#include "panel_history.h"
#include <QFile>
#include <QRegularExpression>
#include <QSet>
#include <algorithm>
#include <utility>

namespace panel_history {
bool validTag(const QString &tag) {
    static const QRegularExpression pattern("^qt-[0-9a-f]{12}$");
    return pattern.match(tag).hasMatch();
}

updates::History decode(const QByteArray &data, const QString &target) {
    auto history = updates::parseFeed(data, validTag);
    if (history.isEmpty() || history.size() > 101 || history.first().version != target) return {};
    QSet<QString> seen;
    QString expected = target;
    for (const auto &release : std::as_const(history)) {
        if (release.version != expected || seen.contains(release.version)) return {};
        seen.insert(release.version);
        expected = release.previous;
    }
    if (!expected.isEmpty() && (!validTag(expected) || seen.contains(expected))) return {};
    return history;
}

updates::History read(const QString &path, const QString &target) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly) || file.size() > 4 * 1024 * 1024) return {};
    return decode(file.readAll(), target);
}

bool contains(const updates::History &history, const QString &version) {
    if (!validTag(version)) return false;
    return std::any_of(history.cbegin(), history.cend(), [&](const auto &r) {
        return r.version == version || r.previous == version;
    });
}

updates::Release legacy(const QString &tag, const QString &body) {
    // The original release template only described the packages.
    const auto intro = body.section(QStringLiteral("Qt 6.12 原生界面"), 0, 0);
    return updates::parseMarkdown(tag, intro, {QStringLiteral("安装包说明"), QStringLiteral("下载文件")});
}

QVariantMap view(const updates::History &history, const QString &after, int before,
                 bool pending, bool expanded, const QStringList &interests) {
    if (history.isEmpty()) return {};
    const bool unknownBase = !before && !after.isEmpty() && !contains(history, after);
    int take = 1;
    if (before > 0) take = std::min<int>(before + 1, history.size());
    else if (!after.isEmpty() && !unknownBase) {
        take = 0;
        for (const auto &r : history) {
            if (r.version == after) break;
            ++take;
        }
    }
    if (!take) return {};
    const auto groups = updates::groupChanges(history.first(take), interests);
    const bool fold = !groups.isEmpty() && !groups.first().secondary;
    QVariantList rows;
    int secondary = 0;
    for (const auto &group : groups) {
        if (fold && group.secondary) {
            secondary += group.items.size();
            if (!expanded) continue;
        }
        rows.append(QVariantMap{{"heading", true}, {"title", group.name},
                                {"count", group.items.size()}, {"version", ""}});
        for (const auto &item : group.items) {
            rows.append(QVariantMap{{"heading", false}, {"title", item.title}, {"count", 0},
                                    {"version", take > 1 ? item.version : QString{}}});
        }
    }
    return {{"target", history.first().version}, {"from", history[take - 1].version},
            {"pending", pending}, {"count", take}, {"rows", rows},
            {"unknownBase", unknownBase}, {"secondary", secondary}};
}
} // namespace panel_history
