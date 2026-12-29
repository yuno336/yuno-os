// The look and accent every Yuno app follows: yunoshellrc [Appearance] Look
// and kdeglobals [General] AccentColor / [Colors:Selection] BackgroundNormal,
// read and followed live (written with KConfig::Notify).
//
// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KConfigWatcher>
#include <KSharedConfig>
#include <QObject>

class LookReader : public QObject
{
    Q_OBJECT
    // "windows11" or "windows10"
    Q_PROPERTY(QString look READ look NOTIFY lookChanged)
    // "#rrggbb" when resolved from kdeglobals, "" when unset
    Q_PROPERTY(QString accentColor READ accentColor NOTIFY accentColorChanged)

public:
    explicit LookReader(QObject *parent = nullptr);

    QString look() const { return m_look; }
    QString accentColor() const { return m_accentColor; }
    // the shell's table: windows10, 10 and win10 are Windows 10, anything
    // else is Windows 11
    static QString normalize(const QString &value);

Q_SIGNALS:
    void lookChanged();
    void accentColorChanged();

private:
    void reload();
    void reloadAccent();
    QString readAccent() const;

    KSharedConfigPtr m_config;
    KConfigWatcher::Ptr m_watcher;
    KSharedConfigPtr m_globals;
    KConfigWatcher::Ptr m_globalsWatcher;
    QString m_look;
    QString m_accentColor;
};
