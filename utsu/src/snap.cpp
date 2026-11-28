#include "snap.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDirIterator>
#include <QImage>
#include <QDir>
#include <QFile>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>
#include <algorithm>
#include <csignal>
#include <unistd.h>

static QString screenshotsDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) + "/Screenshots";
}

static QJsonDocument hyprctl(const QString &what)
{
    QProcess p;
    p.start("hyprctl", {"-j", what});
    p.waitForFinished(3000);
    return QJsonDocument::fromJson(p.readAllStandardOutput());
}

bool Snap::prepare(const QString &mode, const QString &file)
{
    m_mode = mode;
    QString run = qEnvironmentVariable("XDG_RUNTIME_DIR", QDir::tempPath());
    m_dir = run + "/utsu";
    QDir().mkpath(m_dir);

    // The focused monitor, in logical pixels as the overlay sees it
    QJsonObject mon;
    for (const auto &m : hyprctl("monitors").array())
        if (m.toObject().value("focused").toBool())
            mon = m.toObject();
    if (mon.isEmpty())
        return false;
    m_monitor = mon.value("name").toString();
    const qreal monScale = mon.value("scale").toDouble(1);
    const QSize logical(qRound(mon.value("width").toInt() / monScale), qRound(mon.value("height").toInt() / monScale));

    if (mode == "preview") {
        m_shotPath = QFileInfo(file).absoluteFilePath();
        return QImageReader(m_shotPath).size().isValid();
    }

    // The last five, for the shelf on the right
    QDir shots(screenshotsDir());
    for (const QFileInfo &f : shots.entryInfoList({"*.png"}, QDir::Files, QDir::Time).mid(0, 5))
        m_recents << QUrl::fromLocalFile(f.absoluteFilePath()).toString();

    if (mode == "file") {
        m_shotPath = QFileInfo(file).absoluteFilePath();
        QSize px = QImageReader(m_shotPath).size();
        if (!px.isValid())
            return false;
        // At its own size, or fitted with a margin; centred on the screen
        QSizeF size = QSizeF(px) / monScale;
        QSizeF room = QSizeF(logical) - QSizeF(160, 200);
        if (size.width() > room.width() || size.height() > room.height())
            size = size.scaled(room, Qt::KeepAspectRatio);
        m_shotRect = QRect(qRound((logical.width() - size.width()) / 2), qRound((logical.height() - size.height()) / 2),
                           qRound(size.width()), qRound(size.height()));
        m_scale = qreal(px.width()) / m_shotRect.width();
        return true;
    }

    // Uncompressed: grim takes about 20 ms for a PPM, against 230 for a PNG
    m_shotPath = m_dir + "/shot.ppm";
    QFile::remove(m_shotPath);
    if (QProcess::execute("grim", {"-t", "ppm", "-o", m_monitor, m_shotPath}) != 0 || !QFile::exists(m_shotPath))
        return false;
    m_shotRect = QRect(QPoint(0, 0), logical);
    m_scale = monScale;

    // The windows in view on that monitor, to pick with a click
    // By name: this Hyprland gives special workspaces no id
    const QString ws = mon.value("activeWorkspace").toObject().value("name").toString();
    const QString special = mon.value("specialWorkspace").toObject().value("name").toString();
    const int mx = mon.value("x").toInt(), my = mon.value("y").toInt();
    QJsonObject pos = hyprctl("cursorpos").object();
    if (pos.contains("x"))
        m_cursor = QPoint(pos.value("x").toInt() - mx, pos.value("y").toInt() - my);
    struct Win { QVariantMap box; int order; };
    QList<Win> wins;
    for (const auto &v : hyprctl("clients").array()) {
        QJsonObject c = v.toObject();
        QString id = c.value("workspace").toObject().value("name").toString();
        if (!c.value("mapped").toBool() || c.value("hidden").toBool() || (id != ws && (special.isEmpty() || id != special)))
            continue;
        QJsonArray at = c.value("at").toArray(), size = c.value("size").toArray();
        QVariantMap box{{"x", at[0].toInt() - mx}, {"y", at[1].toInt() - my},
                        {"width", size[0].toInt()}, {"height", size[1].toInt()},
                        {"title", c.value("title").toString()}};
        // Special workspace over the rest, floating over tiled, then the most recently focused
        int order = (id == special ? 0 : 100000) + (c.value("floating").toBool() ? 0 : 10000)
            + c.value("focusHistoryID").toInt();
        wins.append({box, order});
    }
    std::sort(wins.begin(), wins.end(), [](const Win &a, const Win &b) { return a.order < b.order; });
    for (const auto &w : wins)
        m_windows.append(w.box);
    return true;
}

bool Snap::saved() const
{
    return m_shotPath.startsWith(screenshotsDir() + "/");
}

bool Snap::ocrReady() const
{
    return !QStandardPaths::findExecutable("tesseract").isEmpty();
}

QString Snap::scratch(const QString &name) const
{
    return m_dir + "/" + name;
}

void Snap::take(const QRect &part)
{
    QImage img(m_shotPath);
    QRect px(qRound(part.x() * m_scale), qRound(part.y() * m_scale),
             qRound(part.width() * m_scale), qRound(part.height() * m_scale));
    QString out = scratch("out.png");
    img.copy(px.intersected(img.rect())).save(out);
    deliver(out, true, true);
}

