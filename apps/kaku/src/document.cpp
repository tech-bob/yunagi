#include "document.h"

#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QUuid>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QAbstractTextDocumentLayout>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextTable>
#include <QUrl>

Document::Document(QObject *parent)
    : QObject(parent), m_id(QUuid::createUuid().toString(QUuid::WithoutBraces))
{
    // Editors write in several steps; look once the file has settled
    m_settle.setSingleShot(true);
    m_settle.setInterval(150);
    connect(&m_settle, &QTimer::timeout, this, &Document::checkDisk);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_settle.start(); });
}

QString Document::name() const
{
    return m_path.isEmpty() ? QStringLiteral("Untitled") : QFileInfo(m_path).fileName();
}

QString Document::folder() const
{
    return m_path.isEmpty() ? QString() : QFileInfo(m_path).absolutePath();
}

QString Document::load(const QString &path)
{
    QString p = QFileInfo(path).absoluteFilePath();
    QFile f(p);
    if (!f.exists()) {
        setPath(p);
        setError({});
        return {};
    }
    if (!f.open(QIODevice::ReadOnly)) {
        setError(QStringLiteral("Cannot open %1: %2").arg(p, f.errorString()));
        return {};
    }
    QByteArray data = f.readAll();
    if (data.contains('\0')) {
        setError(QStringLiteral("%1 is not a text file").arg(QFileInfo(p).fileName()));
        return {};
    }
    setPath(p);
    stamp();
    setError({});
    return QString::fromUtf8(data);
}

bool Document::save(const QString &path, const QString &text)
{
    QString p = QFileInfo(path).absoluteFilePath();
    // Written to a temporary file and renamed, so a failed save leaves the old file whole
    QSaveFile f(p);
    if (!f.open(QIODevice::WriteOnly)) {
        setError(QStringLiteral("Cannot save %1: %2").arg(p, f.errorString()));
        return false;
    }
    f.write(text.toUtf8());
    if (!f.commit()) {
        setError(QStringLiteral("Cannot save %1: %2").arg(p, f.errorString()));
        return false;
    }
    setPath(p);
    stamp();
    setError({});
    return true;
}

void Document::clear()
{
    setPath({});
    setError({});
}

QString Document::toLocal(const QUrl &url)
{
    return url.toLocalFile();
}

int Document::line(QQuickTextDocument *doc, int pos)
{
    return doc ? doc->textDocument()->findBlock(pos).blockNumber() + 1 : 1;
}

int Document::column(QQuickTextDocument *doc, int pos)
{
    if (!doc)
        return 1;
    return pos - doc->textDocument()->findBlock(pos).position() + 1;
}

QVariantList Document::visibleLines(QQuickTextDocument *doc, qreal top, qreal height)
{
    QVariantList out;
    if (!doc)
        return out;
    QTextDocument *d = doc->textDocument();
    QAbstractTextDocumentLayout *layout = d->documentLayout();
    // Blocks are in order, so the first visible one is found by halving
    int lo = 0, hi = d->blockCount() - 1;
    while (lo < hi) {
        int mid = (lo + hi + 1) / 2;
        if (layout->blockBoundingRect(d->findBlockByNumber(mid)).top() <= top)
            lo = mid;
        else
            hi = mid - 1;
    }
    for (QTextBlock b = d->findBlockByNumber(lo); b.isValid(); b = b.next()) {
        QRectF r = layout->blockBoundingRect(b);
        if (r.top() > top + height)
            break;
        out.append(QVariantMap{{"n", b.blockNumber() + 1}, {"y", r.top()}});
    }
    return out;
}

QVariantList Document::find(QQuickTextDocument *doc, const QString &text, int pos, bool backward)
{
    if (!doc || text.isEmpty())
        return {};
    QTextDocument *d = doc->textDocument();
    QTextDocument::FindFlags flags;
    if (backward)
        flags |= QTextDocument::FindBackward;
    // Case matters only when the search has capitals
    if (text != text.toLower())
        flags |= QTextDocument::FindCaseSensitively;
    QTextCursor c = d->find(text, pos, flags);
    if (c.isNull()) {
        QTextCursor from(d);
        from.movePosition(backward ? QTextCursor::End : QTextCursor::Start);
        c = d->find(text, from, flags);
    }
    if (c.isNull())
        return {};
    return {c.selectionStart(), c.selectionEnd()};
}

QVariantList Document::count(QQuickTextDocument *doc, const QString &text, int pos)
{
    if (!doc || text.isEmpty())
        return {0, 0};
    Qt::CaseSensitivity cs = text != text.toLower() ? Qt::CaseSensitive : Qt::CaseInsensitive;
    const QString all = doc->textDocument()->toPlainText();
    int n = 0, at = 0;
    for (qsizetype i = all.indexOf(text, 0, cs); i >= 0; i = all.indexOf(text, i + text.size(), cs)) {
        ++n;
        if (i == pos)
            at = n;
    }
    return {n, at};
}

