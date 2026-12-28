// SPDX-License-Identifier: GPL-3.0-or-later

#include "desktopmenu.h"
#include "menumodel.h"

#include <KConfigGroup>
#include <KConfigLoader>
#include <KConfig>
#include <Plasma/Corona>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDebug>
#include <QProcess>
#include <QThreadPool>
#include <QTemporaryFile>
#include <QTimer>
#include <KDirNotify>
#include <KLocalizedString>
#include <KNewFileMenu>
#include <KNotificationJobUiDelegate>
#include <KPluginFactory>
#include <KTerminalLauncherJob>
#include <Plasma/Containment>

#include <QCoreApplication>
#include <QAction>
#include <QActionEvent>
#include <QActionGroup>
#include <QIcon>
#include <QMenu>
#include <QProxyStyle>
#include <QStandardPaths>

#include <algorithm>
#include <functional>

using namespace Qt::StringLiterals;

K_PLUGIN_CLASS_WITH_JSON(DesktopMenu, "metadata.json")

// the settings View and Sort by read
static const QStringList s_folderKeys = {u"iconSize"_s, u"sortMode"_s, u"filterMode"_s, u"filterPattern"_s};

DesktopMenu::DesktopMenu(QObject *parent, const QVariantList &args)
    : Plasma::ContainmentActions(parent, args)
{
}

DesktopMenu::~DesktopMenu()
{
    clear();
}

void DesktopMenu::clear()
{
    m_actions.clear();
    // a menu still on screen keeps its actions until it closes
    for (const QPointer<QMenu> &menu : std::as_const(m_menus)) {
        if (menu)
            menu->deleteLater();
    }
    m_menus.clear();
    if (m_holder) {
        m_holder->deleteLater();
        m_holder = nullptr;
    }
}

QVariantMap DesktopMenu::folderValues() const
{
    Plasma::Containment *c = const_cast<DesktopMenu *>(this)->containment();
    KConfigLoader *scheme = c ? c->configScheme() : nullptr;
    if (!scheme)
        return {};
    QVariantMap values;
    for (const QString &key : s_folderKeys) {
        if (KConfigSkeletonItem *item = scheme->findItemByName(key))
            values.insert(key, item->property());
    }
    return values;
}

bool DesktopMenu::applyFolderValues(const QVariantMap &values)
{
    Plasma::Containment *c = containment();
    KConfigLoader *scheme = c ? c->configScheme() : nullptr;
    if (!scheme || values.isEmpty())
        return false;
    for (auto it = values.cbegin(); it != values.cend(); ++it) {
        if (!scheme->findItemByName(it.key()))
            return false;
    }
    for (auto it = values.cbegin(); it != values.cend(); ++it)
        scheme->findItemByName(it.key())->setProperty(it.value());
    // save() tells the Folder view, which applies the change at once
    scheme->save();
    Q_EMIT c->configNeedsSaving();
    return true;
}

QUrl DesktopMenu::folderUrl() const
{
    Plasma::Containment *c = const_cast<DesktopMenu *>(this)->containment();
    KConfigLoader *scheme = c ? c->configScheme() : nullptr;
    if (KConfigSkeletonItem *item = scheme ? scheme->findItemByName(u"url"_s) : nullptr) {
        const QUrl url = QUrl::fromUserInput(item->property().toString());
        if (url.isValid() && !url.isEmpty())
            return url;
    }
    return QUrl(u"desktop:/"_s);
}

QString DesktopMenu::localFolder() const
{
    const QUrl url = folderUrl();
    if (url.isLocalFile())
        return url.toLocalFile();
    return QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
}

static void fill(QMenu *menu, QList<QAction *> *flat, QObject *holder, const QList<YunoMenu::Entry> &entries,
                 const std::function<QAction *(const YunoMenu::Entry &)> &make)
{
    QActionGroup *group = nullptr;
    for (const YunoMenu::Entry &e : entries) {
        QAction *a = make(e);
        if (!a)
            continue;
        if (e.exclusive) {
            if (!group) {
                group = new QActionGroup(holder);
                group->setExclusive(true);
            }
            group->addAction(a);
        } else if (e.separator) {
            group = nullptr;
        }
        if (menu)
            menu->addAction(a);
        else
            flat->append(a);
    }
}

static Plasma::Containment *trayFor(Plasma::Containment *panel)
{
    if (!panel)
        return nullptr;
    for (auto *applet : panel->applets()) {
        const auto id = applet->config().readEntry(u"SystrayContainmentId"_s, 0u);
        if (id && panel->corona()) {
            for (auto *box : panel->corona()->containments()) {
                if (box->id() == id)
                    return box;
            }
        }
    }
    return nullptr;
}

