#include "monitor.h"
#include <signal.h>
#include <unistd.h>

QWidget *performancePage(Monitor &,std::function<void()> &);

class ProcessHeader : public QHeaderView {
public:
    explicit ProcessHeader(QWidget *parent) : QHeaderView(Qt::Horizontal,parent) {
        setFixedHeight(54);
        setSectionsClickable(true);
        setHighlightSections(false);
    }
    void paintSection(QPainter *p,const QRect &r,int col) const override {
        p->save();
        p->setClipRect(r);
        p->fillRect(r,QColor("#242424"));
        p->setPen(QColor("#323232"));
        p->drawLine(r.topRight(),r.bottomRight());
        p->drawLine(r.bottomLeft(),r.bottomRight());
        QString text=model()->headerData(col,Qt::Horizontal).toString();
        QRect cell=r.adjusted(10,5,-10,-6);
        QFont f=font();
        if (col>=2) {
            f.setPixelSize(18);
            f.setWeight(QFont::DemiBold);
            p->setFont(f);
            p->setPen(Qt::white);
            p->drawText(QRect(cell.x(),cell.y(),cell.width(),24),Qt::AlignRight|Qt::AlignVCenter,text.section('\n',0,0));
        }
        if (isSortIndicatorShown() && sortIndicatorSection()==col) {
            int x=cell.left()+4, y=r.top()+16;
            int dy=sortIndicatorOrder()==Qt::AscendingOrder ? 2 : -2;
            p->setPen(QColor("#70BFFF"));
            p->drawLine(x-4,y+dy,x,y-dy);
            p->drawLine(x,y-dy,x+4,y+dy);
        }
        f.setPixelSize(12);
        f.setBold(false);
        p->setFont(f);
        p->setPen(QColor("#BBBBBB"));
        p->drawText(cell,Qt::AlignBottom|(col>=2 ? Qt::AlignRight : Qt::AlignLeft),
                    p->fontMetrics().elidedText(text.section('\n',-1),Qt::ElideRight,cell.width()));
        p->restore();
    }
};

class ProcessCells : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    QSize sizeHint(const QStyleOptionViewItem &o,const QModelIndex &i) const override {
        return {QStyledItemDelegate::sizeHint(o,i).width()+20,28};
    }
    void paint(QPainter *p,const QStyleOptionViewItem &o,const QModelIndex &i) const override {
        p->save();
        const QRect r=o.rect;
        p->setClipRect(r);
        p->fillRect(r,QColor("#1A1A1A"));
        if (o.state & QStyle::State_Selected)
            p->fillRect(r,QColor(o.state & QStyle::State_Active ? "#0078D7" : "#323232"));
        else
            p->fillRect(r,i.data(Qt::BackgroundRole).value<QBrush>());
        p->setPen(QColor("#323232"));
        p->drawLine(r.topRight(),r.bottomRight());
        QRect cell=r.adjusted(10,0,-10,0);
        if (i.column()==0) {
            i.data(Qt::DecorationRole).value<QIcon>().paint(p,cell.left(),r.top()+6,16,16);
            cell.adjust(22,0,0,0);
        }
        p->setPen(Qt::white);
        p->setFont(i.column()>=2 ? i.data(Qt::FontRole).value<QFont>() : o.font);
        p->drawText(cell,Qt::AlignVCenter|(i.column()>=2 ? Qt::AlignRight : Qt::AlignLeft),
                    p->fontMetrics().elidedText(i.data().toString(),Qt::ElideRight,cell.width()));
        p->restore();
    }
};

