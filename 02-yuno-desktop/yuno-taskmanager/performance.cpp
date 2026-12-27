#include "monitor.h"

namespace {
void chart(QPainter &p, QRect r, const Device &d, int channel, bool mini=false) {
    if (r.width()<5 || r.height()<5 || channel>=d.history.size()) return;
    p.save();
    p.setClipRect(r);
    r.adjust(0,0,-1,-1);
    QColor color = d.color.lighter(145);

    if (!mini) {
        QColor grid=color;
        grid.setAlpha(42);
        p.setPen(grid);
        int cols=r.width()<360 ? 6 : 12;
        for (int i=1;i<cols;++i) {
            int x=r.left()+i*r.width()/cols;
            p.drawLine(x,r.top(),x,r.bottom());
        }
        for (int i=1;i<10;++i) {
            int y=r.top()+i*r.height()/10;
            p.drawLine(r.left(),y,r.right(),y);
        }
    }
    const auto &samples=d.history[channel];
    double scale=d.scale(channel);
    QPolygonF line;
    for (const auto &sample : samples) {
        if (sample.y()<0) { line.clear(); continue; }
        line << QPointF(r.right()-(samples.last().x()-sample.x())*r.width()/60.,
                        r.bottom()-r.height()*sample.y()/scale);
    }
    QColor frame=color;
    frame.setAlpha(145);
    p.setPen(frame);
    p.drawRect(r);
    if (!line.isEmpty()) {
        auto fill=line;
        fill << QPointF(line.last().x(),r.bottom()) << QPointF(line.first().x(),r.bottom());
        QColor shade=color;
        shade.setAlpha(22);
        p.setPen(Qt::NoPen);
        p.setBrush(shade);
        p.drawPolygon(fill);
        p.setPen(QPen(color,mini ? 1.25 : 1.5,Qt::SolidLine,Qt::RoundCap,Qt::RoundJoin));
        p.setRenderHint(QPainter::Antialiasing);
        p.drawPolyline(line);
    } else if (!mini) p.drawText(r,Qt::AlignCenter,"Counter unavailable");
    p.restore();
}
void label(QPainter &p, QRect r, QString text, int size, int align=Qt::AlignLeft) {
    QFont f=p.font();
    f.setPixelSize(size);
    p.setFont(f);
    p.drawText(r,align|Qt::AlignVCenter,p.fontMetrics().elidedText(text,Qt::ElideRight,r.width()));
}

class DeviceRow : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    void paint(QPainter *p,const QStyleOptionViewItem &o,const QModelIndex &index) const override {
        p->save();
        const QRect r=o.rect;
        p->setClipRect(r);
        if (o.state & QStyle::State_Selected) {
            p->fillRect(r,QColor("#263746"));
            p->fillRect(r.left(),r.top()+6,2,r.height()-12,QColor("#0078D7"));
        } else if (o.state & QStyle::State_MouseOver) {
            p->fillRect(r,QColor("#2B2B2B"));
        }
        index.data(Qt::DecorationRole).value<QIcon>().paint(p,r.left()+10,r.top()+11,60,44);
        auto lines=index.data().toString().split('\n');
        int y=r.top()+(r.height()-21-16*(int(lines.size())-1))/2;
        p->setPen(Qt::white);
        label(*p,{r.left()+80,y,r.width()-88,21},lines.first(),15);
        p->setPen(QColor("#B6BBC1"));
        for (int i=1;i<lines.size();++i)
            label(*p,{r.left()+80,y+21+(i-1)*16,r.width()-88,16},lines[i],12);
        p->restore();
    }
};

