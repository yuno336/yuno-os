#!/usr/bin/env python3
"""Port & rebrand Raye-Linux/theme UI, Shell Plasmoids, QStyle & KDecoration3 cleanly to Yuno OS."""
import argparse
import json
import os
import re
import shutil

BUILD_SUBTREES = (
    "qml",
    "shell",
    "style",
    "kwin",
    "session",
    "lookandfeel",
    "desktoptheme",
    "colors",
    "icons",
    "cursors",
    "sounds",
    "wallpaper",
    "konsole",
    "sddm",
    "lockscreen",
    "signin",
    "assets",
    "config",
    "grub",
    "fetch",
)

TEXT_EXTENSIONS = {
    ".cpp", ".h", ".c", ".hpp", ".qml", ".js", ".mjs", ".json", ".xml", ".ui",
    ".kcfg", ".kcfgc", ".cmake", ".txt", ".sh", ".py", ".service", ".path",
    ".desktop", ".directory", ".menu", ".colors", ".theme", ".colorscheme",
    ".profile", ".conf", ".ini", ".upd", ".in", ".themerc", ".po", ".pot",
    ".svg", ".md", ".css",
}

TEXT_BASENAMES = {
    "CMakeLists.txt", "qmldir", "kdeglobals", "kwinrc", "kwinrulesrc",
    "plasmarc", "plasmaparc", "konsolerc", "ksmserverrc", "kcminputrc",
    "kscreenlockerrc", "klaunchrc", "ksplashrc", "powerdevilrc", "kded5rc",
    "kglobalshortcutsrc", "kcm-about-distrorc", "rayerc", "rayeshellrc",
    "yunorc", "yunoshellrc", "theme.conf", "theme.conf.user", "index.theme",
    "settings.ini", "raye-tray-defaults", "raye-taskbar-sync",
    "raye-taskbar-pins", "raye-taskbar-switch", "raye-app-icons",
    "raye-desktop-shortcut", "raye-shortcut-defaults", "raye-desktop-profile",
}

SKIP_DIRS = {".git", "tests", "autotests", "__pycache__", "hyprland"}


def is_text_file(path: str) -> bool:
    base = os.path.basename(path)
    _, ext = os.path.splitext(base)
    return base in TEXT_BASENAMES or ext.lower() in TEXT_EXTENSIONS


def replace_brand_tokens(text: str) -> str:
    text = text.replace("techoraye", "yuno-os")
    text = text.replace("https://rayelinux.com", "https://github.com/yuno336/yuno-os")
    text = text.replace("rayelinux.com", "github.com/yuno336/yuno-os")
    text = text.replace("Raye Linux", "Yuno OS")
    text = text.replace("raye-eye", "yuno-logo")
    text = re.sub(r"RAYE", "YUNO", text)
    text = re.sub(r"Raye", "Yuno", text)
    text = re.sub(r"raye", "yuno", text)
    return text