class Row : public QTreeWidgetItem {
public:
    using QTreeWidgetItem::QTreeWidgetItem;
    bool operator<(const QTreeWidgetItem &other) const override {
        int c=treeWidget()->sortColumn();
        if (data(c,Qt::UserRole).isValid())
            return data(c,Qt::UserRole).toDouble()<other.data(c,Qt::UserRole).toDouble();
        return text(c).localeAwareCompare(other.text(c))<0;
    }
    void metric(int col,double value,double fraction=-1) {
        setData(col,Qt::UserRole,value);
        setTextAlignment(col,Qt::AlignRight|Qt::AlignVCenter);
        static const QFont numbers=[] {
            QFont f=QFontDatabase::systemFont(QFontDatabase::FixedFont);
            f.setPixelSize(13);
            return f;
        }();
        setFont(col,numbers);
        if (fraction>0 && !text(col).startsWith("0.0 ") && text(col)!="0.0%")
            setBackground(col,QColor(fraction<0.1 ? "#2B2314" : fraction<0.4 ? "#4A3410" : "#7A4B0B"));
    }
};

static QString mb(double bytes) { return QString::number(bytes/1048576.,'f',1)+" MB"; }
static QString autoDir() { return QDir::homePath()+"/.config/autostart/"; }
// Preserve translations, desktop actions and Exec escaping in user overrides.
static QMap<QString,QString> desktopKeys(const QStringList &lines) {
    QMap<QString,QString> result;
    bool entry=false;
    for (auto line : lines) {
        line=line.trimmed();
        if (line.startsWith('[')) entry=line=="[Desktop Entry]";
        else if (entry && line.contains('=') && !line.startsWith('#'))
            result[line.section('=',0,0).trimmed()]=line.section('=',1).trimmed();
    }
    return result;
}

static QIcon appIcon(const QString &name) {
    static const QIcon fallback=[] {
        QPixmap tile(32,32);
        tile.fill(Qt::transparent);
        QPainter p(&tile);
        p.fillRect(2,4,28,24,QColor("#A6ADB5"));
        p.fillRect(5,11,22,14,QColor("#34383C"));
        p.end();
        tile.setDevicePixelRatio(2);
        return QIcon(tile);
    }();
    if (name.isEmpty() || name=="image-missing" || name=="dialog-warning") return fallback;
    QIcon icon=QDir::isAbsolutePath(name) ? QIcon(name) : QIcon::fromTheme(name);
    return icon.pixmap(16,16).isNull() ? fallback : icon;
}

static QIcon processIcon(const QString &name) {
    static const auto icons=[] {
        QHash<QString,QString> result;
        for (const auto &dir : QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation)) {
            QDirIterator files(dir,{"*.desktop"},QDir::Files,QDirIterator::Subdirectories);
            while (files.hasNext()) {
                const auto keys=desktopKeys(readText(files.next()).split('\n'));
                if (keys.value("Icon").isEmpty() || keys.value("Type")!="Application") continue;
                const auto args=QProcess::splitCommand(keys.value("Exec"));
                const QString exe=QFileInfo(args.value(0)).fileName();
                if (!exe.isEmpty() && exe!="env" && exe!="sh" && exe!="flatpak" && !result.contains(exe))
                    result.insert(exe,keys.value("Icon"));
            }
        }
        return result;
    }();
    static QCache<QString,QIcon> cache(512);
    if (auto icon=cache.object(name)) return *icon;
    auto icon=appIcon(icons.value(name,name.contains('/') ? QString() : name));
    cache.insert(name,new QIcon(icon));
    return icon;
}

