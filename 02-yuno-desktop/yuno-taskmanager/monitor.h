#pragma once
#include <QtWidgets>

QString readText(const QString &path);
QString percent(double value);
QString gb(double bytes);
QString rate(double bytes);
QStringList processStat(int pid);

struct Process {
    QString name, user, state, command;
    int pid = 0;
    bool kernelThread = false;
    qint64 start = 0, ticks = 0, io = -1;
    double cpu = 0, memory = 0, privateBytes = 0, disk = -1;
};
struct Usage {
    double seconds = 0, bytes = 0, memory = 0, cpu = 0;
    bool hasIo = false;
};
struct Device {
    QString id, title, model, summary;
    QColor color;
    QList<QPair<QString,QString>> stats;
    QStringList captions;
    QList<double> values;
    QList<QList<QPointF>> history;
    double scale(int channel) const;
};
class Monitor {
    QElapsedTimer clock;
    QHash<QString,double> counters;
    QHash<QString,QStringList> nvidia;
    QProcess smi;
    QString smiPath;
    double previous = 0;
    double delta(const QString &key,double value);
    void devices(double elapsed);
    void processes(double elapsed);
public:
    Monitor();
    QMap<int,Process> tasks;
    QMap<QString,Usage> apps, users;
    QList<Device> hardware;
    double now = 0, cpu = 0, memory = 0, total = 0, disk = -1, network = -1;
    int threads = 0, logical = 1;
    void sample();
};
