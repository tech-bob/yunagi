#pragma once
#include <QFileSystemWatcher>
#include <QObject>
#include <QSize>
#include <QStringList>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

// The pictures of one folder in name order, and the one shown. The folder is followed:
// pictures added or removed show up without reopening.
class Folder : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(int index READ index WRITE setIndex NOTIFY changed)
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(QUrl url READ url NOTIFY changed)
    Q_PROPERTY(QString name READ name NOTIFY changed)
    Q_PROPERTY(QUrl nextUrl READ nextUrl NOTIFY changed)
    Q_PROPERTY(QUrl prevUrl READ prevUrl NOTIFY changed)

public:
    explicit Folder(QObject *parent = nullptr);

    int index() const { return m_index; }
    int count() const { return m_files.size(); }
    QUrl url() const { return urlAt(m_index); }
    QString name() const;
    QUrl nextUrl() const { return urlAt(m_index + 1); }
    QUrl prevUrl() const { return urlAt(m_index - 1); }
    void setIndex(int i);

    Q_INVOKABLE void open(const QString &path);
    Q_INVOKABLE void step(int by);
    // The shown picture's size, upright, read from its header without decoding it
    Q_INVOKABLE QSize imageSize() const;

signals:
    void changed();

private:
    void scan();
    QUrl urlAt(int i) const;
    QString m_dir;
    QStringList m_files;
    int m_index = -1;
    QFileSystemWatcher m_watcher;
};
