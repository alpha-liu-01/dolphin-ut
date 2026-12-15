// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QString>

#include "DolphinUT/PlatformIntegration.h"

// Ubuntu Touch's platform (PlatformIntegration.h): keeping the display on (repowerd's
// com.canonical.Unity.Screen, which needs the keep-display-on AppArmor policy group in a click),
// vibration (hfd-service's com.lomiri.hfd.Vibrator; the phone has no Qt 6 haptics plugin), and
// restarting through Lomiri. Built for DOLPHIN_UT_PLATFORM=ubuntu-touch.
class LomiriIntegration final : public PlatformIntegration
{
  Q_OBJECT

public:
  explicit LomiriIntegration(QObject* parent = nullptr);
  ~LomiriIntegration() override;

  QString Name() const override { return QStringLiteral("ubuntu-touch"); }
  void SetKeepDisplayOn(bool keep_on) override;
  void vibrate(int duration_ms) override;
  // Lomiri turns the window to landscape when asked through the content orientation.
  void PreferLandscape(QWindow* window) override;
  bool StacksOverFullscreen() const override { return true; }
  bool OrientsGameWindow() const override { return true; }

  // A helper outside the app's own systemd unit (systemd-run --user) waits for this process to
  // end, then asks Lomiri to start the app (lomiri-app-launch APP_ID); Lomiri only starts a
  // single-instance app that is not running.
  bool CanRestart() const override;
  bool restart(bool save) override;

private:
  int m_display_on_cookie = -1;
};
