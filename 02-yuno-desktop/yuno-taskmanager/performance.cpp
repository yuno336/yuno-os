#include "monitor.h"

namespace {
void chart(QPainter &p, QRect r, const Device &d, int channel, bool mini=false) {
    if (r.width()<5 || r.height()<5 || channel>=d.history.size()) return;
    p.save();
    p.setClipRect(r);
    r.adjust(0,0,-1,-1);
    QColor color = d.color;
    if (p.background().color().lightness()<100) color=color.lighter(130);
    if (!mini) {
        QColor grid=color;
        grid.setAlpha(48);
        p.setPen(grid);
        int cols=qMax(5,r.width()/65);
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
    p.setPen(color);
    p.drawRect(r);
    if (!line.isEmpty()) {
        auto fill=line;
        fill << QPointF(line.last().x(),r.bottom()) << QPointF(line.first().x(),r.bottom());
        QColor shade=color;
        shade.setAlpha(22);
        p.setPen(Qt::NoPen);
        p.setBrush(shade);
        p.drawPolygon(fill);
        p.setPen(color);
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

class Panel : public QWidget {
public:
    Device data;
    bool cores=true;
    Panel() {
        setMinimumSize(460,385);
        setToolTip("Right-click the CPU graph to change the view");
    }
    void contextMenuEvent(QContextMenuEvent *e) override {
        if (data.id!="cpu") return;
        QMenu menu;
        auto toggle=menu.addAction(cores ? "Overall utilization" : "Logical processors");
        if (menu.exec(e->globalPos())==toggle) { cores=!cores; update(); }
    }
    void paintEvent(QPaintEvent *) override {
        const auto &d=data;
        if (d.values.isEmpty()) return;
        QPainter p(this);
        p.setBackground(palette().base());
        p.fillRect(rect(),palette().base());
        p.setPen(palette().text().color());
        int w=width()-48;
        label(p,{22,10,150,40},d.title,28);
        label(p,{175,18,w-151,30},d.model,15,Qt::AlignRight);
        bool multi=cores && d.id=="cpu" && d.values.size()>1;
        bool sub=d.id.startsWith("disk:") || d.id.startsWith("gpu:");
        bool mem=d.id=="mem";
        int h=height()-207-(sub ? 94 : mem ? 55 : 0);
        auto heading=[&](int top,int i) {
            label(p,{24,top,w-105,18},multi ? "% Utilization over 60 seconds" : d.captions[i],12);
            QString max="100%";
            if (d.id.startsWith("net:")) max=QString::number(d.scale(i),'f',1)+" Kbps";
            if (i==1 && d.id.startsWith("disk:")) max=rate(d.scale(i));
            label(p,{24,top,w,18},max,12,Qt::AlignRight);
        };
        heading(51,0);
        if (multi) {
            int n=d.values.size()-1;
            int cols=n==8 ? 4 : qCeil(qSqrt(n*1.45));
            int rows=(n+cols-1)/cols;
            for (int i=0;i<n;++i)
                chart(p,{24+i%cols*(w+4)/cols,69+i/cols*(h+4)/rows,(w+4)/cols-4,(h+4)/rows-4},d,i+1);
        } else chart(p,{24,69,w,h},d,0);
        int y=69+h;
        label(p,{24,y,w,16},"60 seconds",11);
        label(p,{24,y,w,16},"0",11,Qt::AlignRight);
        if (sub) {
            heading(y+17,1);
            chart(p,{24,y+35,w,57},d,1);
        }
        if (mem) {
            label(p,{24,y+18,w,16},"Memory composition",12);
            p.save();
            p.setPen(d.color);
            p.drawRect(24,y+35,w-1,27);
            QColor fill=d.color;
            fill.setAlpha(55);
            p.fillRect(25,y+36,int((w-2)*d.values.first()/100),26,fill);
            p.restore();
        }
        int col=qMin(200,w/3);
        for (int i=0;i<d.stats.size();++i) {
            int x=24+i%3*col, top=height()-112+i/3*51;
            label(p,{x,top,col-4,18},d.stats[i].first,12);
            label(p,{x,top+17,col-4,27},d.stats[i].second,18);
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
    split->setSizes({211,850});
    split->setStretchFactor(1,1);
    split->setChildrenCollapsible(false);
    list->setMinimumWidth(185);
    list->setIconSize({60,44});
    list->setFrameShape(QFrame::NoFrame);
    QObject::connect(list,&QListWidget::currentRowChanged,panel,[panel,&monitor](int i){
        panel->data=monitor.hardware.value(i);
        panel->update();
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
            QPixmap icon(60,44);
            icon.fill(list->palette().base().color());
            QPainter p(&icon);
            p.setBackground(list->palette().base());
            chart(p,icon.rect(),d,0,true);
            p.end();
            item->setIcon(icon);
        }
        while (list->count()>monitor.hardware.size()) delete list->takeItem(list->count()-1);
        list->setCurrentRow(current);
        panel->data=monitor.hardware.value(current);
        panel->update();
    };
    return split;
}