class TaskManager : public QMainWindow {
    Monitor monitor;
    QTabWidget *tabs=new QTabWidget;
    QTreeWidget *procs,*history,*startup,*users,*details,*services;
    QPushButton *toggle=new QPushButton("Fewer details"), *action=new QPushButton;
    QTimer timer;
    QSystemTrayIcon tray;
    QAction *minimize,*hideMin;
    QProcess serviceList,serviceInfo;
    QMap<QString,QStringList> units;
    std::function<void()> draw;
    bool compact=false;
    QSize expanded;
    QTreeWidget *table(QString title,QStringList headers,QList<int> widths) {
        auto t=new QTreeWidget;
        if (title=="Processes") {
            t->setHeader(new ProcessHeader(t));
            t->header()->setSectionsMovable(false);
            t->header()->setMinimumSectionSize(100);
            t->setItemDelegate(new ProcessCells(t));
        }
        t->setIconSize({16,16});
        t->setRootIsDecorated(false);
        t->setUniformRowHeights(true);
        t->setHeaderLabels(headers);
        t->header()->setStretchLastSection(false);
        t->header()->setDefaultAlignment(Qt::AlignLeft|Qt::AlignVCenter);
        for (int i=0;i<widths.size();++i) t->setColumnWidth(i,widths[i]);
        t->setSortingEnabled(true);
        t->sortByColumn(0,Qt::AscendingOrder);
        tabs->addTab(t,title);
        connect(t,&QTreeWidget::itemSelectionChanged,this,[this,t]{
            if (tabs->currentWidget()==t) updateButton();
        });
        return t;
    }
    QTreeWidgetItem *selected() const {
        auto t=qobject_cast<QTreeWidget*>(tabs->currentWidget());
        return t ? t->selectedItems().value(0) : nullptr;
    }
    void updateButton() {
        auto current=tabs->currentWidget();
        auto item=selected();
        action->setVisible(current==startup || current==procs || current==details);
        const int pid=item ? item->data(0,Qt::UserRole+2).toInt() : 0;
        action->setEnabled(item && (current==startup || (pid>1 && pid!=getpid())));
        action->setText(current==startup ? (item && item->text(2)=="Disabled" ? "Enable" : "Disable") : "End task");
    }
    void refreshTable(QTreeWidget *t,const std::function<void()> &populate) {
        auto item=t->selectedItems().value(0);
        QString key=item ? item->data(0,Qt::UserRole+1).toString() : QString();
        int scroll=t->verticalScrollBar()->value();
        t->setUpdatesEnabled(false);
        t->setSortingEnabled(false);
        t->clear();
        populate();
        t->setSortingEnabled(true);
        if (!key.isEmpty()) for (int i=0;i<t->topLevelItemCount();++i) {
            auto row=t->topLevelItem(i);
            if (row->data(0,Qt::UserRole+1).toString()==key) { t->setCurrentItem(row); break; }
        }
        t->verticalScrollBar()->setValue(scroll);
        t->setUpdatesEnabled(true);
        updateButton();
    }
    void showTasks(QTreeWidget *t) {
        if (t==procs) {
            procs->setHeaderLabels({"Name","Status",percent(monitor.cpu)+"\nCPU",percent(monitor.memory)+"\nMemory",
                percent(monitor.disk)+"\nDisk",percent(monitor.network)+"\nNetwork"});
            procs->headerItem()->setToolTip(5,"Highest known interface utilization. Per-process traffic is unavailable.");
            procs->headerItem()->setToolTip(4,"Highest active time across disks");
        }
        refreshTable(t,[&]{
            double totalIo=0;
            for (const auto &p : std::as_const(monitor.tasks)) totalIo+=qMax(0.,p.disk);
            for (const auto &p : std::as_const(monitor.tasks)) {
                if (t==procs && p.kernelThread) continue;
                if (compact && (p.command.isEmpty() || p.user!=QFileInfo("/proc/self").owner())) continue;
                QString pid=QString::number(p.pid);
                Row *row;
                if (t==procs) {
                    row=new Row(t,{p.name,p.state,percent(p.cpu),mb(p.memory),rate(p.disk),"—"});
                    row->metric(2,p.cpu,p.cpu/100);
                    row->metric(3,p.memory,p.memory/qMax(1.,monitor.total));
                    row->metric(4,p.disk,qMax(0.,monitor.disk)/100*qMax(0.,p.disk)/qMax(1.,totalIo));
                    row->metric(5,-1,0);
                    row->setToolTip(5,"Linux does not expose network throughput per PID in procfs.");
                } else {
                    row=new Row(t,{p.name,pid,p.state,p.user,percent(p.cpu),mb(p.privateBytes),p.command});
                    row->metric(1,p.pid);
                    row->metric(4,p.cpu);
                    row->metric(5,p.privateBytes);
                }
                row->setIcon(0,processIcon(p.name));
                row->setToolTip(0,Qt::convertFromPlainText(p.command+"\nPID "+pid));
                row->setData(0,Qt::UserRole+1,pid+":"+QString::number(p.start));
                row->setData(0,Qt::UserRole+2,p.pid);
            }
        });
    }
    void summary(QTreeWidget *t) {
        auto &data=t==users ? monitor.users : monitor.apps;
        refreshTable(t,[&]{
            for (auto it=data.cbegin();it!=data.cend();++it) {
                auto &a=it.value();
                auto row=new Row(t,{it.key(),t==users ? percent(a.cpu) : QString::number(a.seconds,'f',2)+" s",mb(a.memory)});
                row->setData(0,Qt::UserRole+1,it.key());
                row->metric(1,t==users ? a.cpu : a.seconds);
                row->metric(2,a.memory);
                if (t==history) {
                    row->setIcon(0,processIcon(it.key()));
                    row->setText(3,a.hasIo ? mb(a.bytes) : "—");
                    row->metric(3,a.bytes);
                }
            }
        });
    }
    void loadStartup() {
        QMap<QString,QString> files;
        for (auto dir : QStringList{"/etc/xdg/autostart/",autoDir()})
            for (auto name : QDir(dir).entryList({"*.desktop"},QDir::Files)) files[name]=dir+name;
        refreshTable(startup,[&]{
            for (auto it=files.cbegin();it!=files.cend();++it) {
                auto keys=desktopKeys(readText(it.value()).split('\n'));
                if (keys.isEmpty()) continue;
                QString publisher=keys.value("X-GNOME-Autostart-Provider",keys.value("X-KDE-PluginInfo-Author","—"));
                auto row=new Row(startup,{keys.value("Name",it.key()),publisher,
                    keys["Hidden"].toLower()=="true" ? "Disabled" : "Enabled"});
                row->setIcon(0,appIcon(keys["Icon"]));
                row->setData(0,Qt::UserRole+1,it.key());
                row->setData(0,Qt::UserRole+2,it.value());
            }
        });
    }
    void switchStartup(QTreeWidgetItem *item) {
        QString path=item->data(0,Qt::UserRole+2).toString();
        QString file=item->data(0,Qt::UserRole+1).toString();
        bool enable=item->text(2)=="Disabled";
        QStringList lines=readText(path).split('\n');
        if (enable && !desktopKeys(lines).contains("Exec") && QFileInfo::exists("/etc/xdg/autostart/"+file))
            lines=readText("/etc/xdg/autostart/"+file).split('\n');
        int start=lines.indexOf("[Desktop Entry]");
        if (start<0) { QMessageBox::warning(this,"Startup","Cannot read desktop entry."); return; }
        for (int i=start+1;i<lines.size() && !lines[i].trimmed().startsWith('[');) {
            if (lines[i].section('=',0,0).trimmed()=="Hidden") lines.removeAt(i);
            else ++i;
        }
        lines.insert(start+1,enable ? "Hidden=false" : "Hidden=true");
        QSaveFile out(autoDir()+file);
        auto bytes=(lines.join('\n')+"\n").toUtf8();
        if (!QDir().mkpath(autoDir()) || !out.open(QIODevice::WriteOnly) ||
            out.write(bytes)!=bytes.size() || !out.commit())
            QMessageBox::warning(this,"Startup",out.errorString());
        loadStartup();
    }
    void fillServices() {
        refreshTable(services,[this]{
            for (auto it=units.cbegin();it!=units.cend();++it) {
                auto row=new Row(services,it.value());
                row->setData(0,Qt::UserRole+1,it.key());
                row->metric(1,row->text(1).toInt());
            }
        });
    }
    void initServices() {
        auto env=QProcessEnvironment::systemEnvironment();
        env.insert("LC_ALL","C");
        env.insert("SYSTEMD_COLORS","0");
        serviceList.setProcessEnvironment(env);
        serviceInfo.setProcessEnvironment(env);
        connect(&serviceList,&QProcess::finished,this,[this]{
            units.clear();
            for (auto line : QString::fromUtf8(serviceList.readAllStandardOutput()).split('\n')) {
                auto f=line.simplified().split(' ');
                if (f.size()>=5 && f[0].endsWith(".service"))
                    units[f[0]]={f[0],"—",f.mid(4).join(" "),f[3],"—"};
            }
            if (units.isEmpty()) {
                services->clear();
                new Row(services,{"Systemd unavailable","",QString::fromUtf8(serviceList.readAllStandardError())});
                return;
            }
            serviceInfo.start("systemctl",QStringList{"show","--no-pager","--property=Id,MainPID,UnitFileState"}+units.keys());
        });
        connect(&serviceInfo,&QProcess::finished,this,[this]{
            for (auto block : QString::fromUtf8(serviceInfo.readAllStandardOutput()).split("\n\n")) {
                QMap<QString,QString> fields;
                for (auto line : block.split('\n')) fields[line.section('=',0,0)]=line.section('=',1);
                QString name=fields["Id"];
                if (!units.contains(name)) continue;
                if (fields["MainPID"].toInt()) units[name][1]=fields["MainPID"];
                if (!fields["UnitFileState"].isEmpty()) units[name][4]=fields["UnitFileState"];
            }
            fillServices();
        });
        for (auto proc : {&serviceList,&serviceInfo})
            connect(proc,&QProcess::errorOccurred,this,[this,proc]{
                services->clear();
                new Row(services,{"Systemctl unavailable","",proc->errorString()});
            });
    }
    void render() {
        QWidget *page=tabs->currentWidget();
        if (page==procs || page==details) showTasks(page==procs ? procs : details);
        else if (page==history || page==users) summary(page==history ? history : users);
        else if (page==services && serviceList.state()==QProcess::NotRunning && serviceInfo.state()==QProcess::NotRunning)
            serviceList.start("systemctl",{"list-units","--type=service","--all","--no-pager","--plain","--no-legend","--full"});
        else if (tabs->currentIndex()==1) draw();
        updateButton();
    }
    void refresh() { monitor.sample(); render(); }
    static bool alive(const Process &p) {
        auto s=processStat(p.pid);
        return s.size()>=20 && s.first()!="Z" && s[19].toLongLong()==p.start;
    }
    void endTask(Process p) {
        if (p.pid<=1 || p.pid==getpid() || !alive(p)) return;
        QString target=QString("%1 (PID %2)").arg(p.name).arg(p.pid);
        if (QMessageBox::question(this,"End task","End "+target+"? Unsaved changes may be lost.",
            QMessageBox::Yes|QMessageBox::No,QMessageBox::No)!=QMessageBox::Yes || !alive(p)) return;
        if (::kill(p.pid,SIGTERM)) { QMessageBox::warning(this,"End task",QString::fromLocal8Bit(strerror(errno))); return; }
        QTimer::singleShot(3000,this,[this,p,target]{
            if (alive(p) && QMessageBox::question(this,"End task",target+" is still running. Force it to stop?",
                QMessageBox::Yes|QMessageBox::No,QMessageBox::No)==QMessageBox::Yes && alive(p) && ::kill(p.pid,SIGKILL))
                QMessageBox::warning(this,"End task",QString::fromLocal8Bit(strerror(errno)));
            refresh();
        });
    }
    void run() {
        auto command=QInputDialog::getText(this,"Create new task","Open");
        auto args=QProcess::splitCommand(command);
        if (args.empty()) return;
        auto program=args.takeFirst();
        if (!QProcess::startDetached(program,args)) QMessageBox::warning(this,"Run new task","Could not launch "+program);
        else if (minimize->isChecked()) showMinimized();
    }
    void menus() {
        auto file=menuBar()->addMenu("&File");
        file->addAction("Run new task",this,&TaskManager::run);
        file->addAction("Exit",this,&QWidget::close);
        auto options=menuBar()->addMenu("&Options");
        auto top=options->addAction("Always on top");
        minimize=options->addAction("Minimize on use");
        hideMin=options->addAction("Hide when minimized");
        for (auto a : {top,minimize,hideMin}) a->setCheckable(true);
        connect(top,&QAction::toggled,this,[this](bool on){ setWindowFlag(Qt::WindowStaysOnTopHint,on); show(); });
        tray.setIcon(windowIcon());
        tray.setToolTip(windowTitle());
        connect(&tray,&QSystemTrayIcon::activated,this,[this]{ showNormal(); raise(); activateWindow(); tray.hide(); });
        auto view=menuBar()->addMenu("&View");
        view->addAction("Refresh now",[this]{ if (tabs->currentWidget()==startup) loadStartup(); refresh(); })->setShortcut(Qt::Key_F5);
        auto speed=view->addMenu("Update speed");
        auto group=new QActionGroup(speed);
        for (auto title : QStringList{"High","Normal","Low","Paused"}) {
            int ms=QList<int>{500,1000,4000,0}.at(group->actions().size());
            auto a=speed->addAction(title,[this,ms]{ if (ms) timer.start(ms); else timer.stop(); });
            group->addAction(a);
            a->setCheckable(true);
            a->setChecked(ms==1000);
        }
    }
    void changeEvent(QEvent *e) override {
        QMainWindow::changeEvent(e);
        if (e->type()==QEvent::WindowStateChange && isMinimized() && hideMin->isChecked() && QSystemTrayIcon::isSystemTrayAvailable()) {
            tray.show();
            QTimer::singleShot(0,this,[this]{ if (isMinimized()) hide(); });
        }
    }
public:
    TaskManager() {
        setWindowTitle("Task Manager");
        setWindowIcon(QIcon::fromTheme("utilities-system-monitor",style()->standardIcon(QStyle::SP_ComputerIcon)));
        resize(1050,700);
        menus();
        auto body=new QWidget;
        setCentralWidget(body);
        auto layout=new QVBoxLayout(body);
        layout->setContentsMargins(0,0,0,0);
        layout->addWidget(tabs);
        procs=table("Processes",{"Name","Status","CPU","Memory","Disk","Network"},{280,124,106,128,138,112});
        tabs->addTab(performancePage(monitor,draw),"Performance");
        history=table("App history",{"Name","CPU time","Current memory","Disk I/O"},{235,125,150,130});
        startup=table("Startup",{"Name","Publisher","Status"},{260,215,120});
        users=table("Users",{"User","CPU","Memory"},{230,100,120});
        details=table("Details",{"Name","PID","Status","User name","CPU","Private memory","Description"},{190,90,104,120,94,170,272});
        services=table("Services",{"Name","PID","Description","Status","Startup type"},{260,90,360,114,140});
        initServices();
        auto footer=new QHBoxLayout;
        layout->setSpacing(0);
        footer->setContentsMargins(8,8,12,8);
        toggle->setIcon(style()->standardIcon(QStyle::SP_ArrowUp));
        action->setMinimumWidth(92);
        footer->addWidget(toggle);
        footer->addStretch();
        footer->addWidget(action);
        layout->addLayout(footer);
        toggle->setFlat(true);
        connect(toggle,&QPushButton::clicked,this,[this]{
            if (!compact) expanded=size();
            compact=!compact;
            tabs->setCurrentIndex(0);
            tabs->tabBar()->setVisible(!compact);
            menuBar()->setVisible(!compact);
            for (int i=1;i<6;++i) procs->setColumnHidden(i,compact);
            procs->setHeaderHidden(compact);
            toggle->setIcon(style()->standardIcon(compact ? QStyle::SP_ArrowDown : QStyle::SP_ArrowUp));
            toggle->setText(compact ? "More details" : "Fewer details");
            if (compact) tabs->setSizePolicy(QSizePolicy::Ignored,QSizePolicy::Ignored);
            else tabs->setSizePolicy(QSizePolicy::Expanding,QSizePolicy::Expanding);
            this->layout()->activate();
            resize(compact ? QSize(340,400) : expanded);
            render();
        });
        connect(action,&QPushButton::clicked,this,[this]{
            auto item=selected();
            if (!item) return;
            if (tabs->currentWidget()==startup) switchStartup(item);
            else endTask(monitor.tasks.value(item->data(0,Qt::UserRole+2).toInt()));
        });
        details->setContextMenuPolicy(Qt::CustomContextMenu);
        connect(details,&QWidget::customContextMenuRequested,this,[this](QPoint pos){
            auto item=details->itemAt(pos);
            if (!item) return;
            auto p=monitor.tasks.value(item->data(0,Qt::UserRole+2).toInt());
            auto path=QFileInfo("/proc/"+QString::number(p.pid)+"/exe").symLinkTarget();
            QMenu menu;
            menu.addAction("End task",[this,p]{ endTask(p); });
            menu.addAction("Open file location",[this,path]{
                if (QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(path).absolutePath())) && minimize->isChecked())
                    showMinimized();
            })->setEnabled(!path.isEmpty());
            menu.exec(details->viewport()->mapToGlobal(pos));
        });
        connect(tabs,&QTabWidget::currentChanged,this,[this]{
            if (tabs->currentWidget()==startup) loadStartup();
            render();
        });
        connect(&timer,&QTimer::timeout,this,&TaskManager::refresh);
        refresh();
        timer.start(1000);
    }
};

