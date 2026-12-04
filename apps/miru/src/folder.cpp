#include "folder.h"

#include <QCollator>
#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QSet>
#include <algorithm>

static QStringList filters()
{
    static QStringList f;
    if (f.isEmpty()) {
        for (const QByteArray &s : QImageReader::supportedImageFormats())
            f << "*." + QString::fromLatin1(s);
        f << "*.jpg" << "*.jpeg";
        f.removeDuplicates();
    }
    return f;
}

Folder::Folder(QObject *parent) : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] {
        const QString current = m_index >= 0 ? m_files.value(m_index) : QString();
        const int was = m_index;
        scan();
        int i = m_files.indexOf(current);
        // The one shown is gone: its place goes to the next
        if (i < 0 && !m_files.isEmpty())
            i = std::clamp(was, 0, int(m_files.size()) - 1);
        m_index = i;
        emit changed();
    });
}

void Folder::scan()
{
    QDir d(m_dir);
    QStringList files = d.entryList(filters(), QDir::Files | QDir::Readable, QDir::NoSort);
    QCollator c;
    c.setNumericMode(true);
    c.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(files.begin(), files.end(), c);
    m_files = files;
}

void Folder::open(const QString &path)
{
    QFileInfo fi(path);
    QString file;
    if (fi.isDir()) {
        m_dir = fi.absoluteFilePath();
    } else {
        m_dir = fi.absolutePath();
        file = fi.fileName();
    }
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    m_watcher.addPath(m_dir);
    scan();
    // A file the filters miss (an odd extension) is still shown
    if (!file.isEmpty() && !m_files.contains(file) && fi.isFile())
        m_files.prepend(file);
    m_index = file.isEmpty() ? (m_files.isEmpty() ? -1 : 0) : m_files.indexOf(file);
    emit changed();
}

void Folder::setIndex(int i)
{
    if (m_files.isEmpty() || i == m_index)
        return;
    m_index = std::clamp(i, 0, int(m_files.size()) - 1);
    emit changed();
}

void Folder::step(int by)
{
    const int n = m_files.size();
    if (n < 2)
        return;
    m_index = ((m_index + by) % n + n) % n;
    emit changed();
}

QUrl Folder::urlAt(int i) const
{
    const int n = m_files.size();
    if (n == 0 || m_index < 0)
        return {};
    return QUrl::fromLocalFile(m_dir + '/' + m_files.at((i % n + n) % n));
}

QString Folder::name() const
{
    return m_index >= 0 ? m_files.value(m_index) : QString();
}

QSize Folder::imageSize() const
{
    if (m_index < 0)
        return {};
    QImageReader r(m_dir + '/' + m_files.at(m_index));
    QSize size = r.size();
    if (r.transformation() & QImageIOHandler::TransformationRotate90)
        size.transpose();
    return size;
}
