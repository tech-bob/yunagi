#include "app.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QDir>
#include <QFile>
#include <QStandardPaths>

// Kaku was yunagi-edit: its settings and unsaved texts move to the new places once
static void moveFromOldName()
{
    const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QString state = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
    if (!QFile::exists(config + "/kaku/kaku.conf") && QFile::exists(config + "/yunagi/yunagi-edit.conf")) {
        QDir().mkpath(config + "/kaku");
        QFile::rename(config + "/yunagi/yunagi-edit.conf", config + "/kaku/kaku.conf");
    }
    if (!QFile::exists(state + "/kaku/recovery") && QFile::exists(state + "/yunagi/edit-recovery")) {
        QDir().mkpath(state + "/kaku");
        QDir().rename(state + "/yunagi/edit-recovery", state + "/kaku/recovery");
    }
}

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName("kaku");
    app.setApplicationName("kaku");
    app.setDesktopFileName("kaku");
    moveFromOldName();

    App editor(app.arguments().mid(1));
    if (editor.handOver())
        return 0;
    editor.listen();

    QQuickStyle::setStyle("Basic");
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("app", &editor);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Kaku", "Main");
    return app.exec();
}