int Document::replaceAll(QQuickTextDocument *doc, const QString &text, const QString &with)
{
    if (!doc || text.isEmpty())
        return 0;
    QTextDocument *d = doc->textDocument();
    QTextDocument::FindFlags flags;
    if (text != text.toLower())
        flags |= QTextDocument::FindCaseSensitively;
    QTextCursor edit(d);
    edit.beginEditBlock();
    int n = 0;
    QTextCursor c = d->find(text, 0, flags);
    while (!c.isNull()) {
        c.insertText(with);
        ++n;
        c = d->find(text, c, flags);
    }
    edit.endEditBlock();
    return n;
}

bool Document::exists(const QString &path)
{
    return QFileInfo::exists(path);
}

void Document::showMarkdown(QQuickTextDocument *target, const QString &text, const QVariantMap &look)
{
    if (target)
        renderMarkdown(target->textDocument(), text, look);
}

void Document::renderMarkdown(QTextDocument *doc, const QString &text, const QVariantMap &look)
{
    const QString mono = look.value(QStringLiteral("mono")).toString();
    const QColor textColor = look.value(QStringLiteral("text")).value<QColor>();
    const QColor dim = look.value(QStringLiteral("dim")).value<QColor>();
    const QColor accent = look.value(QStringLiteral("accent")).value<QColor>();
    const QColor line = look.value(QStringLiteral("line")).value<QColor>();
    const QColor codeBg = look.value(QStringLiteral("codeBackground")).value<QColor>();
    const qreal base = doc->defaultFont().pointSizeF();

    doc->setMarkdown(text);

    // Character formats per fragment, gathered first and applied after, so the walk is not
    // changed under it
    QList<QPair<QPair<int, int>, QTextCharFormat>> spans;
    struct Run { int start, end; QStringList lines; };
    QList<Run> codeRuns;
    for (QTextBlock b = doc->begin(); b.isValid(); b = b.next()) {
        const QTextBlockFormat bf = b.blockFormat();
        // Code blocks in a box of their own, below
        if (bf.nonBreakableLines() || bf.hasProperty(QTextFormat::BlockCodeFence)) {
            if (!codeRuns.isEmpty() && codeRuns.last().end + 1 == b.position()) {
                codeRuns.last().end = b.position() + b.length() - 1;
                codeRuns.last().lines << b.text();
            } else {
                codeRuns.append({b.position(), b.position() + b.length() - 1, {b.text()}});
            }
            continue;
        }
        const int level = bf.headingLevel();
        const bool quote = bf.property(QTextFormat::BlockQuoteLevel).toInt() > 0;
        for (auto it = b.begin(); !it.atEnd(); ++it) {
            const QTextFragment frag = it.fragment();
            const QTextCharFormat old = frag.charFormat();
            QTextCharFormat f = old;
            if (level > 0) {
                // Qt's own heading sizes are small; the size set here instead
                static const qreal scale[] = {1.7, 1.4, 1.2, 1.05, 1.0, 1.0};
                f.clearProperty(QTextFormat::FontSizeAdjustment);
                f.setFontPointSize(base * scale[qMin(level, 6) - 1]);
                f.setFontWeight(QFont::Bold);
                f.setForeground(level <= 2 ? accent : textColor);
            }
            if (quote) {
                f.setForeground(dim);
                f.setFontItalic(true);
            }
            if (old.fontFixedPitch() || old.fontFamilies().toStringList().contains(QStringLiteral("monospace"))) {
                f.setFontFamilies({mono});
                f.setBackground(codeBg);
            }
            if (old.isAnchor())
                f.setForeground(accent);
            spans.append({{frag.position(), frag.position() + frag.length()}, f});
        }
    }
    QTextCursor c(doc);
    for (const auto &s : spans) {
        c.setPosition(s.first.first);
        c.setPosition(s.first.second, QTextCursor::KeepAnchor);
        c.setCharFormat(s.second);
    }

    // Spacing between paragraphs and a line under the big headings
    for (QTextBlock b = doc->begin(); b.isValid(); b = b.next()) {
        QTextBlockFormat bf = b.blockFormat();
        const int level = bf.headingLevel();
        if (level > 0) {
            bf.setTopMargin(base * (level <= 2 ? 1.6 : 1.2));
            bf.setBottomMargin(base * 0.5);
        } else if (bf.property(QTextFormat::BlockQuoteLevel).toInt() > 0) {
            bf.setLeftMargin(base * 2);
        }
        c.setPosition(b.position());
        c.setBlockFormat(bf);
    }

    // Code blocks: the lines moved into a padded box, from the last so positions stay right
    QTextFrameFormat box;
    box.setBackground(codeBg);
    box.setPadding(base);
    box.setMargin(base * 0.6);
    box.setBorder(0);
    QTextCharFormat codeChar;
    codeChar.setFontFamilies({mono});
    codeChar.setFontPointSize(base * 0.92);
    codeChar.setForeground(textColor);
    for (auto r = codeRuns.crbegin(); r != codeRuns.crend(); ++r) {
        c.setPosition(r->start);
        c.setPosition(r->end, QTextCursor::KeepAnchor);
        QTextFrame *frame = c.insertFrame(box);
        for (auto it = frame->begin(); !it.atEnd(); ++it) {
            QTextBlock b = it.currentBlock();
            QTextBlockFormat bf = b.blockFormat();
            bf.setTopMargin(0);
            bf.setBottomMargin(0);
            QTextCursor bc(b);
            bc.setBlockFormat(bf);
            bc.movePosition(QTextCursor::EndOfBlock, QTextCursor::KeepAnchor);
            bc.mergeCharFormat(codeChar);
        }
        // insertFrame leaves an empty line above the box
        QTextBlock above = doc->findBlock(frame->firstPosition() - 1);
        if (above.length() == 1 && above.previous().isValid()) {
            c.setPosition(above.position());
            c.deletePreviousChar();
        }
    }

    // Tables: thin lines in the theme, room in the cells, the header row bold
    for (QTextFrame *frame : doc->rootFrame()->childFrames()) {
        auto *table = qobject_cast<QTextTable *>(frame);
        if (!table)
            continue;
        QTextTableFormat tf = table->format();
        tf.setBorder(1);
        tf.setBorderBrush(line);
        tf.setBorderStyle(QTextFrameFormat::BorderStyle_Solid);
        tf.setBorderCollapse(true);
        tf.setCellPadding(base * 0.5);
        tf.setCellSpacing(0);
        tf.setMargin(base * 0.6);
        table->setFormat(tf);
        // Every cell without paragraph margins (Qt gives the first cell after a code block
        // some), the header row bold
        QTextCharFormat head;
        head.setFontWeight(QFont::Bold);
        for (int row = 0; row < table->rows(); ++row) {
            for (int col = 0; col < table->columns(); ++col) {
                const QTextTableCell cell = table->cellAt(row, col);
                QTextCursor cc = cell.firstCursorPosition();
                // and an empty line before it
                if (cc.block().length() == 1 && cc.block().next().position() < cell.lastPosition()) {
                    cc.deleteChar();
                    cc = cell.firstCursorPosition();
                }
                QTextBlockFormat bf = cc.blockFormat();
                bf.setTopMargin(0);
                bf.setBottomMargin(0);
                cc.setPosition(cell.lastCursorPosition().position(), QTextCursor::KeepAnchor);
                cc.mergeBlockFormat(bf);
                if (row == 0)
                    cc.mergeCharFormat(head);
            }
        }
    }
    doc->setModified(false);
}

