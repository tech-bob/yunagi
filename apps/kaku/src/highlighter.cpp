#include "highlighter.h"

#include <QRegularExpression>
#include <QTextDocument>

// Block states: inside a ``` fence or not
enum { Prose = 0, Fence = 1 };

void SearchHighlighter::setQuickDocument(QQuickTextDocument *doc)
{
    if (doc == m_doc)
        return;
    m_doc = doc;
    setDocument(doc ? doc->textDocument() : nullptr);
    emit documentChanged();
}

void SearchHighlighter::setTerm(const QString &term)
{
    if (term == m_term)
        return;
    m_term = term;
    rehighlight();
    emit termChanged();
}

void SearchHighlighter::setColor(const QColor &color)
{
    if (color == m_color)
        return;
    m_color = color;
    rehighlight();
    emit colorChanged();
}

void SearchHighlighter::setMarkdown(bool on)
{
    if (on == m_markdown)
        return;
    m_markdown = on;
    rehighlight();
    emit markdownChanged();
}

void SearchHighlighter::setStyle(QColor &field, const QColor &c)
{
    if (c == field)
        return;
    field = c;
    if (m_markdown)
        rehighlight();
    emit styleChanged();
}

void SearchHighlighter::setMono(const QString &f)
{
    if (f == m_mono)
        return;
    m_mono = f;
    if (m_markdown)
        rehighlight();
    emit styleChanged();
}

void SearchHighlighter::merge(int start, int length, const QTextCharFormat &f)
{
    for (int i = start; i < start + length; ++i) {
        QTextCharFormat c = format(i);
        c.merge(f);
        setFormat(i, 1, c);
    }
}

