#pragma once
#include <QColor>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>
#include <QTextCharFormat>
#include <QtQml/qqmlregistration.h>

// Marks every match of the search, and in Markdown styles headings, emphasis, code,
// quotes, lists, tables and links in place, with the markup characters toned down
class SearchHighlighter : public QSyntaxHighlighter {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setQuickDocument NOTIFY documentChanged)
    Q_PROPERTY(QString term MEMBER m_term WRITE setTerm NOTIFY termChanged)
    Q_PROPERTY(QColor color MEMBER m_color WRITE setColor NOTIFY colorChanged)
    Q_PROPERTY(bool markdown MEMBER m_markdown WRITE setMarkdown NOTIFY markdownChanged)
    // Theme for Markdown: the markup characters, links and list marks, code, quotes
    Q_PROPERTY(QColor markerColor MEMBER m_marker WRITE setMarker NOTIFY styleChanged)
    Q_PROPERTY(QColor accentColor MEMBER m_accent WRITE setAccent NOTIFY styleChanged)
    Q_PROPERTY(QColor codeBackground MEMBER m_codeBg WRITE setCodeBg NOTIFY styleChanged)
    Q_PROPERTY(QColor quoteColor MEMBER m_quote WRITE setQuote NOTIFY styleChanged)
    Q_PROPERTY(QString monoFamily MEMBER m_mono WRITE setMono NOTIFY styleChanged)

public:
    explicit SearchHighlighter(QObject *parent = nullptr) : QSyntaxHighlighter(parent) {}
    QQuickTextDocument *document() const { return m_doc; }
    void setQuickDocument(QQuickTextDocument *doc);
    void setTerm(const QString &term);
    void setColor(const QColor &color);
    void setMarkdown(bool on);
    void setMarker(const QColor &c) { setStyle(m_marker, c); }
    void setAccent(const QColor &c) { setStyle(m_accent, c); }
    void setCodeBg(const QColor &c) { setStyle(m_codeBg, c); }
    void setQuote(const QColor &c) { setStyle(m_quote, c); }
    void setMono(const QString &f);

signals:
    void documentChanged();
    void termChanged();
    void colorChanged();
    void markdownChanged();
    void styleChanged();

protected:
    void highlightBlock(const QString &text) override;

private:
    void setStyle(QColor &field, const QColor &c);
    void markdownBlock(const QString &text);
    // Adds to whatever format the characters already have
    void merge(int start, int length, const QTextCharFormat &f);
    QQuickTextDocument *m_doc = nullptr;
    QString m_term, m_mono;
    QColor m_color, m_marker, m_accent, m_codeBg, m_quote;
    bool m_markdown = false;
};
