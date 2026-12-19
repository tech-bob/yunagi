#pragma once
#include <QDateTime>
#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QTextDocument>
#include <QQuickTextDocument>
#include <QtQml/qqmlregistration.h>

// Reading and saving files, and where the cursor is
class Document : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString path READ path NOTIFY pathChanged)
    Q_PROPERTY(QString name READ name NOTIFY pathChanged)
    Q_PROPERTY(QString folder READ folder NOTIFY pathChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

public:
    explicit Document(QObject *parent = nullptr);
    QString path() const { return m_path; }
    QString name() const;
    QString folder() const;
    QString error() const { return m_error; }

    // Empty string and error set when the file cannot be read; a missing file is a new one
    Q_INVOKABLE QString load(const QString &path);
    Q_INVOKABLE bool save(const QString &path, const QString &text);
    Q_INVOKABLE void clear();
    Q_INVOKABLE static QString toLocal(const QUrl &url);
    Q_INVOKABLE static int line(QQuickTextDocument *doc, int pos);
    Q_INVOKABLE static int column(QQuickTextDocument *doc, int pos);
    // Line numbers for the visible part: [{n, y}] in the text area's coordinates
    Q_INVOKABLE static QVariantList visibleLines(QQuickTextDocument *doc, qreal top, qreal height);
    // [start, end] of the next match from pos, wrapping around; [] when none
    Q_INVOKABLE static QVariantList find(QQuickTextDocument *doc, const QString &text, int pos,
                                         bool backward);
    // How many matches, and which of them starts at pos (1-based, 0 when none does)
    Q_INVOKABLE static QVariantList count(QQuickTextDocument *doc, const QString &text, int pos);
    // One undo step
    Q_INVOKABLE static int replaceAll(QQuickTextDocument *doc, const QString &text,
                                      const QString &with);
    Q_INVOKABLE static bool exists(const QString &path);
    // Reading mode: the Markdown rendered into doc, in the theme's colours. look: mono, text,
    // dim, accent, line, codeBackground
    Q_INVOKABLE static void showMarkdown(QQuickTextDocument *doc, const QString &text,
                                         const QVariantMap &look);
    static void renderMarkdown(QTextDocument *doc, const QString &text, const QVariantMap &look);

    // Unsaved text kept on disk while editing, so a crash or a logout loses nothing
    Q_INVOKABLE void keep(const QString &text);
    Q_INVOKABLE void forget();
    // Kept texts from an earlier run: [{id, path, text}]
    Q_INVOKABLE static QVariantList recovered();
    // Takes over a kept text, so it is updated and removed like this document's own
    Q_INVOKABLE void adopt(const QString &id);

signals:
    void pathChanged();
    void errorChanged();
    // The file was changed or removed by something else
    void changedOnDisk();
    void removedOnDisk();

private:
    void setPath(const QString &p);
    void setError(const QString &e);
    void stamp();
    void checkDisk();
    static QString recoveryDir();
    QString m_path, m_error, m_id;
    QFileSystemWatcher m_watcher;
    QTimer m_settle;
    QDateTime m_mtime;
    qint64 m_size = -1;
};
