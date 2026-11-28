#pragma once
#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// Yunagi's colours, monospace font and style from ~/.local/state/yunagi, followed live.
// Without Yunagi the files are missing and the apps keep Yunagi's dark defaults.
class Theme : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QColor primary MEMBER m_primary NOTIFY changed)
    Q_PROPERTY(QColor surface MEMBER m_surface NOTIFY changed)
    Q_PROPERTY(QColor surfaceContainer MEMBER m_surfaceContainer NOTIFY changed)
    Q_PROPERTY(QColor surfaceContainerHigh MEMBER m_surfaceContainerHigh NOTIFY changed)
    Q_PROPERTY(QColor surfaceContainerHighest MEMBER m_surfaceContainerHighest NOTIFY changed)
    Q_PROPERTY(QColor secondaryContainer MEMBER m_secondaryContainer NOTIFY changed)
    Q_PROPERTY(QColor text MEMBER m_text NOTIFY changed)
    Q_PROPERTY(QColor textDim MEMBER m_textDim NOTIFY changed)
    Q_PROPERTY(QColor outline MEMBER m_outline NOTIFY changed)
    Q_PROPERTY(QColor outlineVariant MEMBER m_outlineVariant NOTIFY changed)
    // The editor's page: a soft dark grey with a trace of the theme, lighter than the surface
    Q_PROPERTY(QColor page MEMBER m_page NOTIFY changed)
    Q_PROPERTY(QString mono MEMBER m_mono NOTIFY changed)
    Q_PROPERTY(bool square MEMBER m_square NOTIFY changed)
    // How solid panels are, from Settings → Panels & menus (as the shell's Colors.panelAlpha)
    Q_PROPERTY(qreal panelAlpha MEMBER m_panelAlpha NOTIFY changed)

public:
    explicit Theme(QObject *parent = nullptr);

signals:
    void changed();

private:
    void load();
    QString m_dir;
    QFileSystemWatcher m_watcher;
    QColor m_primary, m_surface, m_surfaceContainer, m_surfaceContainerHigh,
        m_surfaceContainerHighest, m_secondaryContainer, m_text, m_textDim, m_outline,
        m_outlineVariant, m_page;
    QString m_mono;
    bool m_square = false;
    qreal m_panelAlpha = 0.94;
};
