// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "DolphinUT/PlatformIntegration.h"

// The platform of Linux phones with a mobile shell (PlatformIntegration.h; docs/linux-mobile/
// stage3-platform.md), through freedesktop interfaces on the session bus, so that it is not tied
// to one shell:
// - the display stays on through org.freedesktop.ScreenSaver.Inhibit (on Phosh gnome-session's
//   idle inhibitor, held while this process lives; KDE has the same interface);
// - rumble through feedbackd (org.sigxcpu.Feedback.Haptic.Vibrate), Phosh's and Plasma Mobile's
//   haptics daemon;
// - the session's lock from org.freedesktop.ScreenSaver's and org.gnome.ScreenSaver's
//   ActiveChanged;
// - a restart through a helper that waits for this process to end, then starts it again.
// Built for DOLPHIN_UT_PLATFORM=linux.
class FreedesktopIntegration final : public PlatformIntegration
{
  Q_OBJECT
  // The running instance's object on the session bus (ClaimInstance): Raise asks it to the front.
  Q_CLASSINFO("D-Bus Interface", "io.github.alphaliu01.DolphinMobile1")

public:
  explicit FreedesktopIntegration(QObject* parent = nullptr);
  ~FreedesktopIntegration() override;

  QString Name() const override { return QStringLiteral("linux"); }
  // Under Phosh (squeekboard, or Stevia: both serve sm.puri.OSK0), the app shows the on-screen
  // keyboard itself while a text field has the focus, and Qt's text input stays off (main.cpp).
  static bool ShowsKeyboardItself();
  void SetKeepDisplayOn(bool keep_on) override;
  void vibrate(int duration_ms) override;
  bool CanRestart() const override { return true; }
  bool restart(bool save) override;

public slots:
  Q_SCRIPTABLE void Raise(const QString& activation_token);

private slots:
  void OnScreenSaverActive(bool active);
  void UpdateKeyboard();

private:
  uint m_inhibit_cookie = 0;
  bool m_inhibited = false;
  bool m_locked = false;
  bool m_vibrate_failed = false;
  bool m_keyboard_shown = false;  // by UpdateKeyboard, through sm.puri.OSK0
  QObject* m_keyboard_window = nullptr;  // the focus window UpdateKeyboard last saw
};