int main(int argc,char **argv) {
    QApplication app(argc,argv);
    app.setDesktopFileName("org.yuno.taskmanager");
    app.setStyle("Fusion");
    QPalette dark;
    dark.setColor(QPalette::Window,QColor("#1A1A1A"));
    dark.setColor(QPalette::Base,QColor("#1A1A1A"));
    dark.setColor(QPalette::Button,QColor("#2B2B2B"));
    dark.setColor(QPalette::Highlight,QColor("#0078D7"));
    for (auto role : {QPalette::Text,QPalette::WindowText,QPalette::ButtonText,QPalette::HighlightedText}) {
        dark.setColor(role,Qt::white);
        dark.setColor(QPalette::Disabled,role,QColor("#9E9E9E"));
    }
    app.setPalette(dark);
    QFont ui=app.font();
    ui.setPixelSize(13);
    app.setFont(ui);
    app.setStyleSheet(R"(
        QWidget {border-radius:0px;}
        QTabWidget::pane {border:0; border-bottom:1px solid #323232;}
        QMenuBar, QMenu, QTabWidget, QTabBar {background:#242424;}
        QMenuBar::item:selected, QMenu::item:selected {background:#344657;}
        QTabBar::tab {background:#242424; border:0; border-bottom:2px solid transparent; padding:7px 13px; color:#C3C7CB;}
        QTabBar::tab:!selected:hover, QPushButton:hover {background:#383838;}
        QTabBar::tab:selected {color:white; border-bottom-color:#0078D7;}
        QTreeView {border:0; selection-background-color:#0078D7;}
        QTreeView::item {height:28px; padding:0 9px; border:0; border-right:1px solid #323232;}
        QTreeView::item:selected:!active {background:#323232;}
        QHeaderView, QHeaderView::section {background:#242424; color:#BBBBBB;}
        QHeaderView::section {padding:6px 8px; border:0; border-right:1px solid #323232; border-bottom:1px solid #323232;}
        QPushButton {background:#2B2B2B; padding:4px 12px; border:1px solid #555555;}
        QPushButton:flat {background:transparent; border-color:transparent; padding:4px;}
        QPushButton:focus, QPushButton:hover {border-color:#0078D7;}
        QPushButton:pressed {background:#0078D7;}
        QPushButton:disabled {color:#9E9E9E; background:#242424;}
    )");
    TaskManager window;
    window.show();
    return app.exec();
}
