#include "app.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName("yunagi");
    app.setApplicationName("yunagi-edit");
    app.setDesktopFileName("yunagi-edit");

    App editor(app.arguments().mid(1));
    if (editor.handOver())
        return 0;
    editor.listen();

    QQuickStyle::setStyle("Basic");
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("app", &editor);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("YunagiEdit", "Main");
    return app.exec();
}
