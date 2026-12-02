#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QScreen>
#include <LayerShellQt/Window>

#include "snap.h"

// utsu [smart|region|window|screen] | --file IMAGE
//   smart   drag an area, click a window, or click empty space for the screen (default)
//   region  an area; window  a window you click; screen  the whole screen at once
//   text    an area or a window read as text, straight to the clipboard
//   --file  an image already saved, to mark up
//   --preview IMAGE  the card in the corner after a screenshot (started by utsu itself)
int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName("utsu");
    app.setApplicationName("utsu");
    app.setDesktopFileName("utsu");

    QStringList args = app.arguments().mid(1);
    QString mode = "smart", file;
    bool copied = false;
    for (int i = 0; i < args.size(); ++i) {
        const QString &a = args[i];
        if ((a == "--file" || a == "-f") && i + 1 < args.size())
            mode = "file", file = args[++i];
        else if (a == "--preview" && i + 1 < args.size())
            mode = "preview", file = args[++i];
        else if (a == "--copied")
            copied = true;
        else if (QStringList{"smart", "region", "window", "screen", "text"}.contains(a.mid(a.startsWith("--") ? 2 : 0)))
            mode = a.mid(a.startsWith("--") ? 2 : 0);
    }

    // Captured before anything of ours is on screen
    Snap snap;
    snap.setCopied(copied);
    if (!snap.prepare(mode, file)) {
        qWarning("utsu: could not capture the screen or read the image");
        return 1;
    }
    // The whole screen needs no choosing: straight to the clipboard and the folder
    if (mode == "screen") {
        snap.deliver(snap.shot().toLocalFile(), true, true);
        return 0;
    }

    QQmlApplicationEngine engine;
    // The shot, the windows on it and what becomes of the result
    engine.rootContext()->setContextProperty("Snap", &snap);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    const bool preview = mode == "preview";
    if (preview)
        snap.claimCorner();
    engine.loadFromModule("Utsu", preview ? "Preview" : "Main");
    if (engine.rootObjects().isEmpty())
        return 1;
    auto *win = qobject_cast<QQuickWindow *>(engine.rootObjects().first());

    for (QScreen *s : app.screens())
        if (s->name() == snap.monitor())
            win->setScreen(s);
    auto *layer = LayerShellQt::Window::get(win);
    layer->setLayer(LayerShellQt::Window::LayerOverlay);
    if (preview) {
        // In the bottom right corner, without taking the keyboard
        layer->setAnchors({LayerShellQt::Window::AnchorBottom, LayerShellQt::Window::AnchorRight});
        layer->setMargins({0, 0, 14, 14});
        layer->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
        layer->setScope("utsu-preview");
    } else {
        // Over everything on the focused monitor, with the keyboard
        layer->setAnchors({LayerShellQt::Window::AnchorTop, LayerShellQt::Window::AnchorBottom,
                           LayerShellQt::Window::AnchorLeft, LayerShellQt::Window::AnchorRight});
        layer->setExclusiveZone(-1);
        layer->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityExclusive);
        layer->setScope("utsu");
    }
    layer->setScreen(win->screen());
    win->show();
    return app.exec();
}
