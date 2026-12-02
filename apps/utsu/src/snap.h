#pragma once
#include <QObject>
#include <QRect>
#include <QUrl>
#include <QVariantList>

// The screenshot itself: the focused screen captured before the overlay shows, the windows
// on it to click, and what happens to the result (clipboard, file, the card in the corner, OCR).
class Snap : public QObject {
    Q_OBJECT
    Q_PROPERTY(QUrl shot READ shot CONSTANT)
    // Where the shot sits on the overlay, in logical pixels
    Q_PROPERTY(QRect shotRect READ shotRect CONSTANT)
    Q_PROPERTY(qreal scale READ scale CONSTANT)
    // Window boxes, topmost first: [{x, y, width, height, title}]
    Q_PROPERTY(QVariantList windows READ windows CONSTANT)
    // "smart", "region", "window", "file" (an image to mark up) or "preview" (the card in the corner)
    Q_PROPERTY(QString mode READ mode CONSTANT)
    Q_PROPERTY(bool ocrReady READ ocrReady CONSTANT)
    // The pointer when it started, so the guides show before it moves
    Q_PROPERTY(QPoint cursor READ cursor CONSTANT)
    // The last screenshots in Pictures/Screenshots, newest first, as file URLs
    Q_PROPERTY(QStringList recents READ recents CONSTANT)
    // The image as a plain path (the card's file)
    Q_PROPERTY(QString path READ path CONSTANT)
    // For the card: whether it went to the clipboard, and to the folder
    Q_PROPERTY(bool copied READ copied CONSTANT)
    Q_PROPERTY(bool saved READ saved CONSTANT)

public:
    // Captures the focused monitor (or reads a file); false when that fails
    bool prepare(const QString &mode, const QString &file);
    QString monitor() const { return m_monitor; }

    QUrl shot() const { return QUrl::fromLocalFile(m_shotPath); }
    QRect shotRect() const { return m_shotRect; }
    qreal scale() const { return m_scale; }
    QVariantList windows() const { return m_windows; }
    QPoint cursor() const { return m_cursor; }
    QString mode() const { return m_mode; }
    bool ocrReady() const;
    QStringList recents() const { return m_recents; }
    QString path() const { return m_shotPath; }
    bool copied() const { return m_copied; }
    bool saved() const;
    void setCopied(bool c) { m_copied = c; }

    // A temporary file to render the result into
    Q_INVOKABLE QString scratch(const QString &name) const;
    // A part of the screen as it was, straight to the clipboard and the folder
    Q_INVOKABLE void take(const QRect &part);
    // A part read as text, to the clipboard with a notice; quits when done
    Q_INVOKABLE void readPart(const QRect &part);
    // The rendered result: to the clipboard and/or ~/Pictures/Screenshots, with a sound and the card
    Q_INVOKABLE void deliver(const QString &png, bool copy, bool save);
    // For the card and the recents
    Q_INVOKABLE void copyImage(const QString &file);
    Q_INVOKABLE void edit(const QString &file);
    Q_INVOKABLE void showInFolder(const QString &file);
    // A pinned card stays; a new screenshot replaces only the card that is not pinned
    Q_INVOKABLE void pin(bool pinned);
    void claimCorner();
    // Reads the text in the image with tesseract; ocrDone follows
    Q_INVOKABLE void ocr(const QString &png);
    Q_INVOKABLE void copyText(const QString &text);

signals:
    void ocrDone(const QString &text, const QString &error);

private:
    QString m_dir, m_shotPath, m_monitor, m_mode;
    QRect m_shotRect;
    QPoint m_cursor{-1, -1};
    qreal m_scale = 1;
    QVariantList m_windows;
    QStringList m_recents;
    bool m_copied = false;
};