void Snap::readPart(const QRect &part)
{
    QImage img(m_shotPath);
    QRect px(qRound(part.x() * m_scale), qRound(part.y() * m_scale),
             qRound(part.width() * m_scale), qRound(part.height() * m_scale));
    QString out = scratch("text.png");
    img.copy(px.intersected(img.rect())).save(out);
    connect(this, &Snap::ocrDone, this, [](const QString &text, const QString &error) {
        QString title = !error.isEmpty() ? "Could not read the text" : text.isEmpty() ? "No text found" : "Text copied";
        QString body = !error.isEmpty() && error.contains("not installed")
            ? "Needs tesseract: sudo pacman -S tesseract tesseract-data-eng tesseract-data-swe"
            : !error.isEmpty() ? error : text.left(300);
        QProcess::startDetached("notify-send", {"-a", "Utsu", "-i", "edit-paste", title, body});
        QCoreApplication::quit();
    });
    ocr(out);
}

void Snap::deliver(const QString &png, bool copy, bool save)
{
    // A file of its own, so a later shot does not overwrite what the notice opens
    const QString stamp = QDateTime::currentDateTime().toString("yyyy-MM-dd_HH-mm-ss");
    QString file = m_dir + "/Screenshot_" + stamp + ".png";
    if (save) {
        QString pics = screenshotsDir();
        QDir().mkpath(pics);
        file = pics + "/Screenshot_" + stamp + ".png";
    }
    QFile::remove(file);
    QFile::copy(png, file);

    if (copy)
        QProcess::startDetached("sh", {"-c", "wl-copy --type image/png < \"$1\"", "sh", file});
    // Utsu's own soft click (utsu/shutter.oga), the freedesktop shutter, or none: in Yunagi
    // as chosen in Settings → Sounds (sounds.json), elsewhere the click
    QString state = qEnvironmentVariable("XDG_STATE_HOME", QDir::homePath() + "/.local/state");
    QFile choice(state + "/yunagi/sounds.json");
    QString sound = choice.open(QIODevice::ReadOnly)
        ? QJsonDocument::fromJson(choice.readAll()).object().value("screenshot").toString() : QString();
    QString shutter = sound == "freedesktop" ? "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga"
                                             : "/usr/local/share/utsu/shutter.oga";
    if (!QFile::exists(shutter))
        shutter = "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga";
    if (sound != "off")
        QProcess::startDetached("pw-play", {shutter});

    // The card in the corner, with Edit and Copy
    QStringList args{"--preview", file};
    if (copy)
        args << "--copied";
    QProcess::startDetached(QCoreApplication::applicationFilePath(), args);
}

void Snap::ocr(const QString &png)
{
    // English and Swedish, where their data is installed
    QProcess list;
    list.start("tesseract", {"--list-langs"});
    list.waitForFinished(3000);
    QStringList have = QString::fromUtf8(list.readAllStandardOutput()).split('\n', Qt::SkipEmptyParts);
    QStringList langs;
    for (const char *l : {"eng", "swe"})
        if (have.contains(l))
            langs << l;

    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p](int code) {
        QString text = QString::fromUtf8(p->readAllStandardOutput()).trimmed();
        QString err = code == 0 ? QString() : QString::fromUtf8(p->readAllStandardError()).trimmed();
        if (code == 0 && !text.isEmpty())
            copyText(text);
        emit ocrDone(text, err);
        p->deleteLater();
    });
    connect(p, &QProcess::errorOccurred, this, [this, p](QProcess::ProcessError) {
        emit ocrDone(QString(), "tesseract is not installed");
        p->deleteLater();
    });
    QStringList args{png, "-"};
    if (!langs.isEmpty())
        args << "-l" << langs.join('+');
    p->start("tesseract", args);
}

void Snap::copyText(const QString &text)
{
    // Detached, so the clipboard stays when Utsu quits
    QProcess::startDetached("sh", {"-c", "printf %s \"$1\" | wl-copy", "sh", text});
}

void Snap::copyImage(const QString &file)
{
    QProcess::startDetached("sh", {"-c", "wl-copy --type image/png < \"$1\"", "sh", file});
}

void Snap::edit(const QString &file)
{
    QString path = QUrl(file).isLocalFile() ? QUrl(file).toLocalFile() : file;
    QProcess::startDetached(QCoreApplication::applicationFilePath(), {"--file", path});
}

void Snap::showInFolder(const QString &file)
{
    // The file manager with the file picked, or else the folder
    QString url = QUrl::fromLocalFile(file).toString();
    QProcess::startDetached("sh", {"-c",
        "dbus-send --session --dest=org.freedesktop.FileManager1 --type=method_call "
        "/org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems "
        "array:string:\"$1\" string:\"\" || xdg-open \"$2\"",
        "sh", url, QFileInfo(file).absolutePath()});
}

// The card that is not pinned writes its pid here; the next one closes it
static QString cornerFile()
{
    return qEnvironmentVariable("XDG_RUNTIME_DIR", QDir::tempPath()) + "/utsu/preview.pid";
}

void Snap::claimCorner()
{
    QFile f(cornerFile());
    if (f.open(QIODevice::ReadOnly)) {
        pid_t pid = QString::fromUtf8(f.readAll()).trimmed().toInt();
        f.close();
        QFile comm(QString("/proc/%1/comm").arg(pid));
        if (pid > 1 && pid != getpid() && comm.open(QIODevice::ReadOnly) && comm.readAll().trimmed() == "utsu")
            kill(pid, SIGTERM);
    }
    pin(false);
}

void Snap::pin(bool pinned)
{
    QFile f(cornerFile());
    if (pinned) {
        if (f.open(QIODevice::ReadOnly) && QString::fromUtf8(f.readAll()).trimmed().toInt() == getpid()) {
            f.close();
            f.remove();
        }
    } else if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QByteArray::number(getpid()));
    }
}