static const QString keyboardId = u"org.yuno.touchkeyboard"_s;

static QDBusMessage kwinCall(const QString &path, const QString &interface, const QString &method)
{
    return QDBusMessage::createMethodCall(u"org.kde.KWin"_s, path, interface, method);
}

static void arrangeWindows(const QString &mode)
{
    // Window geometry is owned by KWin on Wayland.
    auto *file = new QTemporaryFile(QCoreApplication::instance());
    if (!file->open()) {
        delete file;
        return;
    }
    file->write(uR"JS(
        const mode = "%1";
        const windows = workspace.windowList().filter(w =>
            w.normalWindow && w.resizeable && !w.skipTaskbar && !w.minimized &&
            !w.fullScreen && w.output === workspace.activeScreen &&
            (w.onAllDesktops || w.desktops.includes(workspace.currentDesktop)) &&
            (!w.activities.length || w.activities.includes(workspace.currentActivity)));
        windows.forEach((w, i) => {
            const a = workspace.clientArea(KWin.MaximizeArea, w);
            const n = windows.length;
            const cols = mode === "side-by-side" ? n : 1;
            const rows = mode === "stacked" ? n : 1;
            const step = mode === "cascade" ? Math.min(30, Math.floor(Math.min(a.width, a.height) / (2 * n))) : 0;
            const width = Math.floor(a.width / cols) - step * (n - 1);
            const height = Math.floor(a.height / rows) - step * (n - 1);
            w.setMaximize(false, false);
            w.frameGeometry = {x: a.x + i * (cols > 1 ? width : step),
                               y: a.y + i * (rows > 1 ? height : step), width, height};
        });
    )JS"_s.arg(mode).toUtf8());
    file->close();
    const QString name = file->fileName();
    auto load = kwinCall(u"/Scripting"_s, u"org.kde.kwin.Scripting"_s, u"loadScript"_s);
    load << name << name;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(load), file);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, file, [file, name](QDBusPendingCallWatcher *pending) {
        const QDBusPendingReply<int> result = *pending;
        if (result.isError() || result.value() < 0) {
            file->deleteLater();
            return;
        }
        const auto run = kwinCall(u"/Scripting/Script%1"_s.arg(result.value()), u"org.kde.kwin.Script"_s, u"run"_s);
        QDBusConnection::sessionBus().send(run);
        QTimer::singleShot(3000, file, [file, name] {
            auto unload = kwinCall(u"/Scripting"_s, u"org.kde.kwin.Scripting"_s, u"unloadScript"_s);
            unload << name;
            QDBusConnection::sessionBus().send(unload);
            file->deleteLater();
        });
    });
}

class PanelMenuStyle final : public QProxyStyle
{
public:
    int styleHint(StyleHint hint, const QStyleOption *option, const QWidget *widget,
                  QStyleHintReturn *data) const override
    {
        if (hint == SH_UnderlineShortcut)
            return 0;
        return QProxyStyle::styleHint(hint, option, widget, data);
    }

    int pixelMetric(PixelMetric metric, const QStyleOption *option, const QWidget *widget) const override
    {
        if (metric == PM_SmallIconSize)
            return 16;
        return QProxyStyle::pixelMetric(metric, option, widget);
    }
};

