// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DolphinUT/GameWindow.h"

#include <algorithm>

#include <QExposeEvent>
#include <QGuiApplication>
#include <QKeyEvent>
#include <QTimer>
#include <QResizeEvent>
#include <QScreen>
#include <QTouchEvent>
#include <qpa/qplatformnativeinterface.h>
#include <qpa/qplatformwindow.h>
#if __has_include(<wayland-client-protocol.h>)
#include <wayland-client-protocol.h>
#endif

#include "DolphinUT/Emulator.h"
#include "DolphinUT/TouchOverlay.h"

GameWindow::GameWindow()
{
  setTitle(QStringLiteral("Dolphin"));
  setFlag(Qt::WindowDoesNotAcceptFocus, false);
  // Sizes settle in steps (a rotation passes through the size without the panel for ~0.2 s), so
  // check once things are quiet.
  m_fullscreen_check.setSingleShot(true);
  m_fullscreen_check.setInterval(500);
  connect(&m_fullscreen_check, &QTimer::timeout, this, &GameWindow::CheckFullscreen);
  connect(this, &QWindow::activeChanged, this, [this] {
    if (isActive())
    {
      // Back from another app: a new situation, with its own retries.
      m_fullscreen_retries = 0;
      m_fullscreen_check.start();
    }
  });
}

void GameWindow::RefreshFullscreen()
{
  // Once the library window's unmapping has reached phoc (the request goes after it in any case).
  QTimer::singleShot(100, this, &GameWindow::RefreshFullscreenNow);
}

void GameWindow::RefreshFullscreenNow()
{
  // phoc (view.c, phoc_view_set_fullscreen) registers a window that is already fullscreen as the
  // output's fullscreen window again, without the focus check it makes for a window becoming
  // fullscreen. Qt sends nothing for a state it already has, and leaving fullscreen first made phoc
  // answer with the maximized size; so xdg_toplevel.set_fullscreen goes out directly, on the
  // window's own xdg_toplevel (Qt's "xdg_toplevel" native resource), with no output (its own).
#if __has_include(<wayland-client-protocol.h>)
  QPlatformNativeInterface* const native = QGuiApplication::platformNativeInterface();
  auto* const toplevel = static_cast<wl_proxy*>(native->nativeResourceForWindow("xdg_toplevel", this));
  auto* const display = static_cast<wl_display*>(native->nativeResourceForWindow("display", this));
  if (!toplevel || !display)
    return;
  constexpr uint32_t XDG_TOPLEVEL_SET_FULLSCREEN = 11;  // xdg-shell's request opcode
  wl_proxy_marshal_flags(toplevel, XDG_TOPLEVEL_SET_FULLSCREEN, nullptr,
                         wl_proxy_get_version(toplevel), 0, nullptr);
  wl_display_flush(display);
  Emulator::LogFromAnyThread(QStringLiteral("game window: fullscreen asked again (xdg_toplevel)"));
#endif
}

bool GameWindow::event(QEvent* event)
{
  switch (event->type())
  {
  case QEvent::TouchBegin:
  case QEvent::TouchUpdate:
  case QEvent::TouchEnd:
  case QEvent::TouchCancel:
    if (m_overlay)
    {
      const auto* touch = static_cast<QTouchEvent*>(event);
      m_overlay->HandleTouch(touch->points(), QSizeF(RenderSize()), TouchTransform(),
                             event->type() == QEvent::TouchCancel);
    }
    event->accept();
    return true;
  case QEvent::Close:
    // Closing the game window (Lomiri's app spread) stops the game; the emulator then destroys the
    // window itself.
    emit CloseRequested();
    event->ignore();
    return true;
  default:
    return QWindow::event(event);
  }
}

namespace
{
bool IsBackKey(const QKeyEvent* event)
{
  return event->key() == Qt::Key_Escape || event->key() == Qt::Key_Back;
}

// As Android's onKeyLongPress for Back.
constexpr qint64 LONG_PRESS_MS = 500;
}  // namespace

void GameWindow::keyPressEvent(QKeyEvent* event)
{
  if (!IsBackKey(event))
    return QWindow::keyPressEvent(event);
  if (!event->isAutoRepeat())
    m_back_pressed.start();
  event->accept();
}