void SearchHighlighter::markdownBlock(const QString &text)
{
    QTextCharFormat marker;
    marker.setForeground(m_marker);
    QTextCharFormat code;
    code.setFontFamilies({m_mono});
    code.setBackground(m_codeBg);

    // Fenced code: the fence lines toned down, everything between in the code style
    static const QRegularExpression fenceRe(QStringLiteral("^\\s{0,3}(```|~~~)"));
    const bool fenceLine = fenceRe.match(text).hasMatch();
    if (previousBlockState() == Fence) {
        if (fenceLine) {
            setFormat(0, int(text.size()), marker);
            setCurrentBlockState(Prose);
        } else {
            setFormat(0, int(text.size()), code);
            setCurrentBlockState(Fence);
        }
        return;
    }
    setCurrentBlockState(Prose);
    if (fenceLine) {
        setFormat(0, int(text.size()), marker);
        setCurrentBlockState(Fence);
        return;
    }

    // Heading: the #s toned down, the words bold
    static const QRegularExpression headingRe(QStringLiteral("^(#{1,6})(\\s+)(.*)$"));
    if (auto m = headingRe.match(text); m.hasMatch()) {
        QTextCharFormat bold;
        bold.setFontWeight(QFont::Bold);
        setFormat(0, int(m.capturedLength(1) + m.capturedLength(2)), marker);
        setFormat(int(m.capturedStart(3)), int(m.capturedLength(3)), bold);
    }

    // Quote: the > toned down, the text in the quote colour and italic
    static const QRegularExpression quoteRe(QStringLiteral("^(\\s{0,3}>\\s?)(.*)$"));
    if (auto m = quoteRe.match(text); m.hasMatch()) {
        QTextCharFormat quote;
        quote.setForeground(m_quote);
        quote.setFontItalic(true);
        setFormat(0, int(m.capturedLength(1)), marker);
        setFormat(int(m.capturedStart(2)), int(m.capturedLength(2)), quote);
    }

    // List marks and task boxes in the accent
    static const QRegularExpression listRe(QStringLiteral("^\\s*([-*+]|\\d+[.)])(\\s+\\[[ xX]\\])?\\s"));
    if (auto m = listRe.match(text); m.hasMatch()) {
        QTextCharFormat mark;
        mark.setForeground(m_accent);
        setFormat(int(m.capturedStart(1)), int(m.capturedEnd(m.lastCapturedIndex()) - m.capturedStart(1)), mark);
    }

    // Table row: the mono font, so the columns line up; the |---| row toned down
    static const QRegularExpression tableRe(QStringLiteral("^\\s{0,3}\\|.*\\|\\s*$"));
    static const QRegularExpression delimiterRe(QStringLiteral("^\\s{0,3}\\|(\\s*:?-+:?\\s*\\|)+\\s*$"));
    const bool tableRow = tableRe.match(text).hasMatch();
    if (tableRow) {
        QTextCharFormat mono;
        mono.setFontFamilies({m_mono});
        setFormat(0, int(text.size()), mono);
        if (delimiterRe.match(text).hasMatch()) {
            merge(0, int(text.size()), marker);
            return;
        }
    }

    // Inline code first: nothing inside it is markup
    static const QRegularExpression codeRe(QStringLiteral("(`+)([^`]+?)\\1"));
    QList<QPair<int, int>> codeSpans;
    for (auto it = codeRe.globalMatch(text); it.hasNext();) {
        auto m = it.next();
        merge(int(m.capturedStart(0)), int(m.capturedLength(0)), code);
        merge(int(m.capturedStart(1)), int(m.capturedLength(1)), marker);
        merge(int(m.capturedEnd(2)), int(m.capturedLength(1)), marker);
        codeSpans.append({int(m.capturedStart(0)), int(m.capturedEnd(0))});
    }
    auto inCode = [&](qsizetype pos) {
        for (const auto &s : codeSpans)
            if (pos >= s.first && pos < s.second)
                return true;
        return false;
    };

    // Emphasis: the content styled, the stars and underscores toned down
    struct Rule { QRegularExpression re; bool bold, italic, strike; };
    static const QList<Rule> rules = {
        {QRegularExpression(QStringLiteral("(\\*\\*\\*|___)(?=\\S)(.+?)(?<=\\S)\\1")), true, true, false},
        {QRegularExpression(QStringLiteral("(\\*\\*|__)(?=\\S)(.+?)(?<=\\S)\\1")), true, false, false},
        {QRegularExpression(QStringLiteral("(?<![*\\w])(\\*|_)(?=[^\\s*_])(.+?)(?<=[^\\s*_])\\1(?![*\\w])")), false, true, false},
        {QRegularExpression(QStringLiteral("(~~)(?=\\S)(.+?)(?<=\\S)\\1")), false, false, true},
    };
    for (const Rule &r : rules) {
        for (auto it = r.re.globalMatch(text); it.hasNext();) {
            auto m = it.next();
            if (inCode(m.capturedStart(0)))
                continue;
            QTextCharFormat f;
            if (r.bold)
                f.setFontWeight(QFont::Bold);
            if (r.italic)
                f.setFontItalic(true);
            if (r.strike)
                f.setFontStrikeOut(true);
            merge(int(m.capturedStart(2)), int(m.capturedLength(2)), f);
            merge(int(m.capturedStart(1)), int(m.capturedLength(1)), marker);
            merge(int(m.capturedEnd(2)), int(m.capturedLength(1)), marker);
        }
    }

    // Links: the words in the accent, the brackets and the address toned down
    static const QRegularExpression linkRe(QStringLiteral("(!?\\[)([^\\]]+)(\\]\\([^)]*\\))"));
    for (auto it = linkRe.globalMatch(text); it.hasNext();) {
        auto m = it.next();
        if (inCode(m.capturedStart(0)))
            continue;
        QTextCharFormat words;
        words.setForeground(m_accent);
        merge(int(m.capturedStart(1)), int(m.capturedLength(1)), marker);
        merge(int(m.capturedStart(2)), int(m.capturedLength(2)), words);
        merge(int(m.capturedStart(3)), int(m.capturedLength(3)), marker);
    }

    // The |s between the cells, not an escaped \| or one in code
    if (tableRow)
        for (qsizetype i = text.indexOf(u'|'); i >= 0; i = text.indexOf(u'|', i + 1))
            if (!inCode(i) && (i == 0 || text[i - 1] != u'\\'))
                merge(int(i), 1, marker);

    // Horizontal rule
    static const QRegularExpression ruleRe(QStringLiteral("^\\s{0,3}([-*_])(\\s*\\1){2,}\\s*$"));
    if (ruleRe.match(text).hasMatch())
        setFormat(0, int(text.size()), marker);
}

void SearchHighlighter::highlightBlock(const QString &text)
{
    if (m_markdown)
        markdownBlock(text);
    else
        setCurrentBlockState(Prose);
    if (m_term.isEmpty())
        return;
    // Case matters only when the search has capitals, as in Document::find
    Qt::CaseSensitivity cs = m_term != m_term.toLower() ? Qt::CaseSensitive : Qt::CaseInsensitive;
    QTextCharFormat hit;
    hit.setBackground(m_color);
    for (qsizetype i = text.indexOf(m_term, 0, cs); i >= 0; i = text.indexOf(m_term, i + m_term.size(), cs))
        merge(int(i), int(m_term.size()), hit);
}
