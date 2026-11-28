#include "app.h"

#include <QDir>
#include <QFileInfo>
#include <QLocalSocket>
#include <QProcess>
#include <QStandardPaths>
#include <unistd.h>

App::App(const QStringList &files, QObject *parent) : QObject(parent)
{
    for (const QString &f : files)
        m_files << QFileInfo(f).absoluteFilePath();
}

QString App::socketPath()
{
    QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (dir.isEmpty())
        dir = QDir::tempPath();
    return dir + QStringLiteral("/yunagi-edit-%1.sock").arg(getuid());
}

bool App::handOver() const
{
    QLocalSocket socket;
    socket.connectToServer(socketPath());
    if (!socket.waitForConnected(300))
        return false;
    // One path per line; an empty message asks for a new tab
    socket.write(m_files.join('\n').toUtf8() + '\0');
    socket.waitForBytesWritten(1000);
    socket.disconnectFromServer();
    if (socket.state() != QLocalSocket::UnconnectedState)
        socket.waitForDisconnected(1000);
    return true;
}

void App::listen()
{
    // A socket left behind by an editor that crashed
    QLocalServer::removeServer(socketPath());
    m_server.setSocketOptions(QLocalServer::UserAccessOption);
    m_server.listen(socketPath());
    connect(&m_server, &QLocalServer::newConnection, this, [this] {
        while (QLocalSocket *s = m_server.nextPendingConnection()) {
            auto *buf = new QByteArray;
            connect(s, &QLocalSocket::readyRead, s, [s, buf] { buf->append(s->readAll()); });
            connect(s, &QLocalSocket::disconnected, this, [this, s, buf] {
                buf->append(s->readAll());
                QString msg = QString::fromUtf8(buf->left(buf->indexOf('\0') < 0 ? buf->size() : buf->indexOf('\0')));
                delete buf;
                s->deleteLater();
                emit openRequested(msg.isEmpty() ? QStringList() : msg.split('\n'));
            });
        }
    });
}

void App::focusWindow() const
{
    if (!qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE"))
        QProcess::startDetached("hyprctl", {"dispatch", "hl.dsp.focus({window='class:yunagi-edit'})"});
}
