#include "immurok-qt/shim.h"

#include <QtGui/QClipboard>
#include <QtGui/QGuiApplication>
#include <QtGui/QIcon>
#include <QtQuickControls2/QQuickStyle>

void shim_clipboard_set(const QString& text)
{
    if (auto* clipboard = QGuiApplication::clipboard()) {
        clipboard->setText(text);
    }
}

QString shim_clipboard_get()
{
    auto* clipboard = QGuiApplication::clipboard();
    return clipboard ? clipboard->text() : QString();
}

void shim_configure_app(const QString& desktopFileName, const QString& iconResource)
{
    QGuiApplication::setDesktopFileName(desktopFileName);
    QGuiApplication::setQuitOnLastWindowClosed(false);
    QGuiApplication::setWindowIcon(QIcon(iconResource));
}

void shim_use_fusion_style()
{
    QQuickStyle::setStyle(QStringLiteral("Fusion"));
}
