#include "monitor.h"
#include <unistd.h>
#include <utmpx.h>

static constexpr double MiB = 1048576.;
QString readText(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return {};
    return QString::fromLocal8Bit(f.readAll()).trimmed();
}
static QString decimal(double x) { return QString::number(x,'f',1); }
QString percent(double x) { return x<0 ? "—" : decimal(x)+"%"; }
QString gb(double x) { return decimal(x/MiB/1024)+" GB"; }
QString rate(double x) {
    if (x<0) return "—";
    return x<MiB ? decimal(x/1024)+" KB/s" : decimal(x/MiB)+" MB/s";
}
QStringList processStat(int pid) {
    QString stat = readText("/proc/"+QString::number(pid)+"/stat");
    // The parenthesized comm field can contain spaces and closing parentheses.
    return stat.mid(stat.lastIndexOf(')')+2).split(' ',Qt::SkipEmptyParts);
}
double Device::scale(int channel) const {
    if ((channel==0 && !id.startsWith("net:")) || id=="cpu" || id.startsWith("gpu:")) return 100;
    double peak = 1;
    for (auto point : history.value(channel)) peak = qMax(peak,point.y());
    return peak;
}
Monitor::Monitor() {
    clock.start();
    smiPath = QStandardPaths::findExecutable("nvidia-smi");
    QObject::connect(&smi,&QProcess::finished,&smi,[this]{
        nvidia.clear();
        for (auto line : QString::fromLocal8Bit(smi.readAllStandardOutput()).split('\n')) {
            auto fields = line.trimmed().split(", ");
            if (fields.size()==6) nvidia.insert(fields.first().right(12).toLower(),fields);
        }
    });
}
double Monitor::delta(const QString &key,double value) {
    double old = counters.value(key,value);
    counters[key] = value;
    return qMax(0.,value-old);
}
void Monitor::sample() {
    now = clock.elapsed()/1000.;
    double elapsed = qMax(.001,now-previous);
    previous = now;
    logical = qMax(1L,sysconf(_SC_NPROCESSORS_ONLN));
    processes(elapsed);
    devices(elapsed);
}
void Monitor::processes(double elapsed) {
    const double hz = sysconf(_SC_CLK_TCK), page = sysconf(_SC_PAGESIZE);
    QMap<int,Process> fresh;
    users.clear();
    QSet<QString> loggedIn{QFileInfo("/proc/self").owner()};
    setutxent();
    while (auto session=getutxent()) {
        if (session->ut_type==USER_PROCESS)
            loggedIn.insert(QString::fromLocal8Bit(session->ut_user,strnlen(session->ut_user,sizeof(session->ut_user))));
    }
    endutxent();
    QDir sessions("/run/systemd/sessions");
    for (const auto &name : sessions.entryList(QDir::Files)) {
        auto lines=readText(sessions.filePath(name)).split('\n');
        if (!lines.contains("CLASS=user")) continue;
        for (const auto &line : lines)
            if (line.startsWith("USER=")) loggedIn.insert(line.mid(5));
    }
    threads = 0;
    for (auto &app : apps) app.memory = 0;
    for (auto id : QDir("/proc").entryList(QDir::Dirs|QDir::NoDotAndDotDot,QDir::Unsorted)) {
        Process p;
        p.pid = id.toInt();
        if (!p.pid) continue;
        QString base = "/proc/"+id+"/";
        auto stat = processStat(p.pid);
        if (stat.size()<20) continue;
        p.kernelThread = (stat[6].toUInt() & 0x00200000u) != 0; // PF_KTHREAD, /proc/PID/stat field 9
        p.start = stat[19].toLongLong();
        p.ticks = stat[11].toLongLong()+stat[12].toLongLong();
        p.name = readText(base+"comm");
        if (p.name.isEmpty()) continue;
        p.command = readText(base+"cmdline").replace(QChar(0),' ').trimmed();
        p.user = QFileInfo(base).owner();
        static const QMap<QString,QString> states{{"R","Running"},{"S","Sleeping"},{"D","Waiting"},
            {"T","Stopped"},{"Z","Zombie"},{"I","Idle"},{"t","Tracing"}};
        p.state = states.value(stat[0],stat[0]);
        threads += stat[17].toInt();
        auto mem = readText(base+"statm").split(' ');
        p.memory = mem.value(1).toDouble()*page;
        p.privateBytes = qMax(0.,p.memory-mem.value(2).toDouble()*page);
        for (const auto &line : readText(base+"io").split('\n')) {
            if (line.startsWith("read_bytes:") || line.startsWith("write_bytes:"))
                p.io = qMax<qint64>(0,p.io)+line.section(':',1).trimmed().toLongLong();
        }
        Process old = tasks.value(p.pid);
        bool same = old.pid && p.start==old.start;
        double seconds = (p.ticks-(same ? old.ticks : 0))/hz;
        if (same) p.cpu = qBound(0.,seconds*100/elapsed/logical,100.);
        auto &app = apps[p.name];
        app.seconds += qMax(0.,seconds);
        app.memory += p.memory;
        if (p.io>=0) {
            app.hasIo = true;
            auto bytes = qMax<qint64>(0,p.io-(same && old.io>=0 ? old.io : 0));
            app.bytes += bytes;
            if (same && old.io>=0) p.disk = bytes/elapsed;
        }
        if (loggedIn.contains(p.user)) {
            auto &user = users[p.user];
            user.cpu += p.cpu;
            user.memory += p.memory;
        }
        fresh.insert(p.pid,p);
    }
    tasks.swap(fresh);
}
void Monitor::devices(double elapsed) {
    QList<Device> next;
    auto add = [&](Device d) {
        for (const auto &old : std::as_const(hardware))
            if (old.id==d.id) d.history = old.history;
        d.history.resize(d.values.size());
        for (int i=0;i<d.values.size();++i) {
            auto &points = d.history[i];
            while (!points.empty() && points.first().x()<now-60) points.removeFirst();
            points.append(QPointF(now,d.values[i]));
        }
        next.append(d);
    };
    Device c;
    c.id="cpu"; c.title="CPU"; c.color=QColor("#117DBB");
    for (const auto &line : readText("/proc/stat").split('\n')) {
        if (!line.startsWith("cpu")) break;
        auto fields = line.simplified().split(' ');
        double ticks = 0;
        for (int i=1;i<=8;++i) ticks += fields.value(i).toDouble();
        double all = delta(fields[0],ticks);
        double idle = delta(fields[0]+"idle",fields.value(4).toDouble()+fields.value(5).toDouble());
        c.values << (all>0 ? qBound(0.,100*(all-idle)/all,100.) : 0.);
        c.captions << (c.values.size()==1 ? "Utilization" : "CPU "+QString::number(c.values.size()-2));
    }
    cpu = c.values.value(0);
    double mhz=0;
    int count=0;
    for (auto line : readText("/proc/cpuinfo").split('\n')) {
        if (line.startsWith("model name")) c.model=line.section(':',1).trimmed();
        if (line.startsWith("cpu MHz")) { mhz+=line.section(':',1).toDouble(); ++count; }
    }
    QString speed = count ? QString::number(mhz/count/1000,'f',2)+" GHz" : "—";
    int up = int(readText("/proc/uptime").section(' ',0,0).toDouble());
    c.summary=percent(cpu)+"  "+speed;
    c.stats={{"Utilization",percent(cpu)},{"Speed",speed},{"Processes",QString::number(tasks.size())},
        {"Threads",QString::number(threads)},{"Logical processors",QString::number(logical)},
        {"Up time",QString::number(up/86400)+":"+QTime(0,0).addSecs(up).toString("hh:mm:ss")}};
    add(c);

    QMap<QString,double> mem;
    for (auto line : readText("/proc/meminfo").split('\n'))
        mem[line.section(':',0,0)] = line.simplified().section(' ',1,1).toDouble()*1024;
    total = mem["MemTotal"];
    double used = total-mem["MemAvailable"];
    memory = 100*used/qMax(1.,total);
    Device m;
    m.id="mem"; m.title="Memory"; m.model=gb(total); m.color=QColor("#8B12AE");
    m.summary=decimal(used/MiB/1024)+"/"+m.model+" ("+QString::number(qRound(memory))+"%)";
    m.values={memory}; m.captions={"Memory usage"};
    m.stats={{"In use",gb(used)},{"Available",gb(total-used)},{"Cached",gb(mem["Cached"])},
             {"Swap used",gb(mem["SwapTotal"]-mem["SwapFree"])}};
    add(m);

    int index=0;
    disk=-1;
    for (auto name : QDir("/sys/block").entryList(QDir::Dirs|QDir::NoDotAndDotDot)) {
        QString path="/sys/block/"+name+"/";
        if (QFileInfo(path).canonicalFilePath().contains("/virtual/") || name.startsWith("sr")) continue;
        auto s=readText(path+"stat").simplified().split(' ');
        if (s.size()<10) continue;
        Device d;
        d.id="disk:"+name; d.title="Disk "+QString::number(index++);
        d.color=QColor("#4DA60C"); d.model=readText(path+"device/model");
        double active=qMin(100.,delta(d.id,s[9].toDouble())/elapsed/10);
        double read=delta(d.id+"-r",s[2].toDouble())*512/elapsed;
        double write=delta(d.id+"-w",s[6].toDouble())*512/elapsed;
        disk=qMax(disk,active);
        d.summary=name+"   "+percent(active);
        d.values={active,read+write}; d.captions={"Active time","Disk transfer rate"};
        d.stats={{"Active time",percent(active)},{"Read speed",rate(read)},{"Write speed",rate(write)},
                 {"Capacity",gb(readText(path+"size").toDouble()*512)},{"Device","/dev/"+name}};
        add(d);
    }
    network=-1;
    for (auto name : QDir("/sys/class/net").entryList(QDir::Dirs|QDir::NoDotAndDotDot)) {
        if (name=="lo") continue;
        QString path="/sys/class/net/"+name+"/";
        Device d;
        d.id="net:"+name; d.model=name; d.color=QColor("#B7472A");
        d.title=QFileInfo::exists(path+"wireless") ? "Wi-Fi" : "Ethernet";
        double rx=delta(d.id+"-rx",readText(path+"statistics/rx_bytes").toDouble())*.008/elapsed;
        double tx=delta(d.id+"-tx",readText(path+"statistics/tx_bytes").toDouble())*.008/elapsed;
        double speed=readText(path+"speed").toDouble();
        if (speed>0) network=qMax(network,qMin(100.,qMax(rx,tx)/speed/10));
        d.summary=name+"\nS: "+decimal(tx)+"  R: "+decimal(rx)+" Kbps";
        d.values={rx+tx}; d.captions={"Throughput"};
        d.stats={{"Send",decimal(tx)+" Kbps"},{"Receive",decimal(rx)+" Kbps"},
                 {"Link speed",speed>0 ? decimal(speed)+" Mbps" : "—"},{"State",readText(path+"operstate")}};
        add(d);
    }
    if (!smiPath.isEmpty() && smi.state()==QProcess::NotRunning)
        smi.start(smiPath,{"--query-gpu=pci.bus_id,name,utilization.gpu,memory.used,memory.total,temperature.gpu","--format=csv,noheader,nounits"});
    index=0;
    for (auto card : QDir("/sys/class/drm").entryList({"card[0-9]*"},QDir::Dirs)) {
        if (card.contains('-')) continue;
        QString path="/sys/class/drm/"+card+"/device/";
        QString pci=QFileInfo(QFileInfo(path).canonicalFilePath()).fileName();
        QString vendor=readText(path+"vendor");
        if (vendor.isEmpty()) continue;
        Device g;
        g.id="gpu:"+card; g.title="GPU "+QString::number(index++); g.color=c.color;
        auto data=nvidia.value(pci);
        QString brand=vendor=="0x8086" ? "Intel" : vendor=="0x10de" ? "NVIDIA" : vendor=="0x1002" ? "AMD" : vendor;
        g.model=data.value(1,brand+" "+readText(path+"device"));
        bool ok;
        double busy=data.value(2,readText(path+"gpu_busy_percent")).toDouble(&ok);
        if (!ok) busy=-1;
        double vram=data.value(3).toDouble()*MiB, limit=data.value(4).toDouble()*MiB;
        if (data.isEmpty()) {
            vram=readText(path+"mem_info_vram_used").toDouble();
            limit=readText(path+"mem_info_vram_total").toDouble();
        }
        // i915 exports nanoseconds per DRM client. Shared descriptors can appear
        // in multiple processes, so count each client only once per adapter.
        bool integrated=vendor=="0x8086" && limit==0;
        if (integrated) {
            QSet<QString> clients;
            QSet<QString> activeCounters;
            QHash<QString,double> engines;
            bool hasMemory=false;
            for (const auto &task : std::as_const(tasks)) {
                if (task.command.isEmpty()) continue;
                QString base="/proc/"+QString::number(task.pid)+"/";
                QDir fds(base+"fd");
                for (auto fd : fds.entryList(QDir::System|QDir::NoDotAndDotDot,QDir::Unsorted)) {
                    if (!QFileInfo(fds.filePath(fd)).symLinkTarget().startsWith("/dev/dri/")) continue;
                    QMap<QString,QString> fields;
                    for (auto line : readText(base+"fdinfo/"+fd).split('\n'))
                        fields[line.section(':',0,0)]=line.section(':',1).simplified().section(' ',0,0);
                    auto client=fields.value("drm-client-id");
                    if (client.isEmpty() || clients.contains(client) || fields.value("drm-pdev")!=pci) continue;
                    clients.insert(client);
                    for (auto it=fields.cbegin();it!=fields.cend();++it) {
                        if (it.key().startsWith("drm-engine-") && !it.key().startsWith("drm-engine-capacity-")) {
                            QString key=pci+":"+client+":"+it.key();
                            activeCounters.insert(key);
                            engines[it.key()]+=delta(key,it.value().toDouble())/elapsed/1e7;
                        }
                    }
                    if (fields.contains("drm-resident-system")) {
                        vram+=fields["drm-resident-system"].toDouble()*1024;
                        hasMemory=true;
                    }
                }
            }
            for (auto it=counters.begin();it!=counters.end();) {
                if (it.key().startsWith(pci+":") && !activeCounters.contains(it.key())) it=counters.erase(it);
                else ++it;
            }
            if (!ok) for (double usage : engines) busy=qMax(busy,qMin(usage,100.));
            if (hasMemory) limit=total;
        }
        QString memoryTitle=integrated ? "Shared memory / system RAM" : "Dedicated memory";
        g.values={busy,limit>0 ? qMin(100.,100*vram/limit) : -1};
        g.captions={integrated ? "GPU utilization (visible clients)" : "GPU utilization",memoryTitle};
        g.summary=g.model+"\n"+percent(busy);
        g.stats={{"Utilization",percent(busy)},{memoryTitle,limit>0 ? gb(vram)+" / "+gb(limit) : "—"},
            {"PCI location",pci},{"Driver",QFileInfo(QFileInfo(path+"driver").canonicalFilePath()).fileName()}};
        if (!data.isEmpty()) g.stats.append({"Temperature",data[5]+" °C"});
        add(g);
    }
    hardware.swap(next);
}
