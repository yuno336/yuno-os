// SPDX-License-Identifier: GPL-3.0-or-later
#include "lookreader.h"

#include <KConfigGroup>

namespace {
const QString appearanceGroup = QStringLiteral("Appearance");
}

LookReader::LookReader(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("yunoshellrc")))
{
    m_look = normalize(m_config->group(appearanceGroup).readEntry("Look", QString()));
    m_watcher = KConfigWatcher::create(m_config);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        if (group.name() == appearanceGroup)
            reload();
    });
}

QString LookReader::normalize(const QString &value)
{
    const QString v = value.trimmed().toLower();
    if (v == QLatin1String("windows11") || v == QLatin1String("11") || v == QLatin1String("win11"))
        return QStringLiteral("windows11");
    return QStringLiteral("windows10");
}

void LookReader::reload()
{
    m_config->reparseConfiguration();
    const QString look = normalize(m_config->group(appearanceGroup).readEntry("Look", QString()));
    if (look == m_look)
        return;
    m_look = look;
    Q_EMIT lookChanged();
}
