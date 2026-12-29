#!/usr/bin/env python3
"""Port & rebrand Raye-Linux/{archive,files,settings} cleanly to Yuno OS."""
import argparse
import os
import re
import shutil
from pathlib import Path

TEXT_EXTENSIONS = {
    ".cpp", ".h", ".c", ".cc", ".hpp", ".qml", ".js", ".mjs", ".json", ".xml", ".ui",
    ".kcfg", ".kcfgc", ".cmake", ".txt", ".sh", ".py", ".service", ".socket", ".timer",
    ".target", ".path", ".desktop", ".directory", ".menu", ".colors", ".theme", ".conf",
    ".ini", ".upd", ".in", ".themerc", ".po", ".pot", ".svg", ".md", ".css", ".policy",
    ".rules", ".portal", ".zsh", ".categories", ".preinst", ".postinst", ".prerm", ".postrm",
    ".install",
}

TEXT_BASENAMES = {
    "CMakeLists.txt", "qmldir", "portals.conf", "raye-device-portal", "yuno-device-portal",
    "raye-is-system-dm", "raye-session-guard", "raye-pin", "systemsettings", "kcmshell6",
    "device-portal", "control", "rules", "copyright", "changelog",
}

LIBEXEC_HELPERS = {"signin-background", "desktop-session", "desktop-restore", "dms-setup"}

PRESERVE_RE = re.compile(r"\b(grayed|extrayendo)\b", re.IGNORECASE)


def is_text_file(path: str) -> bool:
    base = os.path.basename(path)
    _, ext = os.path.splitext(base)
    return (
        base in TEXT_BASENAMES
        or ext.lower() in TEXT_EXTENSIONS
        or (base in LIBEXEC_HELPERS and Path(path).parts[-3:-1] == ("data", "libexec"))
    )


def replace_brand_tokens(text: str) -> str:
    kept: list[str] = []

    def _hold(m: re.Match) -> str:
        kept.append(m.group(0))
        return f"\x00YUNO_KEEP_{len(kept) - 1}\x00"

    text = PRESERVE_RE.sub(_hold, text)
    text = text.replace("techoraye", "yuno-os")
    text = text.replace("https://rayelinux.com", "https://github.com/yuno336/yuno-os")
    text = text.replace("rayelinux.com", "github.com/yuno336/yuno-os")
    text = text.replace("Raye Linux", "Yuno OS")
    text = text.replace("raye-eye", "yuno-logo")
    text = re.sub(r"RAYE", "YUNO", text)
    text = re.sub(r"Raye", "Yuno", text)
    text = re.sub(r"raye", "yuno", text)
    for i, orig in enumerate(kept):
        text = text.replace(f"\x00YUNO_KEEP_{i}\x00", orig)
    return text


