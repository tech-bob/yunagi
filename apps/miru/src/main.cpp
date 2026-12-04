#include <QDir>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QStandardPaths>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName("miru");
    app.setApplicationName("miru");
    app.setDesktopFileName("miru");

    // A picture opens with its folder; a folder opens at its first picture; nothing opens
    // ~/Pictures
    const QStringList args = app.arguments().mid(1);
    QString start = args.isEmpty()
        ? QStandardPaths::writableLocation(QStandardPaths::PicturesLocation)
        : args.first();
    if (start.startsWith("file://"))
        start = QUrl(start).toLocalFile();

    QQmlApplicationEngine engine;
    engine.setInitialProperties({{"start", QDir::current().absoluteFilePath(start)}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Miru", "Main");
    return app.exec();
}
