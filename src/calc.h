#pragma once
#include <QList>
#include <QObject>
#include <QStringList>
#include <QtQml/qqmlregistration.h>

// The calculator: numbers and operators as they are keyed in, worked out with the usual
// precedence (^ first, then × and ÷, then + and −) when = is pressed
class Calc : public QObject {
    Q_OBJECT
    QML_ELEMENT
    // The big number: what is being typed, or the result
    Q_PROPERTY(QString display READ display NOTIFY changed)
    // The line above it: the sum so far, ending in = after a result
    Q_PROPERTY(QString expression READ expression NOTIFY changed)
    Q_PROPERTY(bool failed READ failed NOTIFY changed)

public:
    using QObject::QObject;
    QString display() const;
    QString expression() const;
    bool failed() const { return !m_error.isEmpty(); }

    Q_INVOKABLE void digit(const QString &d);
    Q_INVOKABLE void point();
    // + − × ÷ ^
    Q_INVOKABLE void op(const QString &o);
    Q_INVOKABLE void equals();
    Q_INVOKABLE void clear();
    Q_INVOKABLE void backspace();
    Q_INVOKABLE void sign();
    Q_INVOKABLE void percent();
    Q_INVOKABLE void copy() const;
    Q_INVOKABLE void paste();

signals:
    void changed();

private:
    // Works the sum out; false with m_error set when it cannot be
    bool evaluate(QList<double> nums, QStringList ops, double &out);
    void startFromResult();
    static QString format(double v);
    static QString group(const QString &plain);
    QString raw() const;

    QList<double> m_nums;
    QStringList m_ops;
    // The number being typed, as typed; empty when none is
    QString m_entry;
    bool m_done = false;
    double m_result = 0;
    QString m_doneExpr;
    QString m_error;
};
