#include "theme.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>

static QString readLine(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()).trimmed() : QString();
}

Theme::Theme(QObject *parent) : QObject(parent)
{
    QString state = qEnvironmentVariable("XDG_STATE_HOME");
    if (state.isEmpty())
        state = QDir::homePath() + "/.local/state";
    m_dir = state + "/yunagi";
    // The files are rewritten in place, or created later: both the files and the folder are watched
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &Theme::load);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &Theme::load);
    load();
}

void Theme::load()
{
    for (const char *name : {"", "/colors.json", "/font", "/style", "/panel-transparency"}) {
        QString p = m_dir + name;
        if (QFile::exists(p) && !m_watcher.files().contains(p) && !m_watcher.directories().contains(p))
            m_watcher.addPath(p);
    }

    QFile f(m_dir + "/colors.json");
    QJsonObject c;
    if (f.open(QIODevice::ReadOnly))
        c = QJsonDocument::fromJson(f.readAll()).object();
    auto pick = [&](const char *key, const char *fallback) {
        QColor v(c.value(key).toString());
        return v.isValid() ? v : QColor(fallback);
    };
    // Same defaults as the shell's Colors.qml
    m_primary = pick("primary", "#52d5ff");
    m_surface = pick("surface", "#04090a");
    m_surfaceContainer = pick("surfaceContainer", "#0f1619");
    m_surfaceContainerHigh = pick("surfaceContainerHigh", "#192124");
    m_surfaceContainerHighest = pick("surfaceContainerHighest", "#222b2f");
    m_secondaryContainer = pick("secondaryContainer", "#2c4a60");
    m_text = pick("text", "#d9e4ea");
    m_textDim = pick("textDim", "#bdc8ce");
    m_outline = pick("outline", "#879298");
    m_outlineVariant = pick("outlineVariant", "#3d484d");
    m_page = QColor::fromHslF(m_surface.hslHueF() < 0 ? 0 : m_surface.hslHueF(),
                              m_surface.hslSaturationF() * 0.3, 0.075);
    m_mono = readLine(m_dir + "/font");
    if (m_mono.isEmpty())
        m_mono = "Hack Nerd Font";
    m_square = readLine(m_dir + "/style") == "square";
    const QString level = readLine(m_dir + "/panel-transparency");
    m_panelAlpha = level == "off" ? 1 : level == "medium" ? 0.85 : level == "strong" ? 0.75 : 0.94;
    emit changed();
}
