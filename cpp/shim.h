#pragma once

#include <QtCore/QString>

void shim_clipboard_set(const QString& text);
QString shim_clipboard_get();
void shim_configure_app(const QString& desktopFileName, const QString& iconResource);
void shim_use_fusion_style();
