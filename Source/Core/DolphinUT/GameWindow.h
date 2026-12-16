// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QElapsedTimer>
#include <QTransform>
#include <QTimer>
#include <QWindow>

class TouchOverlay;

// The window the game is rendered into: a plain top-level QWindow, so that the game has its own
// Wayland surface (no subsurface, docs/ut-port/stage2-wayland.md). Qt never draws into it; the
// video backend presents to its wl_surface. Touches go to the overlay.
class GameWindow : public QWindow
{
  Q_OBJECT

public:
  GameWindow();

  void SetOverlay(TouchOverlay* overlay);

  // Another window of the app was fullscreen over this one (the library: settings over the game).
  // phoc keeps one fullscreen window per output and, once that one is unmapped, none: this window
  // keeps its fullscreen state but is no longer fitted to the screen when it turns. Ask for
  // fullscreen again, as the window that already is (GameWindow.cpp).
  void RefreshFullscreen();


  // The window's size in device pixels, from the platform window. Computing it as logical size
  // times the device pixel ratio is off by a pixel or two with a fractional QT_SCALE_FACTOR.
  QSize PhysicalSize() const;
  // The size in device pixels of any window (the game window's or the library's).
  static QSize PhysicalSizeOf(const QWindow* window);

  // The game's orientation where the shell does not turn the window itself (Linux phones; stage 4,
  // decision 2 of docs/linux-mobile/roadmap.md): Landscape, InvertedLandscape, Portrait, or
  // PrimaryOrientation to follow the screen. Against the screen's current orientation it becomes
  // wl_surface's buffer transform (set directly, ApplyBufferTransform); the game is then rendered at
  // the turned size (RenderSize) and touches are turned to match (TouchTransform). Not used under
  // Lomiri, which turns the window (PlatformIntegration::OrientsGameWindow).
  void SetContentOrientation(Qt::ScreenOrientation orientation);
  // The size the game is rendered at, in device pixels: the window's, turned by 90 or 270 degrees
  // when its buffer is.
  QSize RenderSize() const;
  // From a touch point (window-relative, logical pixels) to the rendered picture's device pixels.
  QTransform TouchTransform() const;

signals:
  // In physical pixels.
  void SizeChanged(int width, int height, float scale);
  void CloseRequested();
  // Escape or Back, as the Android app's Back: a short press opens the in-game menu (3.4), a long
  // press stops the game.
  void MenuRequested();
  void StopRequested();

protected:
  bool event(QEvent* event) override;
  void keyPressEvent(QKeyEvent* event) override;
  void keyReleaseEvent(QKeyEvent* event) override;
  void resizeEvent(QResizeEvent* event) override;
  void exposeEvent(QExposeEvent* event) override;

private:
  // Lomiri sometimes leaves the fullscreen window at the size without its top panel (stage 5):
  // after an app switch, and at the first start of an app it manages. Ask again if so.
  void CheckFullscreen();
  void RefreshFullscreenNow();
  // Works out m_buffer_rotation again (the screen turned, or the window resized); true if it changed.
  bool UpdateBufferRotation();
  // Sets m_buffer_rotation as the surface's buffer transform (SetContentOrientation only).
  void ApplyBufferTransform();
  // The window's size changed, or how it is rendered: tell the overlay and the emulator.
  void ReportRenderSize();

  TouchOverlay* m_overlay = nullptr;
  QElapsedTimer m_back_pressed;
  bool m_fullscreen_requested = false;
  // SetContentOrientation: what was asked, and the buffer transform Qt sets for it (0, 90, 180, 270).
  Qt::ScreenOrientation m_content_orientation = Qt::PrimaryOrientation;
  int m_buffer_rotation = 0;
  bool m_orientation_hooked = false;
  QTimer m_fullscreen_check;
  int m_fullscreen_retries = 0;
};
