// SPDX-License-Identifier: GPL-3.0-or-later
#include "lookreader.h"

#include <KConfigGroup>
#include <QColor>

namespace {
const QString appearanceGroup = QStringLiteral("Appearance");
const QString generalGroup = QStringLiteral("General");
const QString selectionGroup = QStringLiteral("Colors:Selection");
}

LookReader::LookReader(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("yunoshellrc")))
    , m_globals(KSharedConfig::openConfig(QStringLiteral("kdeglobals")))
{
    m_look = normalize(m_config->group(appearanceGroup).readEntry("Look", QString()));
    m_watcher = KConfigWatcher::create(m_config);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        if (group.name() == appearanceGroup)
            reload();
    });

    m_accentColor = readAccent();
    m_globalsWatcher = KConfigWatcher::create(m_globals);
    connect(m_globalsWatcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        const QString name = group.name();
        if (name == generalGroup || name == selectionGroup || name.isEmpty())
            reloadAccent();
    });
}

QString LookReader::normalize(const QString &value)
{
    const QString v = value.trimmed().toLower();
    if (v == QLatin1String("windows11") || v == QLatin1String("11") || v == QLatin1String("win11"))
        return QStringLiteral("windows11");
    return QStringLiteral("windows10");
}

QString LookReader::readAccent() const
{
    const KConfigGroup general = m_globals->group(generalGroup);
    const bool fromWallpaper = general.readEntry("accentColorFromWallpaper", false);
    QColor color;
    if (!fromWallpaper)
        color = general.readEntry("AccentColor", QColor());
    if (!color.isValid())
        color = m_globals->group(selectionGroup).readEntry("BackgroundNormal", QColor());
    if (!color.isValid())
        return QString();
    return QColor(color.rgb()).name(QColor::HexRgb);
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

void LookReader::reloadAccent()
{
    m_globals->reparseConfiguration();
    const QString accent = readAccent();
    if (accent == m_accentColor)
        return;
    m_accentColor = accent;
    Q_EMIT accentColorChanged();
}