static void stylePanelMenu(QMenu *menu, bool submenu = false)
{
    auto *style = new PanelMenuStyle;
    style->setParent(menu);
    menu->setStyle(style);
    menu->setMinimumWidth(submenu ? 252 : 313);
    menu->setStyleSheet(uR"QSS(
        QMenu { background: #2B2B2B; color: #FFFFFF; border: 1px solid #A0A0A0;
                border-radius: 0px; padding: 8px 0px 9px; font-size: 12px; font-weight: normal; }
        QMenu::item { min-height: 26px; padding: 3px 28px 3px 14px; font-weight: normal; background: transparent; }
        QMenu::item:selected { background: #414141; color: #FFFFFF; }
        QMenu::item:disabled { color: #7A7A7A; }
        QMenu::separator { height: 1px; background: #808080; margin: 4px 10px; }
        QMenu::icon { left: 10px; }
        QMenu::indicator { width: 12px; height: 12px; left: 12px; }
        QMenu::indicator:unchecked { image: none; border: none; }
        QMenu::indicator:checked { image: url(:/yuno/desktopmenu/check.svg); }
        QMenu::right-arrow { right: 8px; }
    )QSS"_s);
}

// Plasma owns the outer menu. Identify it by the first panel action while
// Plasma assembles it, before Qt calculates the popup geometry.
class PanelMenuFilter final : public QObject
{
public:
    explicit PanelMenuFilter(QAction *first) : QObject(first)
    {
        QCoreApplication::instance()->installEventFilter(this);
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() == QEvent::ActionAdded && static_cast<QActionEvent *>(event)->action() == parent()) {
            if (auto *menu = qobject_cast<QMenu *>(object)) {
                QCoreApplication::instance()->removeEventFilter(this);
                stylePanelMenu(menu);
            }
        }
        return false;
    }
};

void DesktopMenu::build()
{
    clear();
    m_holder = new QObject(this);

    Plasma::Containment *c = containment();
    const YunoMenu::Kind kind = c ? YunoMenu::kindFor(c->containmentType(), c->formFactor()) : YunoMenu::Kind::None;
    const auto folder = YunoMenu::FolderSettings::fromMap(kind == YunoMenu::Kind::Desktop ? folderValues() : QVariantMap{});
    const QList<YunoMenu::Entry> entries = YunoMenu::entries(kind, folder);

    KConfig config(u"yunoshellrc"_s, KConfig::CascadeConfig);
    const KConfigGroup bar(&config, u"Taskbar"_s);
    std::function<QAction *(const YunoMenu::Entry &)> make = [&](const YunoMenu::Entry &e) -> QAction * {
        if (e.separator) {
            auto *sep = new QAction(m_holder);
            sep->setSeparator(true);
            return sep;
        }
        if (e.newMenu) {
            if (!m_newMenu) {
                m_newMenu = new KNewFileMenu(this);
                m_newMenu->setModal(false);
            }
            m_newMenu->setObjectName(e.id);
            m_newMenu->setText(e.text);
            m_newMenu->setIcon(QIcon::fromTheme(e.icon));
            m_newMenu->setWorkingDirectory(folderUrl());
            m_newMenu->checkUpToDate();
            return m_newMenu;
        }
        const bool settings = e.id == u"taskbar-settings"_s;
        const QIcon icon = settings
            ? QIcon::fromTheme(u"org.yuno.settings"_s, QIcon(u":/yuno/desktopmenu/settings-solid.svg"_s))
            : QIcon::fromTheme(e.icon);
        auto *a = new QAction(icon, e.text, m_holder);
        if (settings)
            a->setIconVisibleInMenu(true);
        if (kind == YunoMenu::Kind::Panel) {
            // KDE can assign accelerators again when the menu opens.
            const auto stripMnemonic = [a] {
                QString text = a->text();
                if (text.contains(u'&'))
                    a->setText(text.remove(u'&'));
            };
            stripMnemonic();
            connect(a, &QAction::changed, a, stripMnemonic);
        }
        a->setObjectName(e.id);
        a->setCheckable(e.checkable);
        a->setChecked(e.checked);
        a->setEnabled(e.enabled);
        if (e.id.startsWith(u"search-"_s)) {
            a->setChecked(e.id.mid(7) == bar.readEntry(u"Search"_s, u"box"_s));
        } else if (e.id == u"task-view"_s) {
            a->setChecked(bar.readEntry(u"TaskView"_s, true));
        } else if (e.id == u"touch-keyboard"_s) {
            auto *tray = trayFor(c);
            a->setEnabled(tray != nullptr);
            a->setChecked(tray && tray->config().group(u"General"_s).readEntry(u"shownItems"_s, QStringList()).contains(keyboardId));
        } else if (e.id == u"lock-taskbar"_s) {
            a->setChecked(c->immutability() != Plasma::Types::Mutable);
            a->setEnabled(c->immutability() != Plasma::Types::SystemImmutable);
        }
        a->setData(YunoMenu::settingsPageFor(e.id));
        if (!e.children.isEmpty()) {
            auto *sub = new QMenu();
            if (kind == YunoMenu::Kind::Panel)
                stylePanelMenu(sub, true);
            m_menus.append(sub);
            fill(sub, nullptr, m_holder, e.children, make);
            a->setMenu(sub);
        } else {
            const QString id = e.id;
            connect(a, &QAction::triggered, this, [this, id] {
                if (containment())
                    trigger(id);
            }, Qt::QueuedConnection);
        }
        return a;
    };
    fill(nullptr, &m_actions, m_holder, entries, make);
    if (kind == YunoMenu::Kind::Panel && !m_actions.isEmpty())
        new PanelMenuFilter(m_actions.first());
}

QList<QAction *> DesktopMenu::contextualActions()
{
    build();
    return m_actions;
}

static void launch(const QString &program, const QStringList &args = {})
{
    QThreadPool::globalInstance()->start([program, args] {
        if (!QProcess::startDetached(program, args))
            qWarning() << u"Could not launch"_s << program;
    });
}

void DesktopMenu::trigger(const QString &id)
{
    const QString page = YunoMenu::settingsPageFor(id);
    if (!page.isEmpty()) {
        launch(u"yuno-settings"_s, {u"--page"_s, page});
        return;
    }
    if (id.startsWith(u"search-"_s) || id == u"task-view"_s) {
        // Keep successive clicks in order and disk writes off the shell thread.
        static QThreadPool writes;
        writes.setMaxThreadCount(1);
        writes.start([id] {
            KConfig config(u"yunoshellrc"_s, KConfig::CascadeConfig);
            KConfigGroup bar(&config, u"Taskbar"_s);
            if (id == u"task-view"_s)
                bar.writeEntry(u"TaskView"_s, !bar.readEntry(u"TaskView"_s, true), KConfig::Notify);
            else
                bar.writeEntry(u"Search"_s, id.mid(7), KConfig::Notify);
            config.sync();
        });
        return;
    }
    if (id == u"lock-taskbar"_s) {
        auto *panel = containment();
        if (panel && panel->immutability() != Plasma::Types::SystemImmutable)
            panel->setImmutability(panel->immutability() == Plasma::Types::Mutable ? Plasma::Types::UserImmutable : Plasma::Types::Mutable);
        return;
    }
    if (id == u"touch-keyboard"_s) {
        if (auto *tray = trayFor(containment())) {
            auto group = tray->config().group(u"General"_s);
            auto shown = group.readEntry(u"shownItems"_s, QStringList());
            auto hidden = group.readEntry(u"hiddenItems"_s, QStringList());
            const bool wasShown = shown.removeAll(keyboardId) > 0;
            hidden.removeAll(keyboardId);
            (wasShown ? hidden : shown).append(keyboardId);
            group.writeEntry(u"hiddenItems"_s, hidden, KConfig::Notify);
            group.writeEntry(u"shownItems"_s, shown, KConfig::Notify);
            if (auto *scheme = tray->configScheme()) {
                if (auto *item = scheme->findItemByName(u"hiddenItems"_s))
                    item->setProperty(hidden);
                if (auto *item = scheme->findItemByName(u"shownItems"_s))
                    item->setProperty(shown);
            }
            Q_EMIT tray->configNeedsSaving();
        }
        return;
    }
    if (id == u"cascade"_s || id == u"stacked"_s || id == u"side-by-side"_s) {
        arrangeWindows(id);
        return;
    }
    if (id == u"show-desktop"_s) {
        auto show = QDBusMessage::createMethodCall(u"org.kde.kglobalaccel"_s, u"/component/kwin"_s,
                                                   u"org.kde.kglobalaccel.Component"_s, u"invokeShortcut"_s);
        show << u"Show Desktop"_s;
        QDBusConnection::sessionBus().send(show);
        return;
    }
    if (id == u"toolbar-desktop"_s) {
        launch(u"dolphin"_s, {localFolder()});
        return;
    }

    if (id == u"refresh"_s) {
        // every view of the desktop folder reads it again
        OrgKdeKDirNotifyInterface::emitFilesAdded(folderUrl());
    } else if (id == u"terminal"_s) {
        auto *job = new KTerminalLauncherJob(QString());
        job->setWorkingDirectory(localFolder());
        job->setUiDelegate(new KNotificationJobUiDelegate(KJobUiDelegate::AutoErrorHandlingEnabled));
        job->start();
    } else if (id == u"task-manager"_s) {
        launch(u"yuno-taskmanager"_s);
    } else {
        const auto folder = YunoMenu::FolderSettings::fromMap(folderValues());
        applyFolderValues(YunoMenu::changesFor(id, folder));
    }
}

void DesktopMenu::stepIconSize(int by)
{
    // one gate, not two: applyFolderValues refuses a containment that has
    // no such setting (a panel, the plain desktop), so a second check here
    // would be a branch no test could ever turn red
    const auto folder = YunoMenu::FolderSettings::fromMap(folderValues());
    const int next = std::clamp(folder.iconSize + by, YunoMenu::SmallestIcons, YunoMenu::BiggestIcons);
    if (next != folder.iconSize)
        // it stops at the ends rather than wrapping round: a wheel that
        // jumped from the biggest icons back to the smallest would look
        // like the desktop had been wiped
        applyFolderValues({{u"iconSize"_s, next}});
}

// Ctrl + wheel UP. See the note in desktopmenu.h before swapping these.
void DesktopMenu::performPreviousAction()
{
    stepIconSize(1);
}

// Ctrl + wheel DOWN.
void DesktopMenu::performNextAction()
{
    stepIconSize(-1);
}

#include "desktopmenu.moc"
