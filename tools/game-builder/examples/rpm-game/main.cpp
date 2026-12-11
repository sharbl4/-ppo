// SPDX-License-Identifier: MIT
#include <QtGui/QBackingStore>
#include <QtGui/QGuiApplication>
#include <QtGui/QMouseEvent>
#include <QtGui/QPainter>
#include <QtGui/QWindow>

class TargetGame : public QWindow {
public:
    TargetGame() : store(this) {
        setTitle(QStringLiteral("Поймай точку"));
        resize(380, 600);
    }

protected:
    void exposeEvent(QExposeEvent *) override { draw(); }
    void resizeEvent(QResizeEvent *) override { draw(); }
    void mousePressEvent(QMouseEvent *event) override {
        const QPointF offset = event->localPos() - target();
        if (offset.x() * offset.x() + offset.y() * offset.y() <= 45 * 45) {
            ++score;
            draw();
        }
    }

private:
    QBackingStore store;
    int score = 0;

    QPointF target() const {
        const int x = 48 + (score * 197 + 89) % qMax(1, width() - 96);
        const int y = 115 + (score * 113 + 89) % qMax(1, height() - 175);
        return QPointF(x, y);
    }

    void draw() {
        if (!isExposed())
            return;
        const QRect area(QPoint(), size());
        store.resize(size());
        store.beginPaint(area);
        QPainter painter(store.paintDevice());
        painter.setRenderHint(QPainter::Antialiasing);
        painter.fillRect(area, QColor("#172444"));
        painter.setPen(QColor("#e9f4ff"));
        painter.setFont(QFont(QStringLiteral("Sans"), 18));
        painter.drawText(QRect(0, 20, width(), 65), Qt::AlignCenter,
                         QStringLiteral("Попадания: %1").arg(score));
        painter.setPen(Qt::NoPen);
        painter.setBrush(QColor("#63e0c1"));
        painter.drawEllipse(target(), 45, 45);
        painter.end();
        store.endPaint();
        store.flush(area);
    }
};

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    TargetGame game;
    game.show();
    return app.exec();
}
