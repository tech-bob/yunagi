#include "calc.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QRegularExpression>
#include <cmath>

static const int MaxDigits = 15;

// Thin space between thousands: 1 234 567.89
static const QChar Gap(0x2009);

QString Calc::group(const QString &plain)
{
    QString s = plain;
    QString sign;
    if (s.startsWith('-')) {
        sign = "−";
        s.remove(0, 1);
    }
    const qsizetype dot = s.indexOf('.');
    QString whole = dot < 0 ? s : s.left(dot);
    const QString frac = dot < 0 ? QString() : s.mid(dot);
    for (qsizetype i = whole.size() - 3; i > 0; i -= 3)
        whole.insert(i, Gap);
    return sign + whole + frac;
}

// At most 12 significant digits, no trailing zeros; very large or small in e-notation
QString Calc::format(double v)
{
    if (v == 0)
        return "0";
    const double a = std::fabs(v);
    if (a >= 1e15 || a < 1e-9)
        return QString::number(v, 'g', 10);
    QString s = QString::number(v, 'f', std::max(0, 11 - int(std::floor(std::log10(a)))));
    if (s.contains('.')) {
        while (s.endsWith('0'))
            s.chop(1);
        if (s.endsWith('.'))
            s.chop(1);
    }
    return s == "-0" ? "0" : s;
}

QString Calc::raw() const
{
    if (!m_entry.isEmpty())
        return m_entry;
    if (m_done)
        return format(m_result);
    return m_nums.isEmpty() ? "0" : format(m_nums.last());
}

QString Calc::display() const
{
    if (!m_error.isEmpty())
        return m_error;
    const QString r = raw();
    return r.contains('e') ? r : group(r);
}

QString Calc::expression() const
{
    if (m_done)
        return m_doneExpr;
    QStringList parts;
    for (int i = 0; i < m_nums.size(); ++i) {
        parts << group(format(m_nums[i]));
        if (i < m_ops.size())
            parts << m_ops[i];
    }
    return parts.join(' ');
}

void Calc::clear()
{
    m_nums.clear();
    m_ops.clear();
    m_entry.clear();
    m_done = false;
    m_result = 0;
    m_doneExpr.clear();
    m_error.clear();
    emit changed();
}

// After a result, the next operator carries on from it
void Calc::startFromResult()
{
    const double r = m_result;
    clear();
    m_nums << r;
}

void Calc::digit(const QString &d)
{
    if (!m_error.isEmpty() || m_done)
        clear();
    QString digits = m_entry;
    digits.remove('-').remove('.');
    if (digits.size() >= MaxDigits)
        return;
    if (m_entry == "0")
        m_entry = d;
    else if (m_entry == "-0")
        m_entry = "-" + d;
    else
        m_entry += d;
    emit changed();
}

void Calc::point()
{
    if (!m_error.isEmpty() || m_done)
        clear();
    if (m_entry.isEmpty())
        m_entry = "0";
    if (!m_entry.contains('.'))
        m_entry += '.';
    emit changed();
}

void Calc::op(const QString &o)
{
    if (!m_error.isEmpty())
        clear();
    if (m_done)
        startFromResult();
    if (!m_entry.isEmpty()) {
        m_nums << m_entry.toDouble();
        m_entry.clear();
    } else if (m_nums.isEmpty()) {
        m_nums << 0;
    } else if (m_ops.size() == m_nums.size()) {
        // Another operator straight after one replaces it
        m_ops.last() = o;
        emit changed();
        return;
    }
    m_ops << o;
    emit changed();
}