def apply_trixie_and_yuno_fixes(dst: str) -> None:
    # 1. Lower minimum CMake version assertions to Debian 13 (Trixie) KDE 6.3 / KF6 6.13 / Qt 6.8
    shell_cm = os.path.join(dst, "shell", "CMakeLists.txt")
    if os.path.exists(shell_cm):
        with open(shell_cm, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace('set(KF6_MIN_VERSION "6.18.0")', 'set(KF6_MIN_VERSION "6.13.0")')
        s = s.replace('set(PLASMA_MIN_VERSION "6.6.0")', 'set(PLASMA_MIN_VERSION "6.3.0")')
        with open(shell_cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    style_cm = os.path.join(dst, "style", "CMakeLists.txt")
    if os.path.exists(style_cm):
        with open(style_cm, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace('set(KF6_MIN_VERSION "6.22.0")', 'set(KF6_MIN_VERSION "6.13.0")')
        s = s.replace('set(QT_MIN_VERSION "6.10.0")', 'set(QT_MIN_VERSION "6.8.0")')
        with open(style_cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # 2. Launcher.openSettings fallback -> systemsettings when custom settings binary is absent
    launcher_cpp = os.path.join(dst, "shell", "lib", "src", "launcher.cpp")
    if os.path.exists(launcher_cpp):
        with open(launcher_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        if "#include <QStandardPaths>" not in s:
            s = s.replace("#include <QRegularExpression>", "#include <QRegularExpression>\n#include <QStandardPaths>")
        old_open = '''    // no shell: the page goes to raye-settings as one argument
    auto *job = new KIO::CommandLauncherJob(u"raye-settings"_s, settingsArguments(page));
    job->setDesktopName(u"org.raye.settings"_s);'''
        new_open = '''    const QString customSettings = QStandardPaths::findExecutable(u"yuno-settings"_s);
    const QString exe = customSettings.isEmpty() ? u"systemsettings"_s : customSettings;
    const QStringList args = customSettings.isEmpty() ? QStringList{} : settingsArguments(page);
    auto *job = new KIO::CommandLauncherJob(exe, args);
    if (!customSettings.isEmpty())
        job->setDesktopName(u"org.yuno.settings"_s);'''
        if old_open in s:
            s = s.replace(old_open, new_open)
        with open(launcher_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # 3. Default pinned taskbar & start apps -> real Yuno OS installed apps
    # Match the original Raye browser IDs below when importing upstream defaults.
    default_taskbar_pins = "org.kde.dolphin.desktop,org.kde.konsole.desktop,brave-browser.desktop,net.lutris.Lutris.desktop,org.yuno.settings.desktop"
    default_start_pins = "org.kde.dolphin.desktop,brave-browser.desktop,org.kde.konsole.desktop,net.lutris.Lutris.desktop,org.yuno.settings.desktop"

    rc_path = os.path.join(dst, "shell", "lib", "rayeshellrc")
    if os.path.exists(rc_path):
        with open(rc_path, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = re.sub(r"^Pinned=org\.kde\.dolphin\.desktop,firefox\.desktop.*raye-community\.desktop$",
                   f"Pinned={default_taskbar_pins}", s, flags=re.M)
        s = re.sub(r"^Pinned=org\.kde\.dolphin\.desktop,firefox\.desktop.*taskmanager\.desktop$",
                   f"Pinned={default_start_pins}", s, flags=re.M)
        with open(rc_path, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    settings_cpp = os.path.join(dst, "shell", "lib", "src", "shellsettings.cpp")
    if os.path.exists(settings_cpp):
        with open(settings_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace(
            '"org.kde.dolphin.desktop,firefox.desktop,org.raye.store.desktop,org.raye.settings.desktop,raye-community.desktop"',
            f'"{default_taskbar_pins}"'
        )
        s = s.replace(
            '"org.kde.dolphin.desktop,firefox.desktop,org.raye.store.desktop,org.raye.settings.desktop,"\n'
            '     "org.kde.konsole.desktop,org.kde.kate.desktop,org.kde.kcalc.desktop,org.kde.gwenview.desktop,"\n'
            '     "org.kde.haruna.desktop,org.kde.elisa.desktop,"\n'
            '     "org.raye.taskmanager.desktop"',
            f'"{default_start_pins}"'
        )
        with open(settings_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # 4. KDE config fixes for Debian Trixie VMs / Optimus
    kdeglobals = os.path.join(dst, "config", "kdeglobals")
    if os.path.exists(kdeglobals):
        with open(kdeglobals, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("BrowserApplication=firefox.desktop", "BrowserApplication=brave-browser.desktop")
        s = s.replace("SceneGraphBackend=opengl\n", "")
        with open(kdeglobals, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    kwinrc = os.path.join(dst, "config", "kwinrc")
    if os.path.exists(kwinrc):
        with open(kwinrc, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace(
            "QmlPath=kwin-wayland/scripts/org.raye.snap/contents/ui/Outline.qml",
            "QmlPath=/usr/share/kwin-wayland/scripts/org.yuno.snap/contents/ui/Outline.qml",
        )
        with open(kwinrc, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # 5. KDecoration3 6.3.4 compatibility (Debian Trixie lacks KDecoration3::BorderRadius, BorderOutline, ExcludeFromCapture)
    btn_cpp = os.path.join(dst, "style", "kdecoration", "rayebutton.cpp")
    if os.path.exists(btn_cpp):
        with open(btn_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = re.sub(
            r"\n\s*case DecorationButtonType::ExcludeFromCapture:\s*\{.*?\n\s*break;\s*\n\s*\}",
            "",
            s,
            flags=re.S,
        )
        s = s.replace(" || type() == DecorationButtonType::ExcludeFromCapture", "")
        with open(btn_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    deco_cpp = os.path.join(dst, "style", "kdecoration", "rayedecoration.cpp")
    if os.path.exists(deco_cpp):
        with open(deco_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        old_borders = """    const auto c(corners());
    const bool roundTop(hideTitleBar() && hasNoBorders() && m_internalSettings->roundedCorners());
    const bool roundBottom(hasNoBorders() && m_internalSettings->roundedCorners());
    setBorderRadius(KDecoration3::BorderRadius(roundTop ? c.topLeft : 0,
                                               roundTop ? c.topRight : 0,
                                               roundBottom ? c.bottomRight : 0,
                                               roundBottom ? c.bottomLeft : 0));

    if (isMaximized() || !outlinesEnabled()) {
        setBorderOutline(KDecoration3::BorderOutline());
    } else {
        // 1 px stroke.surface outline, or the accent at 70 % with the accent border on
        // the Windows 10 look draws the accent around the window in use
        const bool accentBorder((m_internalSettings->accentBorder() || SettingsProvider::self()->windows10()) && window()->isActive());
        const auto color = DecorationMetrics::outlineColor(isDark(),
                                                           window()->color(ColorGroup::Active, ColorRole::Foreground),
                                                           window()->palette().color(QPalette::Active, QPalette::Highlight),
                                                           accentBorder);
        const qreal thickness = std::max(KDecoration3::pixelSize(window()->nextScale()), KDecoration3::snapToPixelGrid(1, window()->nextScale()));
        const auto radius = KDecoration3::BorderRadius(c.topLeft, c.topRight, roundBottom ? c.bottomRight : 0, roundBottom ? c.bottomLeft : 0);
        setBorderOutline(KDecoration3::BorderOutline(thickness, color, radius));
    }"""
        if old_borders in s:
            s = s.replace(old_borders, "    Q_UNUSED(outlinesEnabled());")
        old_paint_outline = "        const QColor borderColor = borderOutline().color();"
        new_paint_outline = (
            "        const bool accentBorder((m_internalSettings->accentBorder() || SettingsProvider::self()->windows10()) && window()->isActive());\n"
            "        const QColor borderColor = (!isMaximized() && outlinesEnabled())\n"
            "            ? DecorationMetrics::outlineColor(isDark(), window()->color(ColorGroup::Active, ColorRole::Foreground),\n"
            "                                              window()->palette().color(QPalette::Active, QPalette::Highlight), accentBorder)\n"
            "            : QColor();"
        )
        if old_paint_outline in s:
            s = s.replace(old_paint_outline, new_paint_outline)
        with open(deco_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    helper_cpp = os.path.join(dst, "style", "kstyle", "rayehelper.cpp")
    if os.path.exists(helper_cpp):
        with open(helper_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("_contrastBias = KColorScheme::frameContrast();", "_contrastBias = 0.2;")
        with open(helper_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # 6. Plasma 6.3 compatibility for C++/QML plasmoids (plasma_add_applet -> kcoreaddons_add_plugin + install_plasmoid)
    clock_cm = os.path.join(dst, "shell", "plasmoids", "org.raye.clock", "CMakeLists.txt")
    if os.path.exists(clock_cm):
        with open(clock_cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(
                'find_package(LibNotificationManager ${PLASMA_MIN_VERSION} REQUIRED)\n\n'
                'kcoreaddons_add_plugin(org.raye.clock\n'
                '    SOURCES clockapplet.cpp clockapplet.h toastsettings.h\n'
                '    INSTALL_NAMESPACE "plasma/applets")\n\n'
                'target_compile_definitions(org.raye.clock PRIVATE\n'
                '    RAYE_CALENDAR_TOOL="${KDE_INSTALL_FULL_LIBEXECDIR}/raye-calendar-tool")\n\n'
                'target_link_libraries(org.raye.clock PRIVATE\n'
                '    Qt6::Core Qt6::Gui Qt6::Qml Plasma::Plasma KF6::ConfigCore KF6::ConfigGui KF6::CoreAddons PW::LibNotificationManager)\n\n'
                'raye_shell_install_plasmoid(${CMAKE_CURRENT_SOURCE_DIR} org.raye.clock)\n'
            )

    dev_cm = os.path.join(dst, "shell", "plasmoids", "org.raye.devices", "CMakeLists.txt")
    if os.path.exists(dev_cm):
        with open(dev_cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(
                'find_package(KF6 ${KF6_MIN_VERSION} REQUIRED COMPONENTS Solid I18n KIO)\n\n'
                'kcoreaddons_add_plugin(org.raye.devices\n'
                '    SOURCES devicesapplet.cpp devicesapplet.h devicelogic.cpp devicelogic.h\n'
                '    INSTALL_NAMESPACE "plasma/applets")\n\n'
                'target_link_libraries(org.raye.devices PRIVATE\n'
                '    Qt6::Core Qt6::DBus Qt6::Qml Plasma::Plasma\n'
                '    KF6::CoreAddons KF6::ConfigCore KF6::I18n KF6::KIOGui KF6::Solid KF6::Service)\n'
                'target_compile_definitions(org.raye.devices PRIVATE TRANSLATION_DOMAIN="raye_shell_devices")\n\n'
                'raye_shell_install_plasmoid(${CMAKE_CURRENT_SOURCE_DIR} org.raye.devices)\n'
            )

    # Ensure C++ plasmoids declare KPlugin.Id in metadata.json for Plasma 6.3 knownWidgetTypes discovery
    for pid in ("org.raye.clock", "org.raye.devices"):
        mpath = os.path.join(dst, "shell", "plasmoids", pid, "metadata.json")
        if os.path.exists(mpath):
            with open(mpath, "r", encoding="utf-8") as fp:
                mdata = json.load(fp)
            if isinstance(mdata.get("KPlugin"), dict) and "Id" not in mdata["KPlugin"]:
                mdata["KPlugin"]["Id"] = pid
                with open(mpath, "w", encoding="utf-8", newline="\n") as fp:
                    json.dump(mdata, fp, indent=4, ensure_ascii=False)
                    fp.write("\n")

    # 7. LayerShellQt 6.3 & Plasma Wayland fake-input v5 compatibility (Debian Trixie)
    fake_cpp = os.path.join(dst, "shell", "inputpanel", "src", "fakeinput.cpp")
    if os.path.exists(fake_cpp):
        with open(fake_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("constexpr quint32 s_keysymV = 0x0076; // XKB_KEY_v\n", "")
        old_send = """    // A keysym follows the keyboard layout (V is not on the same key in
    // every layout); KWin has keysyms from version 6.
    const bool keysyms = QtWayland::org_kde_kwin_fake_input::version() >= 6;
    auto send = [this, keysyms](quint32 key, quint32 state) {
        if (keysyms && key == PasteKeys::V)
            keyboard_keysym(s_keysymV, state);
        else
            keyboard_key(key, state);
    };"""
        new_send = """    auto send = [this](quint32 key, quint32 state) {
        keyboard_key(key, state);
    };"""
        if old_send in s:
            s = s.replace(old_send, new_send)
        with open(fake_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    for rel, old_pat, new_pat in [
        (
            os.path.join("shell", "inputpanel", "src", "panel.cpp"),
            "        layer->setWantsToBeOnActiveScreen(false);\n        layer->setScreen(screen);",
            "        layer->setScreenConfiguration(LayerShellQt::Window::ScreenFromQWindow);",
        ),
        (
            os.path.join("shell", "project", "src", "main.cpp"),
            "    layer->setWantsToBeOnActiveScreen(true);",
            "    layer->setScreenConfiguration(LayerShellQt::Window::ScreenFromCompositor);",
        ),
        (
            os.path.join("shell", "run", "src", "main.cpp"),
            "    layer->setWantsToBeOnActiveScreen(true);",
            "    layer->setScreenConfiguration(LayerShellQt::Window::ScreenFromCompositor);",
        ),
        (
            os.path.join("session", "polkit", "src", "prompt.cpp"),
            "    layer->setScreen(screen);",
            "    layer->setScreenConfiguration(LayerShellQt::Window::ScreenFromQWindow);",
        ),
    ]:
        p = os.path.join(dst, rel)
        if os.path.exists(p):
            with open(p, "r", encoding="utf-8") as fp:
                s = fp.read()
            s = s.replace(old_pat, new_pat)
            with open(p, "w", encoding="utf-8", newline="\n") as fp:
                fp.write(s)

    # 8. KWin 6.3 Effect API compatibility for kwin/launchfeedback (Region/LogicalOutput -> QRegion/Output)
    for rel in [
        os.path.join("kwin", "launchfeedback", "launchfeedback.h"),
        os.path.join("kwin", "launchfeedback", "launchfeedback.cpp"),
    ]:
        p = os.path.join(dst, rel)
        if os.path.exists(p):
            with open(p, "r", encoding="utf-8") as fp:
                s = fp.read()
            s = s.replace("const Region &deviceRegion, LogicalOutput *screen", "const QRegion &deviceRegion, Output *screen")
            s = s.replace("const LogicalOutput *output", "const Output *output")
            s = s.replace("Rect(m_geometry)", "m_geometry").replace("Rect(now)", "now")
            with open(p, "w", encoding="utf-8", newline="\n") as fp:
                fp.write(s)

    # 9. Plasma 6.3 QML compatibility: replace Plasma 6.4/6.5 QML types (DBus.Properties, Kicker.SimpleFavoritesModel, showInhibitionSummary args)
    lib_src_dir = os.path.join(dst, "shell", "lib", "src")
    if os.path.isdir(lib_src_dir):
        with open(os.path.join(lib_src_dir, "nightlightstate.h"), "w", encoding="utf-8", newline="\n") as fp:
            fp.write(
                "// SPDX-License-Identifier: GPL-3.0-or-later\n"
                "#pragma once\n\n"
                "#include <QObject>\n"
                "#include <QStringList>\n"
                "#include <QVariantMap>\n"
                "#include <qqmlregistration.h>\n\n"
                "class NightLightState : public QObject\n"
                "{\n"
                "    Q_OBJECT\n"
                "    QML_ELEMENT\n\n"
                "    Q_PROPERTY(QVariantMap properties READ properties NOTIFY propertiesChanged)\n\n"
                "public:\n"
                "    explicit NightLightState(QObject *parent = nullptr);\n"
                "    QVariantMap properties() const { return m_properties; }\n\n"
                "public Q_SLOTS:\n"
                "    void onPropertiesChanged(const QString &iface, const QVariantMap &changed, const QStringList &invalidated);\n\n"
                "Q_SIGNALS:\n"
                "    void propertiesChanged();\n\n"
                "private:\n"
                "    void refresh();\n"
                "    QVariantMap m_properties;\n"
                "};\n"
            )
        with open(os.path.join(lib_src_dir, "nightlightstate.cpp"), "w", encoding="utf-8", newline="\n") as fp:
            fp.write(
                "// SPDX-License-Identifier: GPL-3.0-or-later\n"
                '#include "nightlightstate.h"\n\n'
                "#include <QDBusConnection>\n"
                "#include <QDBusMessage>\n"
                "#include <QDBusPendingCallWatcher>\n"
                "#include <QDBusPendingReply>\n\n"
                "using namespace Qt::StringLiterals;\n\n"
                "NightLightState::NightLightState(QObject *parent)\n"
                "    : QObject(parent)\n"
                "{\n"
                "    m_properties = {\n"
                '        {u"available"_s, false},\n'
                '        {u"enabled"_s, false},\n'
                '        {u"running"_s, false},\n'
                '        {u"inhibited"_s, false},\n'
                "    };\n"
                "    QDBusConnection::sessionBus().connect(\n"
                '        u"org.kde.KWin.NightLight"_s,\n'
                '        u"/org/kde/KWin/NightLight"_s,\n'
                '        u"org.freedesktop.DBus.Properties"_s,\n'
                '        u"PropertiesChanged"_s,\n'
                "        this,\n"
                "        SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));\n"
                "    refresh();\n"
                "}\n\n"
                "void NightLightState::refresh()\n"
                "{\n"
                "    QDBusMessage msg = QDBusMessage::createMethodCall(\n"
                '        u"org.kde.KWin.NightLight"_s,\n'
                '        u"/org/kde/KWin/NightLight"_s,\n'
                '        u"org.freedesktop.DBus.Properties"_s,\n'
                '        u"GetAll"_s);\n'
                '    msg << u"org.kde.KWin.NightLight"_s;\n'
                "    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(msg), this);\n"
                "    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {\n"
                "        w->deleteLater();\n"
                "        QDBusPendingReply<QVariantMap> reply = *w;\n"
                "        if (!reply.isValid())\n"
                "            return;\n"
                "        const QVariantMap map = reply.value();\n"
                "        for (auto it = map.cbegin(); it != map.cend(); ++it)\n"
                "            m_properties.insert(it.key(), it.value());\n"
                "        Q_EMIT propertiesChanged();\n"
                "    });\n"
                "}\n\n"
                "void NightLightState::onPropertiesChanged(const QString &iface, const QVariantMap &changed, const QStringList &invalidated)\n"
                "{\n"
                "    Q_UNUSED(invalidated);\n"
                '    if (iface != u"org.kde.KWin.NightLight"_s || changed.isEmpty())\n'
                "        return;\n"
                "    for (auto it = changed.cbegin(); it != changed.cend(); ++it)\n"
                "        m_properties.insert(it.key(), it.value());\n"
                "    Q_EMIT propertiesChanged();\n"
                "}\n"
            )
        with open(os.path.join(lib_src_dir, "pinnedfavoritesmodel.h"), "w", encoding="utf-8", newline="\n") as fp:
            fp.write(
                "// SPDX-License-Identifier: GPL-3.0-or-later\n"
                "#pragma once\n\n"
                "#include <QAbstractListModel>\n"
                "#include <QStringList>\n"
                "#include <QUrl>\n"
                "#include <QVariant>\n"
                "#include <QVector>\n"
                "#include <qqmlregistration.h>\n\n"
                "class PinnedFavoritesModel : public QAbstractListModel\n"
                "{\n"
                "    Q_OBJECT\n"
                "    QML_ELEMENT\n\n"
                "    Q_PROPERTY(QStringList favorites READ favorites WRITE setFavorites NOTIFY favoritesChanged)\n"
                "    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)\n\n"
                "public:\n"
                "    enum Roles {\n"
                "        FavoriteIdRole = Qt::UserRole + 1,\n"
                "        UrlRole,\n"
                "    };\n\n"
                "    struct Entry {\n"
                "        QString name;\n"
                "        QString icon;\n"
                "        QString favoriteId;\n"
                "        QUrl url;\n"
                "    };\n\n"
                "    explicit PinnedFavoritesModel(QObject *parent = nullptr);\n\n"
                "    QStringList favorites() const { return m_favorites; }\n"
                "    void setFavorites(const QStringList &favorites);\n\n"
                "    int rowCount(const QModelIndex &parent = QModelIndex()) const override;\n"
                "    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;\n"
                "    QHash<int, QByteArray> roleNames() const override;\n\n"
                "    Q_INVOKABLE void trigger(int row, const QString &actionId = QString(), const QVariant &argument = QVariant());\n\n"
                "Q_SIGNALS:\n"
                "    void favoritesChanged();\n"
                "    void countChanged();\n\n"
                "private:\n"
                "    void rebuild();\n"
                "    QStringList m_favorites;\n"
                "    QVector<Entry> m_entries;\n"
                "};\n"
            )
        with open(os.path.join(lib_src_dir, "pinnedfavoritesmodel.cpp"), "w", encoding="utf-8", newline="\n") as fp:
            fp.write(
                "// SPDX-License-Identifier: GPL-3.0-or-later\n"
                '#include "pinnedfavoritesmodel.h"\n'
                '#include "launcher.h"\n\n'
                "#include <KIO/ApplicationLauncherJob>\n"
                "#include <KNotificationJobUiDelegate>\n"
                "#include <KService>\n\n"
                "using namespace Qt::StringLiterals;\n\n"
                "PinnedFavoritesModel::PinnedFavoritesModel(QObject *parent)\n"
                "    : QAbstractListModel(parent)\n"
                "{\n"
                "}\n\n"
                "void PinnedFavoritesModel::setFavorites(const QStringList &favorites)\n"
                "{\n"
                "    if (m_favorites == favorites)\n"
                "        return;\n"
                "    m_favorites = favorites;\n"
                "    rebuild();\n"
                "    Q_EMIT favoritesChanged();\n"
                "}\n\n"
                "void PinnedFavoritesModel::rebuild()\n"
                "{\n"
                "    beginResetModel();\n"
                "    m_entries.clear();\n"
                "    for (const QString &raw : std::as_const(m_favorites)) {\n"
                "        QString id = raw.trimmed();\n"
                '        if (id.startsWith(u"applications:"_s))\n'
                '            id = id.mid(QStringLiteral("applications:").size());\n'
                "        if (id.isEmpty())\n"
                "            continue;\n"
                "        KService::Ptr svc = KService::serviceByStorageId(id);\n"
                '        if (!svc && !id.endsWith(u".desktop"_s))\n'
                '            svc = KService::serviceByStorageId(id + u".desktop"_s);\n'
                "        if (!svc || !svc->isApplication() || svc->noDisplay())\n"
                "            continue;\n"
                "        Entry e;\n"
                "        e.name = svc->name();\n"
                '        e.icon = svc->icon().isEmpty() ? u"application-x-executable"_s : svc->icon();\n'
                "        e.favoriteId = svc->storageId();\n"
                "        e.url = QUrl::fromLocalFile(svc->entryPath());\n"
                "        m_entries.append(e);\n"
                "    }\n"
                "    endResetModel();\n"
                "    Q_EMIT countChanged();\n"
                "}\n\n"
                "int PinnedFavoritesModel::rowCount(const QModelIndex &parent) const\n"
                "{\n"
                "    return parent.isValid() ? 0 : m_entries.size();\n"
                "}\n\n"
                "QVariant PinnedFavoritesModel::data(const QModelIndex &index, int role) const\n"
                "{\n"
                "    if (!index.isValid() || index.row() < 0 || index.row() >= m_entries.size())\n"
                "        return {};\n"
                "    const Entry &e = m_entries.at(index.row());\n"
                "    switch (role) {\n"
                "    case Qt::DisplayRole: return e.name;\n"
                "    case Qt::DecorationRole: return e.icon;\n"
                "    case FavoriteIdRole: return e.favoriteId;\n"
                "    case UrlRole: return e.url;\n"
                "    }\n"
                "    return {};\n"
                "}\n\n"
                "QHash<int, QByteArray> PinnedFavoritesModel::roleNames() const\n"
                "{\n"
                "    return {\n"
                '        {Qt::DisplayRole, "display"},\n'
                '        {Qt::DecorationRole, "decoration"},\n'
                '        {FavoriteIdRole, "favoriteId"},\n'
                '        {UrlRole, "url"},\n'
                "    };\n"
                "}\n\n"
                "void PinnedFavoritesModel::trigger(int row, const QString &actionId, const QVariant &argument)\n"
                "{\n"
                "    Q_UNUSED(actionId);\n"
                "    Q_UNUSED(argument);\n"
                "    if (row < 0 || row >= m_entries.size())\n"
                "        return;\n"
                "    Launcher::forgetShellIntegration();\n"
                "    KService::Ptr svc = KService::serviceByStorageId(m_entries.at(row).favoriteId);\n"
                "    if (!svc)\n"
                "        return;\n"
                "    auto *job = new KIO::ApplicationLauncherJob(svc);\n"
                "    job->setUiDelegate(new KNotificationJobUiDelegate(KJobUiDelegate::AutoErrorHandlingEnabled));\n"
                "    job->start();\n"
                "}\n"
            )

    lib_cm = os.path.join(dst, "shell", "lib", "CMakeLists.txt")
    if os.path.exists(lib_cm):
        with open(lib_cm, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace(
            "    src/volumechime.cpp)",
            "    src/volumechime.cpp\n    src/nightlightstate.cpp\n    src/pinnedfavoritesmodel.cpp)",
        )
        with open(lib_cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    qs_backend = os.path.join(dst, "shell", "plasmoids", "org.raye.quicksettings", "contents", "ui", "Backend.qml")
    if os.path.exists(qs_backend):
        with open(qs_backend, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("import org.kde.plasma.workspace.dbus as DBus\n", "")
        old_nl = (
            "    DBus.Properties {\n"
            "        id: nightLight\n"
            "        busType: DBus.BusType.Session\n"
            '        service: "org.kde.KWin.NightLight"\n'
            '        path: "/org/kde/KWin/NightLight"\n'
            '        iface: "org.kde.KWin.NightLight"\n'
            "    }"
        )
        if old_nl in s:
            s = s.replace(old_nl, "    NightLightState {\n        id: nightLight\n    }")
        with open(qs_backend, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    start_backend = os.path.join(dst, "shell", "plasmoids", "org.raye.start", "contents", "ui", "Backend.qml")
    if os.path.exists(start_backend):
        with open(start_backend, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("    Kicker.SimpleFavoritesModel {", "    PinnedFavoritesModel {")
        s = s.replace("        favoritesModel: pinnedModel\n", "")
        with open(start_backend, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    toasts_qml = os.path.join(dst, "shell", "plasmoids", "org.raye.clock", "contents", "ui", "toasts", "Toasts.qml")
    if os.path.exists(toasts_qml):
        with open(toasts_qml, "r", encoding="utf-8") as fp:
            s = fp.read()
        old_inh = (
            "            popups.showInhibitionSummary(settings.lowPriorityHistory ? NotificationManager.Notifications.LowUrgency\n"
            "                                                                     : NotificationManager.Notifications.NormalUrgency,\n"
            "                                         settings.historyBlacklistedApplications, settings.historyBlacklistedServices)"
        )
        if old_inh in s:
            s = s.replace(old_inh, "            popups.showInhibitionSummary()")
        with open(toasts_qml, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)


def rename_tree(dst: str) -> None:
    # First rewrite contents of all text files
    for dirpath, dirnames, filenames in os.walk(dst):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fn in filenames:
            p = os.path.join(dirpath, fn)
            if not is_text_file(p):
                continue
            try:
                with open(p, "r", encoding="utf-8") as fp:
                    data = fp.read()
            except UnicodeDecodeError:
                continue
            updated = replace_brand_tokens(data)
            if updated != data:
                with open(p, "w", encoding="utf-8", newline="\n") as fp:
                    fp.write(updated)

    # Then rename files and directories bottom-up so child renames precede parents
    for dirpath, dirnames, filenames in os.walk(dst, topdown=False):
        for name in filenames + dirnames:
            new_name = replace_brand_tokens(name)
            if new_name != name:
                src_p = os.path.join(dirpath, name)
                dst_p = os.path.join(dirpath, new_name)
                if not os.path.exists(dst_p):
                    os.rename(src_p, dst_p)


def main() -> int:
    parser = argparse.ArgumentParser(description="Port & rebrand Raye UI + shell + style to Yuno OS")
    parser.add_argument("--src", required=True, help="Upstream Raye-Linux/theme checkout")
    parser.add_argument("--dst", required=True, help="Output ported tree")
    args = parser.parse_args()

    if os.path.exists(args.dst):
        shutil.rmtree(args.dst)
    os.makedirs(args.dst, exist_ok=True)

    def ignore_tests(_d: str, names: list[str]) -> list[str]:
        return [n for n in names if n in SKIP_DIRS]

    for sub in BUILD_SUBTREES:
        src_sub = os.path.join(args.src, sub)
        if os.path.exists(src_sub):
            shutil.copytree(src_sub, os.path.join(args.dst, sub), symlinks=True, ignore=ignore_tests)

    # Copy top-level scripts/files needed by CMake if any exist
    apply_trixie_and_yuno_fixes(args.dst)
    rename_tree(args.dst)
    print(f"Ported and rebranded Yuno UI tree -> {args.dst}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
