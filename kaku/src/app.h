#pragma once
#include <QLocalServer>
#include <QObject>
#include <QStringList>

// One editor per user: a second start hands its files to the first and quits
class App : public QObject {
    Q_OBJECT
    Q_PROPERTY(QStringList files READ files CONSTANT)

public:
    explicit App(const QStringList &files, QObject *parent = nullptr);
    QStringList files() const { return m_files; }
    // True when a running editor took the files
    bool handOver() const;
    void listen();
    // Brings the window to the front (Hyprland does not let a window raise itself)
    Q_INVOKABLE void focusWindow() const;

signals:
    void openRequested(const QStringList &files);

private:
    static QString socketPath();
    QStringList m_files;
    QLocalServer m_server;
};