bool Calc::evaluate(QList<double> nums, QStringList ops, double &out)
{
    if (nums.isEmpty()) {
        out = 0;
        return true;
    }
    // Powers first, from the right: 2 ^ 3 ^ 2 is 2 ^ 9
    for (qsizetype i = ops.size() - 1; i >= 0; --i) {
        if (ops[i] == "^") {
            nums[i] = std::pow(nums[i], nums[i + 1]);
            nums.removeAt(i + 1);
            ops.removeAt(i);
        }
    }
    for (qsizetype i = 0; i < ops.size();) {
        if (ops[i] == "×" || ops[i] == "÷") {
            if (ops[i] == "÷" && nums[i + 1] == 0) {
                m_error = "Can't divide by zero";
                return false;
            }
            nums[i] = ops[i] == "×" ? nums[i] * nums[i + 1] : nums[i] / nums[i + 1];
            nums.removeAt(i + 1);
            ops.removeAt(i);
        } else {
            ++i;
        }
    }
    double v = nums[0];
    for (qsizetype i = 0; i < ops.size(); ++i)
        v = ops[i] == "+" ? v + nums[i + 1] : v - nums[i + 1];
    if (!std::isfinite(v)) {
        m_error = "Too large";
        return false;
    }
    out = v;
    return true;
}

void Calc::equals()
{
    if (!m_error.isEmpty() || m_done)
        return;
    // A number alone has nothing to work out
    if (m_ops.isEmpty())
        return;
    if (!m_entry.isEmpty()) {
        m_nums << m_entry.toDouble();
        m_entry.clear();
    }
    // An operator with nothing after it is left out
    if (m_ops.size() == m_nums.size())
        m_ops.removeLast();
    const QString expr = expression();
    double v;
    if (!evaluate(m_nums, m_ops, v)) {
        m_nums.clear();
        m_ops.clear();
        emit changed();
        return;
    }
    m_result = v;
    m_doneExpr = expr + " =";
    m_done = true;
    m_nums.clear();
    m_ops.clear();
    emit changed();
}

void Calc::backspace()
{
    if (!m_error.isEmpty()) {
        clear();
        return;
    }
    if (m_done)
        return;
    if (!m_entry.isEmpty()) {
        m_entry.chop(1);
        if (m_entry == "-")
            m_entry.clear();
    } else if (!m_ops.isEmpty() && m_ops.size() == m_nums.size()) {
        // Taking back an operator puts the number before it back in the field
        m_ops.removeLast();
        m_entry = format(m_nums.takeLast());
    }
    emit changed();
}

void Calc::sign()
{
    if (!m_error.isEmpty())
        return;
    if (m_done) {
        m_result = -m_result;
        m_doneExpr.clear();
    } else if (!m_entry.isEmpty()) {
        m_entry = m_entry.startsWith('-') ? m_entry.mid(1) : "-" + m_entry;
    } else {
        m_entry = "-0";
    }
    emit changed();
}

// After + or −, a percentage of the running total (200 + 10 % is 200 + 20);
// otherwise the number divided by 100
void Calc::percent()
{
    if (!m_error.isEmpty() || m_entry.isEmpty())
        return;
    const double cur = m_entry.toDouble();
    double v = cur / 100;
    if (!m_ops.isEmpty() && (m_ops.last() == "+" || m_ops.last() == "−")) {
        double base;
        if (evaluate(m_nums, m_ops.mid(0, m_ops.size() - 1), base))
            v = base * cur / 100;
        m_error.clear();
    }
    m_entry = format(v);
    emit changed();
}

void Calc::copy() const
{
    if (m_error.isEmpty())
        QGuiApplication::clipboard()->setText(raw());
}

// A number with or without spaces between thousands; a comma alone is a decimal comma
void Calc::paste()
{
    QString t = QGuiApplication::clipboard()->text().trimmed();
    t.remove(QRegularExpression(QStringLiteral("[\\s\\x{2009}\\x{202F}\\x{00A0}]")));
    t.replace(QChar(0x2212), '-');
    if (t.contains('.') && t.contains(','))
        t.remove(',');
    else
        t.replace(',', '.');
    bool ok = false;
    const double v = t.toDouble(&ok);
    if (!ok)
        return;
    if (!m_error.isEmpty() || m_done)
        clear();
    m_entry = format(v);
    emit changed();
}