class Panel : public QWidget {
public:
    Device data;
    bool cores=true;
    Panel() {
        setMinimumSize(460,385);
    }
    void setDevice(const Device &device) {
        data=device;
        setToolTip(data.id=="cpu" ? "Right-click the CPU graph to change the view" : data.model);
        update();
    }
    void contextMenuEvent(QContextMenuEvent *e) override {
        if (data.id!="cpu") return;
        QMenu menu;
        auto toggle=menu.addAction(cores ? "Overall utilization" : "Logical processors");
        if (menu.exec(e->globalPos())==toggle) { cores=!cores; update(); }
    }
    void paintEvent(QPaintEvent *) override {
        const auto &d=data;

        QPainter p(this);
        p.fillRect(rect(),QColor("#1A1A1A"));
        if (d.values.isEmpty()) return;
        p.setPen(Qt::white);
        int w=width()-48;
        const QString value=d.id.startsWith("net:") ? QString::number(d.values.first(),'f',1)+" Kbps"
                                                        : percent(d.values.first());
        p.save();
        QFont metric=p.font();
        metric.setPixelSize(24);
        metric.setBold(true);
        p.setFont(metric);
        int valueWidth=qMin(w/2,p.fontMetrics().horizontalAdvance(value)+6);
        p.setPen(d.color.lighter(145));
        label(p,{24+w-valueWidth,6,valueWidth,42},value,24,Qt::AlignRight);
        p.restore();
        label(p,{24,4,w-valueWidth-12,32},d.title,24);
        p.setPen(QColor("#B6BBC1"));
        label(p,{24,36,w-valueWidth-12,18},d.model,12);
        bool multi=cores && d.id=="cpu" && d.values.size()>1;
        bool sub=d.id.startsWith("disk:") || d.id.startsWith("gpu:");
        bool mem=d.id=="mem";
        p.setPen(QColor("#B6BBC1"));
        int h=height()-231-(sub ? 94 : mem ? 55 : 0);
        auto heading=[&](int top,int i) {
            label(p,{24,top,w-105,18},multi ? "% Utilization over 60 seconds" : d.captions[i],12);
            QString max="100%";
            if (d.id.startsWith("net:")) max=QString::number(d.scale(i),'f',1)+" Kbps";
            if (i==1 && d.id.startsWith("disk:")) max=rate(d.scale(i));
            label(p,{24,top,w,18},max,12,Qt::AlignRight);
        };
        heading(65,0);
        if (multi) {
            int n=d.values.size()-1;
            int cols=n==8 ? 4 : qCeil(qSqrt(n*1.45));
            int rows=(n+cols-1)/cols;
            constexpr int gap=6;
            for (int i=0;i<n;++i) {
                int x=i%cols, y=i/cols;
                int left=x*(w+gap)/cols, top=y*(h+gap)/rows;
                chart(p,{24+left,83+top,(x+1)*(w+gap)/cols-left-gap,
                         (y+1)*(h+gap)/rows-top-gap},d,i+1);
            }
        } else chart(p,{24,83,w,h},d,0);
        int y=83+h;
        label(p,{24,y,w,16},"60 seconds",11);
        label(p,{24,y,w,16},"0",11,Qt::AlignRight);
        if (sub) {
            heading(y+17,1);
            chart(p,{24,y+35,w,57},d,1);
        }
        if (mem) {
            label(p,{24,y+18,w,16},"Memory composition",12);
            p.save();
            p.setPen(d.color.lighter(145));
            p.drawRect(24,y+35,w-1,27);
            QColor fill=d.color.lighter(145);
            fill.setAlpha(55);
            p.fillRect(25,y+36,int((w-2)*d.values.first()/100),26,fill);
            p.restore();
        }
        int col=qMin(380,w/2);
        for (int i=0;i<d.stats.size();++i) {
            int x=24+i%2*col, top=height()-112+i/2*32;
            int keyWidth=qMin(145,col/2);
            p.setPen(QColor("#B6BBC1"));
            label(p,{x,top,keyWidth-6,26},d.stats[i].first,12);
            p.setPen(Qt::white);
            label(p,{x+keyWidth,top,col-keyWidth-10,26},d.stats[i].second,14);
        }
    }
};
}

QWidget *performancePage(Monitor &monitor, std::function<void()> &refresh) {
    auto split=new QSplitter;
    auto list=new QListWidget;
    auto panel=new Panel;
    split->addWidget(list);
    split->addWidget(panel);
    split->setHandleWidth(1);
    split->setStyleSheet("QSplitter::handle {background:#323232;}");
    split->setSizes({232,850});
    list->setStyleSheet("QListWidget {background:#1A1A1A;}");
    list->setItemDelegate(new DeviceRow(list));
    list->setMouseTracking(true);
    list->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    split->setStretchFactor(1,1);
    split->setChildrenCollapsible(false);
    list->setMinimumWidth(185);
    list->setIconSize({60,44});
    list->setFrameShape(QFrame::NoFrame);
    QObject::connect(list,&QListWidget::currentRowChanged,panel,[panel,&monitor](int i){
        panel->setDevice(monitor.hardware.value(i));
    });
    refresh=[list,panel,&monitor] {
        QString selected=panel->data.id;
        int current=0;
        for (int i=0;i<monitor.hardware.size();++i) {
            const Device &d=monitor.hardware.at(i);
            if (d.id==selected) current=i;
            auto item=list->item(i);
            if (!item) item=new QListWidgetItem(list);
            item->setSizeHint({180,66});
            item->setText(d.title+"\n"+d.summary);
            item->setToolTip(d.model+"\n"+d.summary);
            const auto ratio=list->devicePixelRatioF();
            QPixmap icon(QSize(60,44)*ratio);
            icon.setDevicePixelRatio(ratio);
            icon.fill(QColor("#1A1A1A"));
            QPainter p(&icon);
            chart(p,{0,0,60,44},d,0,true);
            p.end();
            item->setIcon(icon);
        }
        while (list->count()>monitor.hardware.size()) delete list->takeItem(list->count()-1);
        list->setCurrentRow(current);
        panel->setDevice(monitor.hardware.value(current));
    };
    return split;
}