void GameWindow::keyReleaseEvent(QKeyEvent* event)
{
  if (!IsBackKey(event))
    return QWindow::keyReleaseEvent(event);
  event->accept();
  if (event->isAutoRepeat() || !m_back_pressed.isValid())
    return;
  const bool long_press = m_back_pressed.elapsed() >= LONG_PRESS_MS;
  m_back_pressed.invalidate();
  if (long_press)
    emit StopRequested();
  else
    emit MenuRequested();
}

QSize GameWindow::PhysicalSize() const
{
  return PhysicalSizeOf(this);
}

QSize GameWindow::PhysicalSizeOf(const QWindow* window)
{
  // The platform window's geometry follows the compositor at once (QWindow::size() can lag during a
  // rotation). It is in the surface's coordinates: device pixels under Lomiri (scale 1), logical
  // pixels on Wayland compositors that scale (3 under Phosh on the Redmi Note 12 5G), so it is
  // multiplied by the platform window's ratio; at 1 nothing changes.
  if (const QPlatformWindow* platform_window = window->handle())
  {
    const QSizeF size = QSizeF(platform_window->geometry().size()) * platform_window->devicePixelRatio();
    return size.toSize();
  }
  return (QSizeF(window->size()) * window->devicePixelRatio()).toSize();
}

// Lomiri (Mir 1.8) ignores xdg_toplevel.set_fullscreen sent before the window is first mapped, and
// the top panel then stays over the game. Map the window normally, then ask for fullscreen, as
// DolphinQt's fullscreen toggle does (docs/ut-port/stage3.2-emulation.md).
void GameWindow::exposeEvent(QExposeEvent* event)
{
  QWindow::exposeEvent(event);
  // A new surface (shown again) starts untransformed.
  ApplyBufferTransform();
  if (isExposed() && !m_fullscreen_requested)
  {
    m_fullscreen_requested = true;
    QTimer::singleShot(0, this, [this] { showFullScreen(); });
  }
}

// Lomiri managing the app (started from the drawer, not over adb) keeps window states per app, and
// does not always give the fullscreen window the whole screen: after switching back to the app,
// the game came back 2400x1017 in landscape, the size without the 63 px panel, with the panel
// hidden, so the wallpaper showed in a strip below the picture (S5). Asking for fullscreen again,
// as a rotation does, gives it the whole screen.
void GameWindow::CheckFullscreen()
{
  if (!m_fullscreen_requested || !isExposed() || !screen() ||
      QGuiApplication::applicationState() != Qt::ApplicationActive)
  {
    return;
  }
  const QSize size = PhysicalSize();
  const QSize full = screen()->size() * devicePixelRatio();
  const bool covers = std::min(size.width(), size.height()) >= std::min(full.width(), full.height()) &&
                      std::max(size.width(), size.height()) >= std::max(full.width(), full.height());
  if (covers)
  {
    m_fullscreen_retries = 0;
    return;
  }
  if (m_fullscreen_retries >= 3)
    return;
  ++m_fullscreen_retries;
  Emulator::LogFromAnyThread(QStringLiteral("game window %1x%2 does not cover the screen (%3x%4): "
                                            "asking for fullscreen again (%5)")
                                 .arg(size.width())
                                 .arg(size.height())
                                 .arg(full.width())
                                 .arg(full.height())
                                 .arg(m_fullscreen_retries));
  setWindowStates(Qt::WindowNoState);
  showFullScreen();
}

void GameWindow::SetOverlay(TouchOverlay* overlay)
{
  m_overlay = overlay;
  if (m_overlay)
    m_overlay->SetWindowSize(QSizeF(RenderSize()));
}

void GameWindow::resizeEvent(QResizeEvent* event)
{
  QWindow::resizeEvent(event);
  UpdateBufferRotation();
  ApplyBufferTransform();
  ReportRenderSize();
  if (m_fullscreen_requested)
    m_fullscreen_check.start();
}

void GameWindow::ReportRenderSize()
{
  const QSize size = RenderSize();
  if (m_overlay)
    m_overlay->SetWindowSize(QSizeF(size));
  emit SizeChanged(size.width(), size.height(), static_cast<float>(devicePixelRatio()));
}

