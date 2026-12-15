#pragma once

#include "release_notes.h"
#include <QVariantMap>

// A qt- tag identifies a commit, not a number. History follows the published
// first-parent chain produced by tools/release/qt_notes.py.
namespace panel_history {
bool validTag(const QString &tag);
updates::History decode(const QByteArray &data, const QString &target);
updates::History read(const QString &path, const QString &target);
bool contains(const updates::History &history, const QString &version);
updates::Release legacy(const QString &tag, const QString &body);
QVariantMap view(const updates::History &history, const QString &after, int before,
                 bool pending, bool expanded, const QStringList &interests);
} // namespace panel_history