def patch_files(dst: str) -> None:
    cm = os.path.join(dst, "CMakeLists.txt")
    if os.path.exists(cm):
        with open(cm, "r", encoding="utf-8") as fp:
            s = fp.read()
        # Debian Trixie ships BalooWidgets 25.04.x while upstream checked >= 25.12.0
        s = s.replace("find_package(KF6BalooWidgets ${BALOO_WIDGETS_VERSION})", "find_package(KF6BalooWidgets REQUIRED)")
        s = s.replace("add_subdirectory(doc)", "# add_subdirectory(doc) -- omitted on Yuno OS")
        s = s.replace("add_subdirectory(appiumtests)", "# add_subdirectory(appiumtests)")
        with open(cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # The tab strip lives in the title bar but QTabWidget still moves it
    # to (0, 0) during page layout. Restore it before Qt paints that frame.
    title = os.path.join(dst, "src", "raye", "titlebar", "titlebar.cpp")
    if os.path.isfile(title):
        with open(title, encoding="utf-8") as fp:
            s = fp.read()
        deferred = "QTimer::singleShot(0, this, &TitleBar::relayout);"
        if s.count(deferred) != 1:
            raise ValueError("Unexpected Explorer title bar layout handler")
        s = s.replace(deferred, "relayout();")
        s = s.replace("#include <QTabBar>", "#include <QScopedValueRollback>\n#include <QTabBar>")
        s = s.replace("void TitleBar::relayout()\n{", '''void TitleBar::relayout()
{
    if (m_relayoutActive) {
        return;
    }
    const QScopedValueRollback<bool> guard(m_relayoutActive, true);''')
        with open(title, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)
        header = os.path.join(os.path.dirname(title), "titlebar.h")
        with open(header, encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("    void relayout();", "    void relayout();\n    bool m_relayoutActive = false;")
        with open(header, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    tabs = os.path.join(dst, "src", "dolphintabwidget.cpp")
    if os.path.isfile(tabs):
        with open(tabs, encoding="utf-8") as fp:
            s = fp.read()
        entry = "QIcon rayeTabIcon(const QUrl &url)\n{"
        s = s.replace(entry, entry + """
    if (url == Raye::Pages::PageHost::homeUrl()) {
        return QIcon::fromTheme(QStringLiteral("starred"));
    }""")
        with open(tabs, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    desktop = os.path.join(dst, "src", "org.kde.dolphin.desktop")
    if os.path.exists(desktop):
        with open(desktop, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace("Name=Files\n", "Name=Yuno Explorer\n")
        with open(desktop, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    main_cpp = os.path.join(dst, "src", "main.cpp")
    if os.path.exists(main_cpp):
        with open(main_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace('i18nd("raye-files", "Files")', 'i18nd("raye-files", "Yuno Explorer")')
        s = s.replace('i18nd("raye-files", "Files, based on Dolphin")', 'i18nd("raye-files", "Yuno Explorer, based on Dolphin")')
        with open(main_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # Qt 6.8 compatibility: QQuickWidget::loadFromModule & QQuickWidget::setInitialProperties were added in Qt 6.9
    aw_cpp = os.path.join(dst, "src", "raye", "archive", "archivewizards.cpp")
    if os.path.exists(aw_cpp):
        with open(aw_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        if "#include <QQmlComponent>" not in s:
            s = s.replace("#include <QQuickWidget>", "#include <QQuickWidget>\n#include <QQmlComponent>")
        s = s.replace(
            '    view->loadFromModule("org.raye.files", type);',
            '    {\n'
            '        auto *comp = new QQmlComponent(view->engine(), view);\n'
            '        comp->loadFromModule("org.raye.files", type);\n'
            '        QObject *obj = comp->isReady() ? comp->create() : nullptr;\n'
            '        view->setContent(comp->url(), comp, obj);\n'
            '    }',
        )
        with open(aw_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    qh_cpp = os.path.join(dst, "src", "raye", "jobs", "quickhost.cpp")
    if os.path.exists(qh_cpp):
        with open(qh_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        if "#include <QQmlComponent>" not in s:
            s = s.replace("#include <QQuickWidget>", "#include <QQuickWidget>\n#include <QQmlComponent>")
        s = s.replace(
            '    view->loadFromModule("org.raye.files", type);',
            '    {\n'
            '        auto *comp = new QQmlComponent(view->engine(), view);\n'
            '        comp->loadFromModule("org.raye.files", type);\n'
            '        QObject *obj = comp->isReady() ? comp->create() : nullptr;\n'
            '        view->setContent(comp->url(), comp, obj);\n'
            '    }',
        )
        with open(qh_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    sf_cpp = os.path.join(dst, "src", "raye", "share", "shareflyout.cpp")
    if os.path.exists(sf_cpp):
        with open(sf_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        if "#include <QQmlComponent>" not in s:
            s = s.replace("#include <QQuickWidget>", "#include <QQuickWidget>\n#include <QQmlComponent>")
        old_sf = (
            '    m_view->setInitialProperties({\n'
            '        {QStringLiteral("shareModel"), QVariant::fromValue<QObject *>(m_model)},\n'
            '        {QStringLiteral("purposeModel"), QVariant::fromValue<QObject *>(m_purpose.data())},\n'
            '        {QStringLiteral("width"), sheetWidth - 2 * padding()},\n'
            '    });\n'
            '    m_view->loadFromModule("org.raye.files", "ShareSheet");'
        )
        new_sf = (
            '    {\n'
            '        auto *comp = new QQmlComponent(m_view->engine(), m_view.data());\n'
            '        comp->loadFromModule("org.raye.files", "ShareSheet");\n'
            '        QObject *obj = comp->isReady() ? comp->createWithInitialProperties({\n'
            '            {QStringLiteral("shareModel"), QVariant::fromValue<QObject *>(m_model)},\n'
            '            {QStringLiteral("purposeModel"), QVariant::fromValue<QObject *>(m_purpose.data())},\n'
            '            {QStringLiteral("width"), sheetWidth - 2 * padding()},\n'
            '        }) : nullptr;\n'
            '        m_view->setContent(comp->url(), comp, obj);\n'
            '    }'
        )
        if old_sf in s:
            s = s.replace(old_sf, new_sf)
        with open(sf_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    # KF6/KIO 6.13 compatibility: DeleteNoTrashAvailable was introduced in KIO 6.15
    ask_cpp = os.path.join(dst, "src", "raye", "jobs", "askuserlogic.cpp")
    if os.path.exists(ask_cpp):
        with open(ask_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        if "#include <kio_version.h>" not in s:
            s = s.replace("#include <KConfigGroup>", "#include <KConfigGroup>\n#include <kio_version.h>")
        s = s.replace(
            "    case KIO::AskUserActionInterface::DeleteNoTrashAvailable:\n        return true;",
            "#if KIO_VERSION >= QT_VERSION_CHECK(6, 15, 0)\n    case KIO::AskUserActionInterface::DeleteNoTrashAvailable:\n#endif\n        return true;",
        )
        old_q = (
            "    case KIO::AskUserActionInterface::DeleteNoTrashAvailable:\n"
            '        q.question = i18ncp("@info",\n'
            '                            "This item can\'t be moved to the Recycle Bin. Do you want to permanently delete it?",\n'
            '                            "These %1 items can\'t be moved to the Recycle Bin. Do you want to permanently delete them?",\n'
            "                            count);\n"
            "        break;"
        )
        if old_q in s:
            s = s.replace(old_q, f"#if KIO_VERSION >= QT_VERSION_CHECK(6, 15, 0)\n{old_q}\n#endif")
        with open(ask_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)


def patch_settings(dst: str) -> None:
    root = Path(dst)
    # Keep related Settings links only when their target exists in Yuno's layout.
    nav = root / "src/qml/ui/NavCard.qml"
    s = nav.read_text(encoding="utf-8")
    s = s.replace("    clickable: true", '    visible: target === "" || Router.resolve(target) !== ""\n    clickable: true')
    nav.write_text(s, encoding="utf-8", newline="\n")

    themes = root / "src/qml/pages/personalization/ThemesPage.qml"
    if themes.is_file():
        s = themes.read_text(encoding="utf-8")
        s = re.sub(r'"(?:Raye|Yuno) violet"', '"Windows blue"', s)
        themes.write_text(s, encoding="utf-8", newline="\n")

    appearance = root / "src/backends/appearance.cpp"
    s = appearance.read_text(encoding="utf-8")
    # The pinned source uses RGB components for the fallback and hex for swatch 0.
    s = re.sub(r"(#|0x)7b3cff\b", r"\g<1>0078D7", s, flags=re.IGNORECASE)
    s = re.sub(r"\b0x7b,\s*0x3c,\s*0xff\b", "0x00, 0x78, 0xD7", s, flags=re.IGNORECASE)
    s = re.sub(r"\b(?:raye|yuno)Violet\b", "yunoBlue", s)
    appearance_header = appearance.with_suffix(".h")
    header_text = appearance_header.read_text(encoding="utf-8")
    header_text = header_text.replace("Raye violet first", "Windows blue first")
    if "#include <KConfigWatcher>" not in header_text:
        header_text = header_text.replace("#include <KConfigGroup>", "#include <KConfigGroup>\n#include <KConfigWatcher>", 1)
    constructor = "AppearanceSettings::AppearanceSettings("
    start = s.index(constructor)
    opening = s.index("{", start)
    for member, config in (
        ("m_configWatcher", "globals()"),
        ("m_yunoWatcher", 'KSharedConfig::openConfig(QStringLiteral("yunorc"))'),
    ):
        if f"KConfigWatcher::Ptr {member};" not in header_text:
            header_text = header_text.replace("private:", f"private:\n    KConfigWatcher::Ptr {member};", 1)
        if f"{member} =" not in s:
            s = s[:opening + 1] + f"""
    {member} = KConfigWatcher::create({config});
    connect({member}.data(), &KConfigWatcher::configChanged, this,
            [this] {{ Q_EMIT changed(); }});
""" + s[opening + 1:]
    appearance_header.write_text(header_text, encoding="utf-8", newline="\n")
    # Plasma 6.3 updates Colors:Selection but leaves the Yuno default
    # General/AccentColor visible through the system configuration layer.
    manual = '    g.writeEntry("accentColorFromWallpaper", false, KConfig::Notify);'
    manual_color = manual + '\n    g.writeEntry("AccentColor", color, KConfig::Notify);'
    if manual_color not in s:
        s = s.replace(manual, manual_color, 1)
    s = s.replace('    if (accent.isValid())',
                  '    if (!general.readEntry("accentColorFromWallpaper", false) && accent.isValid())', 1)
    # Preserve the visible wallpaper accent when switching Automatic -> Manual.
    old_auto = """void AppearanceSettings::setAccentFromWallpaper(bool automatic)
{
    KConfigGroup g = globals()->group(QStringLiteral("General"));
    g.writeEntry("accentColorFromWallpaper", automatic, KConfig::Notify);
    globals()->sync();
    // back to manual: the colour shown now stays
    if (!automatic)
        applyAccent(accentColor());
    Q_EMIT changed();
}"""
    new_auto = """void AppearanceSettings::setAccentFromWallpaper(bool automatic)
{
    const QColor current = accentColor();
    KConfigGroup g = globals()->group(QStringLiteral("General"));
    g.writeEntry("accentColorFromWallpaper", automatic, KConfig::Notify);
    globals()->sync();
    // back to manual: the colour shown now stays
    if (!automatic && current.isValid())
        applyAccent(current);
    Q_EMIT changed();
}"""
    if old_auto in s:
        s = s.replace(old_auto, new_auto, 1)
    appearance.write_text(s, encoding="utf-8", newline="\n")

    accessibility = root / "src/backends/accessibility.cpp"
    s = accessibility.read_text(encoding="utf-8")
    anchor = "void ColorFilterSettings::reload()"
    s = s.replace(anchor, """bool ColorFilterSettings::supported() const
{
    QDBusMessage request = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"),
        QStringLiteral("org.kde.kwin.Effects"), QStringLiteral("isEffectSupported"));
    request << QStringLiteral("colorblindnesscorrection");
    const auto reply = QDBusConnection::sessionBus().call(request, QDBus::Block, 500);
    return reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()
        && reply.arguments().constFirst().toBool();
}

""" + anchor, 1)
    accessibility.write_text(s, encoding="utf-8", newline="\n")
    header = accessibility.with_suffix(".h")
    s = header.read_text(encoding="utf-8")
    offset = s.index("class ColorFilterSettings")
    head, tail = s[:offset], s[offset:]
    tail = tail.replace("    QML_ELEMENT", "    QML_ELEMENT\n    Q_PROPERTY(bool supported READ supported CONSTANT)", 1)
    tail = tail.replace("    bool enabled() const;", "    bool supported() const;\n    bool enabled() const;", 1)
    header.write_text(head + tail, encoding="utf-8", newline="\n")

    features = root / "src/backends/optionalfeatures.cpp"
    s = features.read_text(encoding="utf-8")
    lines = s.splitlines(keepends=True)
    s = "".join(line for line in lines if '{QStringLiteral("kernel"), {},' not in line)
    for lang in ("fr", "es", "de"):
        s = s.replace(f'QStringLiteral("language-pack-{lang}"), QStringLiteral("language-pack-kde-{lang}"), ', "")
    s = s.replace("Menus, spelling and the dictionary in this language", "Spelling Dictionary")
    s = s.replace('QStringLiteral("yuno-gaming")', 'QStringLiteral("gamemode"), QStringLiteral("mangohud")')
    s = s.replace('QStringLiteral("yuno-windows-apps")', 'QStringLiteral("wine"), QStringLiteral("winetricks")')
    features.write_text(s, encoding="utf-8", newline="\n")

    cm = os.path.join(dst, "CMakeLists.txt")
    if os.path.exists(cm):
        with open(cm, "r", encoding="utf-8") as fp:
            s = fp.read()
        # Do not ship Ubuntu PPA apt keys in Debian Trixie
        s = s.replace(
            "install(FILES data/apt/duxlabs-ppa.asc DESTINATION ${KDE_INSTALL_DATADIR}/raye-settings)\n",
            "",
        )
        s = s.replace(
            "    KF6::KCMUtilsQuick KF6::Screen KF6::PulseAudioQt PK::packagekitqt6 PkgConfig::Flatpak crypt)",
            "    KF6::KCMUtilsQuick KF6::Screen KF6::PulseAudioQt PK::packagekitqt6 PkgConfig::Flatpak crypt)\n"
            'if(KF6Screen_VERSION VERSION_GREATER_EQUAL "6.4.0")\n'
            "    target_compile_definitions(raye-settings-core PUBLIC YUNO_HAVE_KSCREEN_CUSTOM_MODES=1)\n"
            "endif()",
        )
        with open(cm, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    bt_cpp = os.path.join(dst, "src", "backends", "bluetooth.cpp")
    if os.path.exists(bt_cpp):
        with open(bt_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace(
            "#include <BluezQt/Battery>\n",
            "#if __has_include(<BluezQt/Battery>)\n"
            "#include <BluezQt/Battery>\n"
            "#define YUNO_HAVE_BLUEZQT_BATTERY 1\n"
            "#elif __has_include(<bluezqt/battery.h>)\n"
            "#include <bluezqt/battery.h>\n"
            "#define YUNO_HAVE_BLUEZQT_BATTERY 1\n"
            "#else\n"
            "#define YUNO_HAVE_BLUEZQT_BATTERY 0\n"
            "#endif\n",
        )
        s = s.replace(
            "    case BatteryRole:\n        return d->battery() ? d->battery()->percentage() : -1;",
            "    case BatteryRole:\n#if YUNO_HAVE_BLUEZQT_BATTERY\n        return d->battery() ? d->battery()->percentage() : -1;\n#else\n        return -1;\n#endif",
        )
        old_bt_conn = (
            "        if (d->battery())\n"
            "            connect(d->battery().data(), &BluezQt::Battery::percentageChanged, this, &BluetoothSettings::refresh, Qt::UniqueConnection);"
        )
        if old_bt_conn in s:
            s = s.replace(old_bt_conn, f"#if YUNO_HAVE_BLUEZQT_BATTERY\n{old_bt_conn}\n#endif")
        with open(bt_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    disp_cpp = os.path.join(dst, "src", "backends", "display.cpp")
    if os.path.exists(disp_cpp):
        with open(disp_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        old_cm = (
            "        if (o->capabilities().testFlag(Output::Capability::CustomModes)) {\n"
            "            auto custom = o->customModes();\n"
            "            KScreen::ModeInfo info;\n"
            "            info.size = size;\n"
            "            info.refreshRate = float(hz);\n"
            "            info.flags = KScreen::ModeInfo::Flags(KScreen::ModeInfo::Flag::Custom) | KScreen::ModeInfo::Flag::ReducedBlanking;\n"
            "            custom.append(info);\n"
            "            o->setCustomModes(custom);\n"
            "        }"
        )
        if old_cm in s:
            s = s.replace(old_cm, f"#ifdef YUNO_HAVE_KSCREEN_CUSTOM_MODES\n{old_cm}\n#endif")
        with open(disp_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    nl_cpp = os.path.join(dst, "src", "backends", "nightlight.cpp")
    if os.path.exists(nl_cpp):
        with open(nl_cpp, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace(
            '    return QTime::fromString(text.trimmed(), QStringLiteral("H:mm"));',
            '    QTime t = QTime::fromString(text.trimmed(), QStringLiteral("H:mm"));\n'
            '    if (!t.isValid())\n'
            '        t = QTime::fromString(text.trimmed(), Qt::ISODate);\n'
            '    return t;',
        )
        s = s.replace(
            'group.writeEntry(QStringLiteral("SunsetStart"), QTime(21, 0), KConfig::Notify);',
            'group.writeEntry(QStringLiteral("SunsetStart"), QStringLiteral("21:00:00"), KConfig::Notify);',
        )
        s = s.replace(
            'group.writeEntry(QStringLiteral("SunriseStart"), QTime(7, 0), KConfig::Notify);',
            'group.writeEntry(QStringLiteral("SunriseStart"), QStringLiteral("07:00:00"), KConfig::Notify);',
        )
        s = s.replace(
            'return scheduleGroup().readEntry(QStringLiteral("SunsetStart"), QTime(21, 0)).toString(QStringLiteral("HH:mm"));',
            'const QTime t = parseTime(scheduleGroup().readEntry(QStringLiteral("SunsetStart"), QStringLiteral("21:00:00")));\n'
            '    return (t.isValid() ? t : QTime(21, 0)).toString(QStringLiteral("HH:mm"));',
        )
        s = s.replace(
            'writeSchedule(QStringLiteral("SunsetStart"), t);',
            'writeSchedule(QStringLiteral("SunsetStart"), t.toString(Qt::ISODate));',
        )
        s = s.replace(
            'return scheduleGroup().readEntry(QStringLiteral("SunriseStart"), QTime(7, 0)).toString(QStringLiteral("HH:mm"));',
            'const QTime t = parseTime(scheduleGroup().readEntry(QStringLiteral("SunriseStart"), QStringLiteral("07:00:00")));\n'
            '    return (t.isValid() ? t : QTime(7, 0)).toString(QStringLiteral("HH:mm"));',
        )
        s = s.replace(
            'writeSchedule(QStringLiteral("SunriseStart"), t);',
            'writeSchedule(QStringLiteral("SunriseStart"), t.toString(Qt::ISODate));',
        )
        with open(nl_cpp, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)

    relay = os.path.join(dst, "data", "systemsettings")
    if os.path.exists(relay):
        with open(relay, "r", encoding="utf-8") as fp:
            s = fp.read()
        s = s.replace(
            "exec raye-taskmanager",
            "command -v yuno-taskmanager >/dev/null && exec yuno-taskmanager || exec konsole -e top",
        )
        with open(relay, "w", encoding="utf-8", newline="\n") as fp:
            fp.write(s)


def rename_and_rebrand(dst: str, skip_dirs: set[str]) -> None:
    for dirpath, dirnames, filenames in os.walk(dst):
        dirnames[:] = [d for d in dirnames if d not in skip_dirs]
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
            if "#DEBHELPER#" in updated:
                updated = updated.replace("#DEBHELPER#\n", "").replace("#DEBHELPER#", "")
            if updated != data:
                with open(p, "w", encoding="utf-8", newline="\n") as fp:
                    fp.write(updated)

    for dirpath, dirnames, filenames in os.walk(dst, topdown=False):
        for name in filenames + dirnames:
            new_name = replace_brand_tokens(name)
            if new_name != name:
                src_p = os.path.join(dirpath, name)
                dst_p = os.path.join(dirpath, new_name)
                if not os.path.exists(dst_p):
                    os.rename(src_p, dst_p)


def main() -> int:
    parser = argparse.ArgumentParser(description="Port & rebrand Raye archive/files/settings to Yuno OS")
    parser.add_argument("--target", required=True, choices=("archive", "files", "settings"))
    parser.add_argument("--src", required=True)
    parser.add_argument("--dst", required=True)
    args = parser.parse_args()

    skip_by_target = {
        "archive": {".git", "tests", "bench", "fuzz", "__pycache__"},
        "files": {".git", "appiumtests", "doc", "tests", "__pycache__"},
        "settings": {".git", "tests", "__pycache__"},
    }
    skip = skip_by_target[args.target]

    if os.path.exists(args.dst):
        shutil.rmtree(args.dst)

    def _ignore(_d: str, names: list[str]) -> list[str]:
        return [n for n in names if n in skip]

    shutil.copytree(args.src, args.dst, symlinks=True, ignore=_ignore)

    if args.target == "files":
        patch_files(args.dst)
    elif args.target == "settings":
        patch_settings(args.dst)

    rename_and_rebrand(args.dst, skip)
    print(f"Ported {args.target} -> {args.dst}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
