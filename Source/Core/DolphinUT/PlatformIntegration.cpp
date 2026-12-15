// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DolphinUT/PlatformIntegration.h"

#include <QScreen>
#include <QWindow>

namespace
{
QString OrientationName(Qt::ScreenOrientation orientation)
{
  switch (orientation)
  {
  case Qt::PortraitOrientation:
    return QStringLiteral("portrait");
  case Qt::LandscapeOrientation:
    return QStringLiteral("landscape");
  case Qt::InvertedPortraitOrientation:
    return QStringLiteral("inverted portrait");
  case Qt::InvertedLandscapeOrientation:
    return QStringLiteral("inverted landscape");
  default:
    return QStringLiteral("primary");
  }
}
}  // namespace

void PlatformIntegration::PreferLandscape(QWindow* window)
{
  LogScreen(window);
}

void PlatformIntegration::LogScreen(QWindow* window)
{
  if (!window)
    return;
  if (QScreen* screen = window->screen())
  {
    emit message(QStringLiteral("screen %1x%2, orientation %3, primary %4")
                     .arg(screen->size().width())
                     .arg(screen->size().height())
                     .arg(OrientationName(screen->orientation()))
                     .arg(OrientationName(screen->primaryOrientation())));
    connect(screen, &QScreen::orientationChanged, this, [this](Qt::ScreenOrientation orientation) {
      emit message(QStringLiteral("screen orientation: %1").arg(OrientationName(orientation)));
    });
  }
}