// What the file looks like after this editor read or wrote it; changes from that are someone else's
void Document::stamp()
{
    QFileInfo fi(m_path);
    m_mtime = fi.lastModified();
    m_size = fi.exists() ? fi.size() : -1;
    // A save renames a new file into place, which drops it from the watcher
    if (fi.exists() && !m_watcher.files().contains(m_path))
        m_watcher.addPath(m_path);
}

void Document::checkDisk()
{
    if (m_path.isEmpty())
        return;
    QFileInfo fi(m_path);
    if (!fi.exists()) {
        m_size = -1;
        emit removedOnDisk();
        return;
    }
    if (!m_watcher.files().contains(m_path))
        m_watcher.addPath(m_path);
    if (fi.lastModified() == m_mtime && fi.size() == m_size)
        return;
    m_mtime = fi.lastModified();
    m_size = fi.size();
    emit changedOnDisk();
}

QString Document::recoveryDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation)
        + "/kaku/recovery";
}

void Document::keep(const QString &text)
{
    QDir().mkpath(recoveryDir());
    QSaveFile f(recoveryDir() + "/" + m_id + ".json");
    if (!f.open(QIODevice::WriteOnly))
        return;
    f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    f.write(QJsonDocument(QJsonObject{{"path", m_path}, {"text", text}}).toJson(QJsonDocument::Compact));
    f.commit();
}

void Document::forget()
{
    QFile::remove(recoveryDir() + "/" + m_id + ".json");
}

QVariantList Document::recovered()
{
    QVariantList out;
    QDir dir(recoveryDir());
    for (const QFileInfo &fi : dir.entryInfoList({"*.json"}, QDir::Files, QDir::Time | QDir::Reversed)) {
        QFile f(fi.absoluteFilePath());
        if (!f.open(QIODevice::ReadOnly))
            continue;
        QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
        out.append(QVariantMap{{"id", fi.completeBaseName()},
                               {"path", o.value("path").toString()},
                               {"text", o.value("text").toString()}});
    }
    return out;
}

void Document::adopt(const QString &id)
{
    if (id == m_id)
        return;
    forget();
    m_id = id;
}

void Document::setPath(const QString &p)
{
    if (p == m_path)
        return;
    if (!m_path.isEmpty())
        m_watcher.removePath(m_path);
    m_path = p;
    emit pathChanged();
}

void Document::setError(const QString &e)
{
    if (e == m_error)
        return;
    m_error = e;
    emit errorChanged();
}
