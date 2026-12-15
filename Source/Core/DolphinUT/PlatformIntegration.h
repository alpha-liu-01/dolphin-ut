// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QString>

class QWindow;

// What the frontend needs from the phone's shell and session, behind one interface
// (docs/linux-mobile/roadmap.md, stage 3): keeping the display on during a game, the phone's
// vibrator for rumble, restarting the app, the app's identity and folders, the UI scale, and the
// session's lock. One implementation is built, chosen by DOLPHIN_UT_PLATFORM: LomiriIntegration
// (Ubuntu Touch) or FreedesktopIntegration (Phosh, Plasma Mobile and other Linux shells). These are
// host services, not changes to the emulated console.
class PlatformIntegration : public QObject
{
  Q_OBJECT
  // Stage 6.8: whether restart() can start the app again.
  Q_PROPERTY(bool canRestart READ CanRestart CONSTANT)
  // "ubuntu-touch" or "linux", for the pages' platform-specific text.
  Q_PROPERTY(QString name READ Name CONSTANT)

public:
  // The platform's implementation.
  static PlatformIntegration* Create(QObject* parent = nullptr);

  // The app's name for its folders and settings (~/.local/share/<name>, ~/.config/<name>/): the
  // click's package on Ubuntu Touch ("" when started outside Lomiri, from a terminal).
  static QString AppName();
  // The app's ID as the shell knows it (the Wayland app_id and the .desktop file's name; the click's
  // APP_ID on Ubuntu Touch), or "".
  static QString AppId();
  // A scale for Dolphin's own on-screen UI (statistics, messages) on top of Qt's device pixel ratio
  // (1 where Qt's ratio is already right).
  static float UiScale();
  // Stage 4: whether this process may run with the default user folder. Lomiri runs one instance of
  // an app. Elsewhere a second Dolphin started beside a running one hung on the shared user folder;
  // so the first claims the app ID on the session bus, and a second asks it to come to the front
  // (with its XDG activation token) and returns false: main() then ends.
  static bool ClaimInstance();

  virtual QString Name() const = 0;

  // While a game runs. Failures are reported through message().
  virtual void SetKeepDisplayOn(bool keep_on) = 0;
  // Asynchronous; failures are reported through message().
  Q_INVOKABLE virtual void vibrate(int duration_ms) = 0;

  // Stage 6.8: close the app and start it again (a new GPU driver, imported user data). save false
  // ends at once without saving (after Import User Data).
  virtual bool CanRestart() const = 0;
  Q_INVOKABLE virtual bool restart(bool save) = 0;

  // For the game window: on Ubuntu Touch, ask Lomiri for landscape. Elsewhere the window follows the
  // shell's rotation: Qt's Wayland plugin turns a content orientation into wl_surface's buffer
  // transform, and phoc then drew the game turned by 90 degrees in a portrait output
  // (docs/linux-mobile/stage4-game-window.md). Both log the screen and its orientation.
  virtual void PreferLandscape(QWindow* window);

  // Whether the shell shows the app's other windows over its fullscreen game window. Lomiri does;
  // phoc shows only an output's fullscreen window, so the library (settings over the game) was
  // focused but hidden behind it, and the game looked frozen (docs/linux-mobile/
  // stage4-game-window.md). Where it does not, the library is shown fullscreen itself while it is
  // over the game: the newest fullscreen window is the one shown.
  virtual bool StacksOverFullscreen() const { return false; }
  // Whether the shell turns the game window to landscape itself (Lomiri, through PreferLandscape).
  // Elsewhere the game's orientation setting turns the picture (GameWindow::SetContentOrientation).
  virtual bool OrientsGameWindow() const { return false; }

signals:
  void message(const QString& text);
  // The session was locked (the screen turned off) or unlocked; the emulator pauses while locked.
  void sessionLockedChanged(bool locked);
  // A second start asked this one to come to the front (stage 4); the token is for xdg-activation.
  void raiseRequested(const QString& activation_token);

protected:
  explicit PlatformIntegration(QObject* parent) : QObject(parent) {}
  void LogScreen(QWindow* window);
};
