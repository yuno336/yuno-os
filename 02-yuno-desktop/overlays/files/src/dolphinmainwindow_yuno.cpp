/*
 * SPDX-FileCopyrightText: 2026 yuno-os
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

// Yuno: the Windows window of Files (explorer spec 3.2 to 3.8, FX-9). The
// Dolphin window keeps its actions, views and panels; this puts Yuno's
// title row, address row, command bar, navigation pane and status bar
// around the tabs, and hides the menu bar, toolbar and dock panels.

#include "dolphinmainwindow.h"

#include "dolphin_generalsettings.h"

#include "dolphintabpage.h"
#include "dolphintabwidget.h"
#include "dolphinviewcontainer.h"
#include "panels/information/informationpanel.h"
#include "search/dolphinquery.h"
#include "views/dolphinview.h"
#include "views/draganddrophelper.h"
#include "views/dolphinnewfilemenuobserver.h"

#include "yuno/addressbar/addressbar.h"
#include "yuno/commandbar/commandbar.h"
#include "yuno/commandbar/commandids.h"
#include "yuno/navpane/navigationpane.h"
#include "yuno/options/folderoptionsdialog.h"
#include "yuno/pages/host.h"
#include "yuno/preview/rightpane.h"
#include "yuno/search/searchbox.h"
#include "yuno/share/shareflyout.h"
#include "yuno/titlebar/titlebar.h"
#include "yuno/ui/carddialog.h"
#include "yuno/viewdefaults/viewdefaults.h"
#include "yuno/window/shell.h"
#include "yuno/window/shortcuts.h"
#include "yuno/window/statusbar.h"

#include <KActionCollection>
#include <KStandardAction>
#include "yuno/pages/homemodel.h"
#include "yuno/locations/locationnames.h"
#include <KIO/CopyJob>
#include <KIO/FileUndoManager>
#include <QStorageInfo>
#include <KIO/SimpleJob>
#include <KIO/StoredTransferJob>
#include <KJobWidgets>
#include <KNewFileMenu>
#include <KConfigGroup>
#include <KLocalizedString>
#include <KMessageBox>
#include <KPropertiesDialog>

#include "yuno/properties/propertiesdialog.h"
#include <KSharedConfig>
#include <KToggleAction>
#include <KToolBar>
#include <Solid/Device>
#include <Solid/StorageAccess>

#include <QActionGroup>
#include <QApplication>
#include <QClipboard>
#include <QDir>
#include <QFileDialog>
#include <QFileInfo>
#include <QPointer>
#include <QTimer>

#include <memory>
#include <QDockWidget>
#include <QMenuBar>
#include <QMimeData>
#include <QStandardPaths>

namespace
{
KConfigGroup yunoConfig()
{
    return KSharedConfig::openConfig(QStringLiteral("dolphinrc"))->group(QStringLiteral("Yuno"));
}

QString quotedPaths(const KFileItemList &items, const QUrl &folder)
{
    QStringList paths;
    for (const KFileItem &item : items) {
        paths << QLatin1Char('"') + item.url().toDisplayString(QUrl::PreferLocalFile) + QLatin1Char('"');
    }
    if (paths.isEmpty() && folder.isValid()) {
        paths << QLatin1Char('"') + folder.toDisplayString(QUrl::PreferLocalFile) + QLatin1Char('"');
    }
    return paths.join(QLatin1Char('\n'));
}
}

void DolphinMainWindow::yunoCreateItem(const QString &baseName, const QString &suffix, const QByteArray &content)
{
    if (!m_activeViewContainer || m_activeViewContainer->isShowingPage()) {
        return;
    }
    const QUrl folder = m_activeViewContainer->url();
    QUrl target = folder.adjusted(QUrl::StripTrailingSlash);
    target.setPath(target.path() + QLatin1Char('/') + baseName + suffix);
    if (folder.isLocalFile()) {
        // "New Text Document (2).txt", like Windows.
        const QString dir = folder.toLocalFile();
        QString name = baseName + suffix;
        for (int n = 2; QFileInfo::exists(dir + QLatin1Char('/') + name); ++n) {
            name = QStringLiteral("%1 (%2)%3").arg(baseName).arg(n).arg(suffix);
        }
        target = QUrl::fromLocalFile(dir + QLatin1Char('/') + name);
    }
    KIO::StoredTransferJob *job = KIO::storedPut(content, target, -1, KIO::HideProgressInfo);
    KJobWidgets::setWindow(job, this);
    QPointer<DolphinMainWindow> self(this);
    connect(job, &KJob::result, this, [self, target](KJob *job) {
        if (!self || job->error()) {
            return;
        }
        Q_EMIT DolphinNewFileMenuObserver::instance().itemCreated(target);
        // Windows puts the new name in edit mode right away, once the view
        // has the item and has selected it.
        auto tries = std::make_shared<int>(0);
        auto *timer = new QTimer(self);
        timer->setInterval(150);
        QObject::connect(timer, &QTimer::timeout, self, [self, target, tries, timer] {
            DolphinView *view = self->m_activeViewContainer ? self->m_activeViewContainer->view() : nullptr;
            const KFileItemList selected = view ? view->selectedItems() : KFileItemList();
            if (selected.count() == 1 && selected.first().url() == target) {
                self->actionCollection()->action(QStringLiteral("renamefile"))->trigger();
            } else if (++*tries < 20) {
                return;
            }
            timer->deleteLater();
        });
        timer->start();
    });
}

void DolphinMainWindow::yunoAddActions()
{
    KActionCollection *ac = actionCollection();
    using namespace Yuno::Commands;

    auto *nav = ac->add<KToggleAction>(QString::fromLatin1(Ids::navigationPane));
    nav->setText(i18ndc("yuno-files", "@action:inmenu", "Navigation pane"));
    nav->setChecked(yunoConfig().readEntry("ShowNavigationPane", true));
    connect(nav, &QAction::toggled, this, [this](bool on) {
        if (m_yunoShell) {
            m_yunoShell->setNavigationPaneVisible(on);
        }
        KConfigGroup g = yunoConfig();
        g.writeEntry("ShowNavigationPane", on);
    });

    auto *details = ac->add<KToggleAction>(QString::fromLatin1(Ids::detailsPane));
    details->setText(i18ndc("yuno-files", "@action:inmenu", "Details pane"));
    details->setIcon(QIcon::fromTheme(QStringLiteral("view-split-left-right")));
    auto *preview = ac->add<KToggleAction>(QString::fromLatin1(Ids::previewPane));
    preview->setText(i18ndc("yuno-files", "@action:inmenu", "Preview pane"));
    const QString pane = yunoConfig().readEntry("PreviewPane", QStringLiteral("none"));
    details->setChecked(pane == QLatin1String("details"));
    preview->setChecked(pane == QLatin1String("preview"));
    // One pane at a time, like Windows.
    connect(details, &QAction::toggled, this, [this, preview](bool on) {
        if (on) {
            preview->setChecked(false);
        }
        yunoShowRightPane();
    });
    connect(preview, &QAction::toggled, this, [this, details](bool on) {
        if (on) {
            details->setChecked(false);
        }
        yunoShowRightPane();
    });

    auto *selectNone = ac->addAction(QString::fromLatin1(Ids::selectNone));
    selectNone->setText(i18ndc("yuno-files", "@action:inmenu", "Select none"));
    selectNone->setIcon(QIcon::fromTheme(QStringLiteral("edit-select-none")));
    connect(selectNone, &QAction::triggered, this, [this] {
        if (m_activeViewContainer) {
            m_activeViewContainer->view()->clearSelection();
        }
    });

    auto *options = ac->addAction(QString::fromLatin1(Ids::folderOptions));
    options->setText(i18ndc("yuno-files", "@action:inmenu", "Options"));
    options->setIcon(QIcon::fromTheme(QStringLiteral("configure")));
    connect(options, &QAction::triggered, this, [this] {
        auto *dialog = Yuno::Options::folderOptionsDialog(this);
        dialog->setAttribute(Qt::WA_DeleteOnClose);
        dialog->open();
    });

    auto *settings = Yuno::ViewDefaults::Settings::instance();
    auto *extensions = ac->add<KToggleAction>(QString::fromLatin1(Ids::fileExtensions));
    extensions->setText(i18ndc("yuno-files", "@action:inmenu", "File name extensions"));
    extensions->setChecked(settings->showExtensions());
    connect(extensions, &QAction::toggled, settings, &Yuno::ViewDefaults::Settings::setShowExtensions);
    connect(settings, &Yuno::ViewDefaults::Settings::showExtensionsChanged, extensions, &QAction::setChecked);

    auto *checkBoxes = ac->add<KToggleAction>(QString::fromLatin1(Ids::itemCheckBoxes));
    checkBoxes->setText(i18ndc("yuno-files", "@action:inmenu", "Item check boxes"));
    checkBoxes->setChecked(settings->itemCheckBoxes());
    connect(checkBoxes, &QAction::toggled, settings, &Yuno::ViewDefaults::Settings::setItemCheckBoxes);
    connect(settings, &Yuno::ViewDefaults::Settings::itemCheckBoxesChanged, checkBoxes, &QAction::setChecked);

    auto *compact = ac->add<KToggleAction>(QString::fromLatin1(Ids::compactView));
    compact->setText(i18ndc("yuno-files", "@action:inmenu", "Compact view"));
    compact->setChecked(settings->compact());
    connect(compact, &QAction::toggled, settings, &Yuno::ViewDefaults::Settings::setCompact);
    connect(settings, &Yuno::ViewDefaults::Settings::compactChanged, compact, &QAction::setChecked);

    auto *modeGroup = new QActionGroup(this);
    const QStringList modeNames = Yuno::Window::viewModeActions();
    for (int i = 0; i < modeNames.size(); ++i) {
        auto *mode = ac->add<KToggleAction>(modeNames.at(i));
        mode->setText(Yuno::ViewDefaults::modeId(Yuno::ViewDefaults::Mode(i)));
        mode->setActionGroup(modeGroup);
        connect(mode, &QAction::triggered, this, [this, i] {
            if (m_activeViewContainer && !m_activeViewContainer->isShowingPage()) {
                m_activeViewContainer->view()->setYunoViewMode(Yuno::ViewDefaults::Mode(i));
                yunoUpdateShell();
            }
        });
    }

    auto *newText = ac->addAction(QStringLiteral("yuno_new_text"));
    newText->setText(i18ndc("yuno-files", "@action:inmenu", "Text document"));
    newText->setIcon(QIcon::fromTheme(QStringLiteral("text-plain")));
    connect(newText, &QAction::triggered, this, [this] {
        yunoCreateItem(i18ndc("yuno-files", "@item the name of a new file, before .txt", "New Text Document"), QStringLiteral(".txt"), QByteArray());
    });

    auto *newZip = ac->addAction(QString::fromLatin1(Ids::newZip));
    newZip->setText(i18ndc("yuno-files", "@action:inmenu", "Compressed (zipped) folder"));
    connect(newZip, &QAction::triggered, this, [this] {
        // An empty ZIP is its end-of-directory record alone.
        QByteArray empty("PK\x05\x06", 4);
        empty.append(18, '\0');
        yunoCreateItem(i18ndc("yuno-files", "@item the name of a new archive, before .zip", "New Compressed (zipped) Folder"), QStringLiteral(".zip"), empty);
    });

    auto *newShortcut = ac->addAction(QString::fromLatin1(Ids::newShortcut));
    newShortcut->setText(i18ndc("yuno-files", "@action:inmenu", "Shortcut"));
    connect(newShortcut, &QAction::triggered, this, [this] {
        if (!m_activeViewContainer || m_activeViewContainer->isShowingPage() || !m_activeViewContainer->url().isLocalFile()) {
            return;
        }
        const QUrl item = QFileDialog::getOpenFileUrl(this, i18ndc("yuno-files", "@title:window", "Choose what the shortcut opens"), QUrl::fromLocalFile(QDir::homePath()));
        if (!item.isLocalFile()) {
            return;
        }
        const QString dir = m_activeViewContainer->url().toLocalFile();
        const QString base = i18ndc("yuno-files", "@item %1 is the name of what a shortcut opens", "%1 - Shortcut", item.fileName());
        QString name = base;
        for (int n = 2; QFileInfo::exists(dir + QLatin1Char('/') + name); ++n) {
            name = QStringLiteral("%1 (%2)").arg(base).arg(n);
        }
        KIO::SimpleJob *job = KIO::symlink(item.toLocalFile(), QUrl::fromLocalFile(dir + QLatin1Char('/') + name), KIO::HideProgressInfo);
        KJobWidgets::setWindow(job, this);
    });

    auto *search = ac->addAction(QStringLiteral("yuno_focus_search"));
    search->setText(i18ndc("yuno-files", "@action", "Search"));
    connect(search, &QAction::triggered, this, [this] {
        if (m_yunoShell) {
            m_yunoShell->searchBox()->focusSearch();
        }
    });

    auto *editLocation = ac->addAction(QStringLiteral("yuno_edit_location"));
    editLocation->setText(i18ndc("yuno-files", "@action", "Edit the address"));
    connect(editLocation, &QAction::triggered, this, [this] {
        if (m_yunoShell) {
            m_yunoShell->addressBar()->editLocation();
        }
    });

    auto *copyPath = ac->addAction(QStringLiteral("yuno_copy_path"));
    copyPath->setText(i18ndc("yuno-files", "@action:inmenu", "Copy as path"));
    copyPath->setIcon(QIcon::fromTheme(QStringLiteral("edit-copy-path")));
    connect(copyPath, &QAction::triggered, this, [this] {
        if (m_activeViewContainer && !m_activeViewContainer->isShowingPage()) {
            QApplication::clipboard()->setText(quotedPaths(m_activeViewContainer->view()->selectedItems(), m_activeViewContainer->url()));
        }
    });

    auto *fullScreen = ac->addAction(QStringLiteral("yuno_full_screen"));
    fullScreen->setText(i18ndc("yuno-files", "@action:inmenu", "Full screen"));
    connect(fullScreen, &QAction::triggered, this, [this] {
        setWindowState(windowState() ^ Qt::WindowFullScreen);
    });
}

void DolphinMainWindow::yunoApplyShortcuts()
{
    KActionCollection *ac = actionCollection();
    for (const QString &name : Yuno::Window::clearedShortcuts()) {
        if (QAction *a = ac->action(name)) {
            ac->setDefaultShortcuts(a, {});
            a->setShortcuts(QList<QKeySequence>{});
        }
    }
    for (const Yuno::Window::Shortcut &s : Yuno::Window::windowShortcuts()) {
        if (QAction *a = ac->action(s.action)) {
            ac->setDefaultShortcuts(a, s.keys);
        }
    }
}

void DolphinMainWindow::yunoSetupWindow()
{
    menuBar()->hide();
    for (KToolBar *bar : toolBars()) {
        bar->hide();
    }
    // The Information dock gives its pane to the shell; the others go.
    InformationPanel *info = findChild<InformationPanel *>();
    for (QDockWidget *dock : findChildren<QDockWidget *>()) {
        if (info && dock->widget() == info) {
            dock->setWidget(nullptr);
        }
        dock->hide();
        dock->toggleViewAction()->setEnabled(false);
    }

    m_yunoShell = new Yuno::Window::Shell(this);
    takeCentralWidget();
    m_yunoShell->setContent(m_tabWidget);
    if (info) {
        m_yunoShell->setRightPane(info);
    }
    setCentralWidget(m_yunoShell);

    auto *title = m_yunoShell->titleBar();
    title->setTabBar(m_tabWidget->tabBar());
    connect(title, &Yuno::Title::TitleBar::newTabRequested, this, [this] {
        m_tabWidget->openNewActivatedTab(Yuno::Pages::PageHost::homeUrl());
    });

    // New menu shows Office documents and Yuno's custom file templates.
    m_newFileMenu->setSupportedMimeTypes({
        // Office documents
        QStringLiteral("application/vnd.oasis.opendocument.text"),
        QStringLiteral("application/vnd.oasis.opendocument.spreadsheet"),
        QStringLiteral("application/vnd.oasis.opendocument.presentation"),
        QStringLiteral("application/vnd.openxmlformats-officedocument.wordprocessingml.document"),
        QStringLiteral("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"),
        QStringLiteral("application/vnd.openxmlformats-officedocument.presentationml.presentation"),

        // Yuno file templates
        QStringLiteral("text/plain"),
        QStringLiteral("text/markdown"),
        QStringLiteral("text/html"),
        QStringLiteral("text/x-python3"),
        QStringLiteral("application/x-shellscript"),
    });

    KActionCollection *ac = actionCollection();
    auto *bar = m_yunoShell->commandBar();
    auto *pinFolder = ac->addAction(QStringLiteral("yuno_pin_folder"));
    connect(pinFolder, &QAction::triggered, this, [bar] {
        const auto &ctx = bar->context();
        Yuno::Pages::pinToQuickAccess(ctx.selection.isEmpty() ? ctx.url : ctx.selection.first());
    });
    auto *openSelection = ac->addAction(QStringLiteral("yuno_open_selection"));
    connect(openSelection, &QAction::triggered, this, [this] {
        auto *view = m_activeViewContainer->view();
        const auto items = view->selectedItems();
        if (items.size() == 1) {
            view->itemActivated(items.first());
        } else if (!items.isEmpty()) {
            view->itemsActivated(items);
        }
    });
    for (bool move : {false, true}) {
        auto *transfer = ac->addAction(move ? QStringLiteral("yuno_move_to") : QStringLiteral("yuno_copy_to"));
        connect(transfer, &QAction::triggered, this, [this, bar, move] {
            const auto urls = bar->context().selection;
            if (urls.isEmpty()) {
                return;
            }
            const auto title = move ? i18nc("@title:window", "Move to") : i18nc("@title:window", "Copy to");
            const auto target = QFileDialog::getExistingDirectoryUrl(this, title, bar->context().url);
            if (target.isValid() && !target.isEmpty()) {
                auto *job = move ? KIO::move(urls, target) : KIO::copy(urls, target);
                KIO::FileUndoManager::self()->recordCopyJob(job);
            }
        });
    }
    auto *network = ac->addAction(QStringLiteral("yuno_network"));
    connect(network, &QAction::triggered, this, [this] {
        m_activeViewContainer->setUrl(Yuno::Locations::networkUrl());
    });
    auto *driveProperties = ac->addAction(QStringLiteral("yuno_drive_properties"));
    driveProperties->setEnabled(false);
    connect(driveProperties, &QAction::triggered, this, [this, bar] {
        Yuno::Properties::showProperties({bar->context().url}, this);
    });
    bar->setActionLookup([ac](const QString &name) {
        return ac->action(name);
    });
    bar->setShareHandler([](QWidget *anchor, const QList<QUrl> &urls) {
        Yuno::Share::ShareFlyout::share(anchor, urls);
    });

    auto *search = m_yunoShell->searchBox();
    search->setUrlBuilder([](const Yuno::Search::Options &options, const QUrl &folder) {
        return Search::urlForYunoSearch(options, folder);
    });
    search->registerWith(bar);
    // Typing goes on in the box: the view does not take the focus when the
    // box opens results or goes back to the folder.
    auto openFromSearch = [this](const QUrl &url) {
        DolphinViewContainer *container = m_activeViewContainer;
        container->setGrabFocusOnUrlChange(false);
        container->setUrl(url);
        container->setGrabFocusOnUrlChange(true);
    };
    connect(search, &Yuno::Search::SearchBox::searchRequested, this, openFromSearch);
    // Dolphin's Find and Toggle Search open its own bar, which the box
    // replaces: they go to the box.
    for (const QString &name : {KStandardAction::name(KStandardAction::Find), QStringLiteral("toggle_search")}) {
        if (QAction *action = ac->action(name)) {
            disconnect(action, &QAction::triggered, this, nullptr);
            action->setCheckable(false);
            connect(action, &QAction::triggered, search, &Yuno::Search::SearchBox::focusSearch);
        }
    }
    connect(search, &Yuno::Search::SearchBox::filterRequested, this, [this](const QString &name, const QStringList &mimeTypes) {
        m_activeViewContainer->view()->setNameFilter(name);
        m_activeViewContainer->view()->setMimeTypeFilters(mimeTypes);
    });
    connect(search, &Yuno::Search::SearchBox::searchClosed, this, [this, openFromSearch] {
        DolphinView *view = m_activeViewContainer->view();
        view->setNameFilter(QString());
        view->setMimeTypeFilters({});
        if (isSearchUrl(m_activeViewContainer->url())) {
            openFromSearch(m_yunoShell->searchBox()->folder());
        }
    });

    auto *address = m_yunoShell->addressBar();
    connect(address, &Yuno::Address::AddressBar::refreshRequested, this, [this] {
        if (!m_activeViewContainer->isShowingPage()) {
            m_activeViewContainer->reload();
        }
    });
    connect(address, &Yuno::Address::AddressBar::urlsDropped, this, [this](const QUrl &destination, QDropEvent *event) {
        DragAndDropHelper::dropUrls(destination, event, this);
    });

    auto *nav = m_yunoShell->navigationPane();
    connect(nav, &Yuno::NavPane::NavigationPane::urlActivated, this, [this](const QUrl &url) {
        m_activeViewContainer->setUrl(url);
    });
    connect(nav, &Yuno::NavPane::NavigationPane::openInNewTabRequested, this, &DolphinMainWindow::openNewTabAndActivate);
    connect(nav, &Yuno::NavPane::NavigationPane::openInNewWindowRequested, this, &DolphinMainWindow::openNewWindow);
    connect(nav, &Yuno::NavPane::NavigationPane::propertiesRequested, this, [this](const QUrl &url) {
        Yuno::Properties::showProperties({url}, this);
    });
    connect(nav, &Yuno::NavPane::NavigationPane::ejectRequested, this, [](const QString &driveId, const QUrl &) {
        Solid::Device device(driveId);
        if (auto *access = device.as<Solid::StorageAccess>()) {
            access->teardown();
        }
    });
    connect(nav, &Yuno::NavPane::NavigationPane::mountRequested, this, [this](const QString &driveId) {
        Solid::Device device(driveId);
        auto *access = device.as<Solid::StorageAccess>();
        if (!access) {
            return;
        }
        if (access->isAccessible() && !access->filePath().isEmpty()) {
            m_activeViewContainer->setUrl(QUrl::fromLocalFile(access->filePath()));
            return;
        }
        QPointer<DolphinMainWindow> self(this);
        connect(access, &Solid::StorageAccess::setupDone, this,
                [self, driveId](Solid::ErrorType error, const QVariant &errorData, const QString &udi) {
                    if (!self || udi != driveId) {
                        return;
                    }
                    if (error != Solid::NoError) {
                        const QString detail = errorData.toString();
                        KMessageBox::error(self, detail.isEmpty() ? i18nc("@info", "This drive could not be opened.") : detail);
                        return;
                    }
                    Solid::Device mounted(udi);
                    if (auto *done = mounted.as<Solid::StorageAccess>(); done && !done->filePath().isEmpty()) {
                        self->m_activeViewContainer->setUrl(QUrl::fromLocalFile(done->filePath()));
                    }
                },
                Qt::SingleShotConnection);
        access->setup();
    });
    m_yunoShell->setNavigationPaneVisible(ac->action(QString::fromLatin1(Yuno::Commands::Ids::navigationPane))->isChecked());

    auto *status = m_yunoShell->statusBar();
    connect(status, &Yuno::Window::StatusBar::detailsRequested, this, [this] {
        if (!m_activeViewContainer->isShowingPage()) {
            m_activeViewContainer->view()->setYunoViewMode(Yuno::ViewDefaults::Mode::Details);
            yunoUpdateShell();
        }
    });
    connect(status, &Yuno::Window::StatusBar::largeIconsRequested, this, [this] {
        if (!m_activeViewContainer->isShowingPage()) {
            m_activeViewContainer->view()->setYunoViewMode(Yuno::ViewDefaults::Mode::LargeIcons);
            yunoUpdateShell();
        }
    });
    m_yunoShell->setStatusBarVisible(GeneralSettings::showStatusBar() != GeneralSettings::EnumShowStatusBar::Disabled);
    connect(GeneralSettings::self(), &GeneralSettings::showStatusBarChanged, this, [this] {
        m_yunoShell->setStatusBarVisible(GeneralSettings::showStatusBar() != GeneralSettings::EnumShowStatusBar::Disabled);
    });

    connect(m_tabWidget, &DolphinTabWidget::activeViewChanged, this, &DolphinMainWindow::yunoActiveViewChanged);
    connect(m_tabWidget, &DolphinTabWidget::currentUrlChanged, this, &DolphinMainWindow::yunoUpdateShell);
    connect(QApplication::clipboard(), &QClipboard::dataChanged, this, &DolphinMainWindow::yunoUpdateShell);
    if (m_activeViewContainer) {
        yunoActiveViewChanged(m_activeViewContainer);
    }
    yunoShowRightPane();
}

void DolphinMainWindow::yunoActiveViewChanged(DolphinViewContainer *container)
{
    if (!m_yunoShell || !container) {
        return;
    }
    for (const QMetaObject::Connection &c : std::as_const(m_yunoViewConnections)) {
        disconnect(c);
    }
    m_yunoViewConnections.clear();
    m_yunoShell->addressBar()->setNavigator(container->urlNavigatorInternalWithHistory());
    DolphinView *view = container->view();
    const auto update = [this] {
        yunoUpdateShell();
    };
    m_yunoViewConnections << connect(view, &DolphinView::selectionChanged, this, update);
    m_yunoViewConnections << connect(view, &DolphinView::itemCountChanged, this, update);
    m_yunoViewConnections << connect(view, &DolphinView::directoryLoadingCompleted, this, update);
    m_yunoViewConnections << connect(view, &DolphinView::modeChanged, this, update);
    m_yunoViewConnections << connect(view, &DolphinView::zoomLevelChanged, this, update);
    m_yunoViewConnections << connect(view, &DolphinView::urlChanged, this, update);
    m_yunoViewConnections << connect(view, &DolphinView::directoryLoadingStarted, this, [this] {
        m_yunoShell->addressBar()->setLoading(true);
    });
    m_yunoViewConnections << connect(view, &DolphinView::directoryLoadingProgress, this, [this](int percent) {
        m_yunoShell->addressBar()->setLoadingProgress(percent);
    });
    m_yunoViewConnections << connect(view, &DolphinView::directoryLoadingCompleted, this, [this] {
        m_yunoShell->addressBar()->setLoading(false);
    });
    m_yunoViewConnections << connect(view, &DolphinView::directoryLoadingCanceled, this, [this] {
        m_yunoShell->addressBar()->setLoading(false);
    });
    m_yunoViewConnections << connect(container, &DolphinViewContainer::captionChanged, this, update);
    yunoUpdateShell();
}

void DolphinMainWindow::yunoUpdateShell()
{
    if (!m_yunoShell || !m_activeViewContainer) {
        return;
    }
    DolphinViewContainer *container = m_activeViewContainer;
    const QUrl url = container->url();
    const bool page = container->isShowingPage();
    DolphinView *view = container->view();

    m_yunoShell->navigationPane()->setCurrentUrl(url);
    if (!isSearchUrl(url)) {
        // A page searches what it shows: Home the account's folder, Gallery
        // its pictures; the box still says "Search Home".
        QUrl searchFolder = url;
        if (page) {
            const QString name = Yuno::Pages::PageHost::pageName(url);
            searchFolder = QUrl::fromLocalFile(name == QLatin1String("gallery") ? QStandardPaths::writableLocation(QStandardPaths::PicturesLocation)
                                                                                : QDir::homePath());
        }
        m_yunoShell->searchBox()->setFolder(searchFolder, container->caption());
    }

    Yuno::Commands::CommandContext context;
    context.url = url;
    context.searching = isSearchUrl(url);
    context.writable = !page && view->isFolderWritable();
    Yuno::Window::StatusCounts counts;
    if (!page) {
        const KFileItemList selection = view->selectedItems();
        for (const KFileItem &item : selection) {
            context.selection << item.url();
            context.selectionMimeTypes << item.mimetype();
            if (!item.isDir()) {
                ++counts.selectedFiles;
                counts.selectedBytes += item.size();
            }
        }
        counts.items = view->itemsCount();
        counts.selected = selection.count();
    }
    auto *commands = m_yunoShell->commandBar();
    const bool selected = !context.selection.isEmpty();
    auto *actions = actionCollection();
    if (!actions->action(QStringLiteral("yuno_open_selection"))) {
        return;
    }
    actions->action(QStringLiteral("yuno_open_selection"))->setEnabled(selected);
    actions->action(QStringLiteral("yuno_copy_to"))->setEnabled(selected);
    actions->action(QStringLiteral("yuno_move_to"))->setEnabled(selected && view->isFolderWritable());
    const bool folder = !page && !context.searching && url.isLocalFile();
    actions->action(QStringLiteral("yuno_pin_folder"))->setEnabled(
        selected ? context.selection.size() == 1 && context.selectionMimeTypes.first() == QLatin1String("inode/directory") : folder);
    if (commands->context().url != url) {
        actions->action(QStringLiteral("yuno_drive_properties"))->setEnabled(
            folder && QDir::cleanPath(url.toLocalFile()) == QStorageInfo(url.toLocalFile()).rootPath());
    }
    commands->setContext(context);

    auto *status = m_yunoShell->statusBar();
    if (page) {
        status->clear();
        status->setMode(Yuno::Window::StatusBar::Mode::Other);
    } else {
        status->setCounts(counts);
        const QStringList modeNames = Yuno::Window::viewModeActions();
        const int current = int(view->yunoViewMode());
        if (current >= 0 && current < modeNames.size()) {
            if (QAction *a = actionCollection()->action(modeNames.at(current))) {
                a->setChecked(true);
            }
        }
        using Mode = Yuno::Window::StatusBar::Mode;
        Mode mode = Mode::Other;
        if (view->yunoViewMode() == Yuno::ViewDefaults::Mode::Details) {
            mode = Mode::Details;
        } else if (view->yunoViewMode() == Yuno::ViewDefaults::Mode::LargeIcons) {
            mode = Mode::LargeIcons;
        }
        status->setMode(mode);
    }
}

void DolphinMainWindow::yunoShowRightPane()
{
    if (!m_yunoShell) {
        return;
    }
    KActionCollection *ac = actionCollection();
    const bool details = ac->action(QString::fromLatin1(Yuno::Commands::Ids::detailsPane))->isChecked();
    const bool preview = ac->action(QString::fromLatin1(Yuno::Commands::Ids::previewPane))->isChecked();
    if (auto *info = qobject_cast<InformationPanel *>(m_yunoShell->rightPane())) {
        if (Yuno::Preview::RightPane *pane = info->rightPane()) {
            pane->setMode(preview ? Yuno::Preview::RightPane::Preview : Yuno::Preview::RightPane::Details);
        }
    }
    m_yunoShell->setRightPaneVisible(details || preview);
    KConfigGroup g = yunoConfig();
    g.writeEntry("PreviewPane", preview ? QStringLiteral("preview") : details ? QStringLiteral("details") : QStringLiteral("none"));
}