void GameWindow::SetContentOrientation(Qt::ScreenOrientation orientation)
{
  if (!m_orientation_hooked)
  {
    // The screen turning (auto-rotate) changes the transform Qt sets for the same orientation.
    m_orientation_hooked = true;
    const auto hook = [this](QScreen* new_screen) {
      if (!new_screen)
        return;
      // Only the transform here: the window's new size comes right after (resizeEvent), and a
      // size worked out from the old window flipped the video backend's surface size back and forth.
      connect(new_screen, &QScreen::orientationChanged, this, [this] {
        UpdateBufferRotation();
        ApplyBufferTransform();
      });
    };
    hook(screen());
    connect(this, &QWindow::screenChanged, this, hook);
  }
  m_content_orientation = orientation;
  if (UpdateBufferRotation())
    ReportRenderSize();
  ApplyBufferTransform();
}

void GameWindow::ApplyBufferTransform()
{
  // Set on the surface directly, not through reportContentOrientationChange(): Qt's Wayland plugin
  // works the transform out from wl_surface's preferred buffer transform, which phoc never sent, so
  // it kept treating the screen as portrait and kept 270 for Landscape in a landscape screen: the
  // picture was turned twice (docs/linux-mobile/stage4-game-window.md). Applied with the video
  // backend's next commit.
#if __has_include(<wayland-client-protocol.h>)
  if (!m_orientation_hooked || !handle())
    return;
  auto* surface = static_cast<wl_surface*>(
      QGuiApplication::platformNativeInterface()->nativeResourceForWindow("surface", this));
  if (!surface)
    return;
  wl_output_transform transform = WL_OUTPUT_TRANSFORM_NORMAL;
  if (m_buffer_rotation == 90)
    transform = WL_OUTPUT_TRANSFORM_90;
  else if (m_buffer_rotation == 180)
    transform = WL_OUTPUT_TRANSFORM_180;
  else if (m_buffer_rotation == 270)
    transform = WL_OUTPUT_TRANSFORM_270;
  wl_surface_set_buffer_transform(surface, transform);
#endif
}

bool GameWindow::UpdateBufferRotation()
{
  // As QtWayland's QWaylandWindow::updateBufferTransform: the content orientation against whether
  // the screen is portrait now.
  const bool portrait = screen() && screen()->orientation() == Qt::PortraitOrientation;
  int rotation = 0;
  switch (m_content_orientation)
  {
  case Qt::LandscapeOrientation:
    rotation = portrait ? 270 : 0;
    break;
  case Qt::InvertedLandscapeOrientation:
    rotation = portrait ? 90 : 180;
    break;
  case Qt::PortraitOrientation:
    rotation = portrait ? 0 : 90;
    break;
  case Qt::InvertedPortraitOrientation:
    rotation = portrait ? 180 : 270;
    break;
  default:
    rotation = 0;
    break;
  }
  if (rotation == m_buffer_rotation)
    return false;
  Emulator::LogFromAnyThread(QStringLiteral("game window: picture turned %1 -> %2 degrees (buffer transform)")
                                 .arg(m_buffer_rotation)
                                 .arg(rotation));
  m_buffer_rotation = rotation;
  return true;
}

QSize GameWindow::RenderSize() const
{
  const QSize size = PhysicalSize();
  return m_buffer_rotation == 90 || m_buffer_rotation == 270 ? size.transposed() : size;
}

QTransform GameWindow::TouchTransform() const
{
  // Window device pixels (w x h) to the picture's. With transform 270 the picture's top edge is at
  // the window's right (seen in stage 4's first report): picture (x, y) = (window y, w - window x).
  const qreal ratio = devicePixelRatio();
  const QSize window = PhysicalSize();
  const qreal w = window.width();
  const qreal h = window.height();
  // QTransform(m11, m12, m21, m22, dx, dy): x' = m11 x + m21 y + dx, y' = m12 x + m22 y + dy.
  switch (m_buffer_rotation)
  {
  case 270:
    return QTransform(0, -ratio, ratio, 0, 0, w);
  case 90:
    return QTransform(0, ratio, -ratio, 0, h, 0);
  case 180:
    return QTransform(-ratio, 0, 0, -ratio, w, h);
  default:
    return QTransform::fromScale(ratio, ratio);
  }
}
