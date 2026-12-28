#include <QtWidgets>

using Object = QJsonObject;
static QString field(const Object &o, const QString &key) {
    return o.value(key).toVariant().toString();
}
static qint64 sizeOf(const Object &o) { return o["size"].toInteger(); }
static QString capacity(qint64 bytes) {
    return QLocale::c().formattedDataSize(bytes, 2, QLocale::DataSizeTraditionalFormat);
}
static QString label(const Object &o) {
    QString name = field(o,"label");
    if (name.isEmpty()) name = "/dev/" + field(o,"name");
    QString mount = field(o,"mountpoint");
    return mount.isEmpty() ? name : name + " (" + mount + ")";
}
static QString status(const Object &o) {
    QString kind = field(o,"parttypename");
    if (kind.isEmpty()) kind = field(o,"type") == "part" ? "Primary" : field(o,"type");
    if (field(o,"type") == "part" && !kind.endsWith("partition",Qt::CaseInsensitive))
        kind += " Partition";
    if (field(o,"mountpoint") == "/") kind.prepend("System, ");
    return "Healthy (" + kind + ")";
}
static void openMount(const QString &path) {
    if (path.startsWith('/')) QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

struct Segment {
    Object volume;
    qint64 bytes;
    QRect rect;
    QString text() const {
        if (volume.isEmpty()) return capacity(bytes) + "\nUnallocated";
        return label(volume) + "\n" + capacity(bytes) + " " + field(volume,"fstype")
            + "\n" + status(volume);
    }
};

class DiskRow : public QWidget {
    QList<Segment> parts;
    QString info;
    QAction *refresh;
public:
    DiskRow(int index, const Object &disk, QAction *action) : refresh(action) {
        QString type = disk["rm"].toBool() ? "Removable" : field(disk,"tran").toUpper();
        if (type == "NVME") type = "NVMe";
        if (type.isEmpty()) type = "Basic";
        info = QString("Disk %1\n%2\n%3\n%4").arg(index).arg(type,capacity(sizeOf(disk)),
            sizeOf(disk) ? "Online" : "No media");
        setToolTip(field(disk,"model"));
        QMap<qint64,Object> ordered;
        qint64 next = 0;
        for (auto child : disk["children"].toArray()) {
            Object part = child.toObject();
            if (field(part,"type") != "part") continue;
            QFile start("/sys/class/block/" + field(part,"kname") + "/start");
            qint64 offset = start.open(QIODevice::ReadOnly) ? start.readAll().trimmed().toLongLong()*512 : next;
            ordered.insert(offset,part);
            next = offset + sizeOf(part);
        }
        // Ignore alignment padding and GPT metadata. Extended partitions may overlap logical ones.
        qint64 end = 0;
        auto gap = [&](qint64 pos) {
            if (pos-end > 1024*1024) parts.append(Segment{{},pos-end,{}});
        };
        for (auto it = ordered.cbegin(); it != ordered.cend(); ++it) {
            if (field(it.value(),"parttypename").contains("extended",Qt::CaseInsensitive)) continue;
            gap(it.key());
            parts.append(Segment{it.value(),sizeOf(it.value()),{}});
            end = qMax(end,it.key()+sizeOf(it.value()));
        }
        if (ordered.isEmpty() && (!field(disk,"fstype").isEmpty() || disk.contains("children")))
            parts.append(Segment{disk,sizeOf(disk),{}});
        else gap(sizeOf(disk));
        setMinimumSize(130 + 92*parts.size(),qMax(106,6*fontMetrics().height()));
        setSizePolicy(QSizePolicy::Expanding,QSizePolicy::Fixed);
    }
    void resizeEvent(QResizeEvent *) override {
        int x = 124;
        double remaining = 0;
        for (const auto &s : parts) remaining += s.bytes;
        // Reserve a readable minimum for small boot and recovery volumes.
        double flexible = width()-x-4;
        QList<qint64> sizes;
        for (const auto &s : parts) sizes.append(s.bytes);
        std::sort(sizes.begin(),sizes.end());
        qint64 small = -1;
        for (auto size : sizes) {
            if (flexible*size/qMax(1.,remaining)>=90) break;
            small=size;
            flexible-=90;
            remaining-=size;
        }
        for (auto &s : parts) {
            int share=90;
            if (s.bytes>small) {
                share=qRound(flexible*s.bytes/qMax(1.,remaining));
                flexible-=share;
                remaining-=s.bytes;
            }
            s.rect = QRect(x,5,share-3,height()-10);
            x += share;
        }
    }
    void paintEvent(QPaintEvent *) override {
        QPainter p(this);
        p.fillRect(rect(),palette().window());
        p.setPen(palette().mid().color());
        p.drawRect(rect().adjusted(0,0,-1,-1));
        p.drawLine(120,0,120,height());
        p.setPen(palette().windowText().color());
        p.drawText(QRect(10,3,108,height()-6),Qt::AlignVCenter,info);
        for (const auto &s : parts) {
            QRect r = s.rect;
            p.fillRect(r, palette().base());
            p.fillRect(r.adjusted(1,1,-1,16-r.height()),s.volume.isEmpty() ? QColor("#161616") : QColor("#003399"));
            p.setPen(QColor("#999999"));
            p.drawRect(r.adjusted(0,0,-1,-1));
            p.setPen(palette().text().color());
            int h = fontMetrics().height(), y = r.center().y()+8-3*h/2;
            for (const auto &line : s.text().split('\n')) {
                p.drawText(QRect(r.x()+5,y,r.width()-10,h),Qt::AlignVCenter,
                           fontMetrics().elidedText(line,Qt::ElideRight,r.width()-10));
                y += h;
            }
        }
    }
    bool event(QEvent *e) override {
        if (e->type()==QEvent::ToolTip) {
            auto help = static_cast<QHelpEvent*>(e);
            for (const auto &s : parts) if (s.rect.contains(help->pos())) {
                QToolTip::showText(help->globalPos(),Qt::convertFromPlainText(s.text()),this,s.rect);
                return true;
            }
        }
        return QWidget::event(e);
    }
    void contextMenuEvent(QContextMenuEvent *e) override {
        QMenu menu;
        for (const auto &s : parts) if (s.rect.contains(e->pos())) {
            QString path = field(s.volume,"mountpoint");
            if (path.startsWith('/')) menu.addAction("Open in Explorer",[path]{ openMount(path); });
        }
        menu.addAction(refresh);
        menu.exec(e->globalPos());
    }
};

class Manager : public QMainWindow {
    QTreeWidget *table = new QTreeWidget;
    QScrollArea *map = new QScrollArea;
    QAction *refresh;
    QProcess scan;
    void volume(const Object &o) {
        qint64 total = o["fssize"].toInteger(), free = o["fsavail"].toInteger(-1);
        bool known = total>0 && free>=0;
        auto item = new QTreeWidgetItem(table, {label(o),"Simple","Basic",field(o,"fstype"),status(o),
            capacity(total>0 ? total : sizeOf(o)), known ? capacity(free) : "—",
            known ? QString::number(100.*free/total,'f',1)+"%" : "—",field(o,"mountpoint")});
        item->setIcon(0,QIcon::fromTheme("drive-harddisk"));
        for (auto child : o["children"].toArray()) volume(child.toObject());
    }
    void reload() {
        if (scan.state()!=QProcess::NotRunning) return;
        scan.start("lsblk",{"-J","-b","-o","NAME,KNAME,TYPE,FSTYPE,LABEL,MOUNTPOINT,SIZE,FSSIZE,FSAVAIL,FSUSE%,PARTTYPENAME,TRAN,MODEL,RM"});
    }
    void display() {
        auto disks = QJsonDocument::fromJson(scan.readAllStandardOutput()).object()["blockdevices"].toArray();
        if (scan.exitCode() || disks.isEmpty()) {
            statusBar()->showMessage("No disk data available. "+QString::fromLocal8Bit(scan.readAllStandardError()));
            return;
        }
        table->clear();
        auto rows = new QWidget;
        auto layout = new QVBoxLayout(rows);
        layout->setContentsMargins(0,4,0,0);
        layout->setSpacing(1);
        int n = 0;
        for (auto entry : disks) {
            auto disk = entry.toObject();
            if (field(disk,"type")!="disk") continue;
            layout->addWidget(new DiskRow(n++,disk,refresh));
            if (!field(disk,"fstype").isEmpty()) volume(disk);
            else for (auto child : disk["children"].toArray()) volume(child.toObject());
        }
        layout->addStretch();
        map->setWidget(rows);
        statusBar()->showMessage(QString("%1 disks     %2 volumes").arg(n).arg(table->topLevelItemCount()),3000);
    }
public:
    Manager() {
        setWindowTitle("Disk Management");
        setWindowIcon(QIcon::fromTheme("org.yuno.diskmanager", QIcon::fromTheme("drive-harddisk")));
        resize(1080,650);
        menuBar()->addMenu("&File")->addAction("Exit",this,&QWidget::close);
        auto action = menuBar()->addMenu("&Action");
        action->addAction("Rescan Disks",this,&Manager::reload);
        refresh = action->addAction("Refresh",this,&Manager::reload);
        refresh->setShortcut(Qt::Key_F5);
        auto view = menuBar()->addMenu("&View");
        auto toggle = view->addAction("Graphical View");
        toggle->setCheckable(true);
        toggle->setChecked(true);
        connect(toggle,&QAction::toggled,map,&QWidget::setVisible);
        menuBar()->addMenu("&Help")->addAction("About Disk Management",[this]{
            QMessageBox::about(this,windowTitle(),"Yuno OS Disk Management\nHealthy denotes a detected volume. Hardware health is not tested.");
        });
        auto splitter = new QSplitter(Qt::Vertical);
        setCentralWidget(splitter);
        splitter->addWidget(table);
        splitter->addWidget(map);
        splitter->setSizes({280,320});
        map->setWidgetResizable(true);
        table->setRootIsDecorated(false);
        table->setHeaderLabels({"Volume","Layout","Type","File System","Status","Capacity","Free Space","% Free","Mount Point"});
        int widths[] = {165,65,60,90,250,90,95,65,150};
        for (int i=0;i<9;++i) table->setColumnWidth(i,widths[i]);
        connect(table,&QTreeWidget::itemDoubleClicked,this,[](QTreeWidgetItem *item){ openMount(item->text(8)); });
        table->setContextMenuPolicy(Qt::CustomContextMenu);
        connect(table,&QWidget::customContextMenuRequested,this,[this](QPoint position){
            auto item=table->itemAt(position);
            QString path=item ? item->text(8) : QString();
            QMenu menu;
            if (path.startsWith('/')) menu.addAction("Open in Explorer",[path]{ openMount(path); });
            menu.addAction(refresh);
            menu.exec(table->viewport()->mapToGlobal(position));
        });
        auto legend = new QLabel("<span style='color:#161616'>■</span> Unallocated   <span style='color:#003399'>■</span> Primary partition");
        statusBar()->addPermanentWidget(legend,1);
        connect(&scan,&QProcess::finished,this,&Manager::display);
        connect(&scan,&QProcess::errorOccurred,this,[this]{ statusBar()->showMessage(scan.errorString()); });
        reload();
    }
};

int main(int argc,char **argv) {
    QApplication app(argc,argv);
    app.setDesktopFileName("org.yuno.diskmanager");
    app.setStyle("Fusion");
    app.setStyleSheet("QWidget {border-radius:0px;} QHeaderView::section {background:palette(button);color:palette(button-text);border:1px solid palette(mid);padding:2px;} QTreeView::item {padding:1px;}");
    Manager window;
    window.show();
    return app.exec();
}
