// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DolphinUT/FreedesktopIntegration.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusReply>
#include <QGuiApplication>
#include <QInputMethodQueryEvent>
#include <QTimer>
#include <QList>
#include <QProcess>
#include <QStandardPaths>
#include <QVariant>
#include <QWindow>

namespace
{
// The app's ID: the Wayland app_id and the name of its .desktop file (decision 4 of
// docs/linux-mobile/roadmap.md). Under the port author's own name, as the click's
// (dolphin-ut.alphaliu01): it is not an official Dolphin build.
constexpr char APP_ID[] = "io.github.alphaliu01.dolphin-mobile";
// Its folders: ~/.local/share/dolphin-mobile, ~/.config/dolphin-mobile (decision 3: not desktop
// Dolphin's, whose defaults differ).
constexpr char APP_NAME[] = "dolphin-mobile";

constexpr char SCREENSAVER_SERVICE[] = "org.freedesktop.ScreenSaver";
constexpr char SCREENSAVER_PATH[] = "/org/freedesktop/ScreenSaver";
constexpr char GNOME_SCREENSAVER_SERVICE[] = "org.gnome.ScreenSaver";
constexpr char GNOME_SCREENSAVER_PATH[] = "/org/gnome/ScreenSaver";
constexpr char FEEDBACK_SERVICE[] = "org.sigxcpu.Feedback";
constexpr char FEEDBACK_PATH[] = "/org/sigxcpu/Feedback";
constexpr char FEEDBACK_HAPTIC[] = "org.sigxcpu.Feedback.Haptic";

// One step of feedbackd's vibration pattern, a(du): (amplitude 0-1, milliseconds).
struct VibraStep
{
  double amplitude = 1.0;
  uint duration_ms = 0;
};
}  // namespace

Q_DECLARE_METATYPE(VibraStep)

namespace
{
QDBusArgument& operator<<(QDBusArgument& argument, const VibraStep& step)
{
  argument.beginStructure();
  argument << step.amplitude << step.duration_ms;
  argument.endStructure();
  return argument;
}

const QDBusArgument& operator>>(const QDBusArgument& argument, VibraStep& step)
{
  argument.beginStructure();
  argument >> step.amplitude >> step.duration_ms;
  argument.endStructure();
  return argument;
}
}  // namespace

PlatformIntegration* PlatformIntegration::Create(QObject* parent)
{
  return new FreedesktopIntegration(parent);
}

QString PlatformIntegration::AppId()
{
  return QString::fromLatin1(APP_ID);
}

QString PlatformIntegration::AppName()
{
  return QString::fromLatin1(APP_NAME);
}

bool FreedesktopIntegration::ShowsKeyboardItself()
{
  return qEnvironmentVariable("XDG_CURRENT_DESKTOP").contains(QStringLiteral("Phosh"),
                                                              Qt::CaseInsensitive);
}

bool PlatformIntegration::ClaimInstance()
{
  QDBusConnection bus = QDBusConnection::sessionBus();
  if (!bus.isConnected() || bus.registerService(AppId()))
    return true;
  // Another Dolphin has the default user folder: bring it to the front instead.
  QDBusMessage call = QDBusMessage::createMethodCall(AppId(), QStringLiteral("/"),
                                                     QStringLiteral("io.github.alphaliu01.DolphinMobile1"),
                                                     QStringLiteral("Raise"));
  call << qEnvironmentVariable("XDG_ACTIVATION_TOKEN");
  const QDBusMessage reply = bus.call(call, QDBus::Block, 3000);
  std::printf("[dolphin-ut] another Dolphin is running: asked it to the front (%s)\n",
              reply.type() == QDBusMessage::ErrorMessage ? qPrintable(reply.errorMessage()) : "ok");
  std::fflush(stdout);
  return false;
}

float PlatformIntegration::UiScale()
{
  // Qt's device pixel ratio is the output's scale here (3 on the Redmi Note 12 5G under Phosh).
  return 1.0f;
}

FreedesktopIntegration::FreedesktopIntegration(QObject* parent) : PlatformIntegration(parent)
{
  qDBusRegisterMetaType<VibraStep>();
  qDBusRegisterMetaType<QList<VibraStep>>();

  QDBusConnection session = QDBusConnection::sessionBus();
  // The on-screen keyboard follows the focus (ShowsKeyboardItself). Queued: the focus settles first.
  if (ShowsKeyboardItself())
  {
    connect(qGuiApp, &QGuiApplication::focusObjectChanged, this,
            [this] { QTimer::singleShot(0, this, &FreedesktopIntegration::UpdateKeyboard); });
  }
  // For a second start (ClaimInstance): Raise.
  session.registerObject(QStringLiteral("/"), this, QDBusConnection::ExportScriptableSlots);
  // Both: Phosh serves the GNOME one (and gnome-settings-daemon the freedesktop one); KDE the
  // freedesktop one. OnScreenSaverActive ignores repeats.
  session.connect(QString::fromLatin1(SCREENSAVER_SERVICE), QString::fromLatin1(SCREENSAVER_PATH),
                  QString::fromLatin1(SCREENSAVER_SERVICE), QStringLiteral("ActiveChanged"), this,
                  SLOT(OnScreenSaverActive(bool)));
  session.connect(QString::fromLatin1(GNOME_SCREENSAVER_SERVICE),
                  QString::fromLatin1(GNOME_SCREENSAVER_PATH),
                  QString::fromLatin1(GNOME_SCREENSAVER_SERVICE), QStringLiteral("ActiveChanged"),
                  this, SLOT(OnScreenSaverActive(bool)));
}

FreedesktopIntegration::~FreedesktopIntegration()
{
  SetKeepDisplayOn(false);
}

void FreedesktopIntegration::SetKeepDisplayOn(bool keep_on)
{
  if (keep_on == m_inhibited)
    return;
  QDBusMessage call = QDBusMessage::createMethodCall(
      QString::fromLatin1(SCREENSAVER_SERVICE), QString::fromLatin1(SCREENSAVER_PATH),
      QString::fromLatin1(SCREENSAVER_SERVICE),
      keep_on ? QStringLiteral("Inhibit") : QStringLiteral("UnInhibit"));
  if (keep_on)
    call << AppId() << QStringLiteral("Playing a game");
  else
    call << m_inhibit_cookie;
  // Short and needed before the game's first frame: a blocking call, as Lomiri's.
  const QDBusMessage reply = QDBusConnection::sessionBus().call(call, QDBus::Block, 3000);
  if (reply.type() == QDBusMessage::ErrorMessage)
  {
    emit message(QStringLiteral("keep display on (%1): %2")
                     .arg(keep_on ? QStringLiteral("inhibit") : QStringLiteral("release"),
                          reply.errorMessage()));
    if (!keep_on)
      m_inhibited = false;
    return;
  }
  m_inhibited = keep_on;
  if (keep_on)
  {
    m_inhibit_cookie = reply.arguments().value(0).toUInt();
    emit message(QStringLiteral("keep display on: inhibit cookie %1").arg(m_inhibit_cookie));
  }
  else
  {
    emit message(QStringLiteral("keep display on: released (cookie %1)").arg(m_inhibit_cookie));
    m_inhibit_cookie = 0;
  }
}

void FreedesktopIntegration::vibrate(int duration_ms)
{
  if (duration_ms <= 0)
    return;
  QDBusMessage call = QDBusMessage::createMethodCall(
      QString::fromLatin1(FEEDBACK_SERVICE), QString::fromLatin1(FEEDBACK_PATH),
      QString::fromLatin1(FEEDBACK_HAPTIC), QStringLiteral("Vibrate"));
  call << AppId()
       << QVariant::fromValue(QList<VibraStep>{{1.0, static_cast<uint>(duration_ms)}});
  auto* watcher =
      new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 2000), this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
          [this, duration_ms](QDBusPendingCallWatcher* finished) {
            const QDBusPendingReply<bool> reply = *finished;
            finished->deleteLater();
            // Rumble calls this every 60 ms: report the first failure and the first success only.
            if (reply.isError() || !reply.value())
            {
              if (!m_vibrate_failed)
              {
                emit message(QStringLiteral("vibrate failed: %1")
                                 .arg(reply.isError() ? reply.error().message() :
                                                        QStringLiteral("feedbackd refused")));
              }
              m_vibrate_failed = true;
            }
            else if (m_vibrate_failed || duration_ms == 60)
            {
              m_vibrate_failed = false;
              emit message(QStringLiteral("vibrate(%1 ms): ok").arg(duration_ms));
            }
          });
}

bool FreedesktopIntegration::restart(bool save)
{
  const QString pid = QString::number(QCoreApplication::applicationPid());
  const QString program = QCoreApplication::applicationFilePath();
  QStringList arguments = QCoreApplication::arguments().mid(1);
  // The test aid that asked for this restart would ask again.
  if (const qsizetype at = arguments.indexOf(QStringLiteral("--test-restart-after")); at >= 0)
    arguments.remove(at, std::min<qsizetype>(2, arguments.size() - at));
  // Waits up to 30 s for this process to end, then starts it again with the same arguments. In a
  // unit of its own where systemd runs the session, so that it outlives the app's own scope.
  const QString script =
      QStringLiteral("i=0; while kill -0 %1 2>/dev/null && [ $i -lt 150 ]; do sleep 0.2; i=$((i+1)); done; "
                     "exec \"$0\" \"$@\"")
          .arg(pid);
  QStringList helper{QStringLiteral("/bin/sh"), QStringLiteral("-c"), script, program};
  helper.append(arguments);
  bool started;
  if (!QStandardPaths::findExecutable(QStringLiteral("systemd-run")).isEmpty())
  {
    helper.prepend(QStringLiteral("--quiet"));
    helper.prepend(QStringLiteral("--collect"));
    helper.prepend(QStringLiteral("--user"));
    started = QProcess::startDetached(QStringLiteral("systemd-run"), helper);
  }
  else
  {
    const QString shell = helper.takeFirst();
    started = QProcess::startDetached(shell, helper);
  }
  emit message(QStringLiteral("restart: helper %1").arg(started ? "started" : "failed"));
  if (!started)
    return false;
  if (save)
    QCoreApplication::quit();
  else
    std::_Exit(0);
  return true;
}

void FreedesktopIntegration::Raise(const QString& activation_token)
{
  emit message(QStringLiteral("started again: coming to the front%1")
                   .arg(activation_token.isEmpty() ? QStringLiteral(" (no activation token)") : QString()));
  emit raiseRequested(activation_token);
}

void FreedesktopIntegration::UpdateKeyboard()
{
  // Whether the focused item takes text, as Qt's input methods ask it (a Qt Quick text field that is
  // not read-only answers yes).
  bool wanted = false;
  if (QObject* const focus = QGuiApplication::focusObject())
  {
    QInputMethodQueryEvent query(Qt::ImEnabled);
    QCoreApplication::sendEvent(focus, &query);
    wanted = query.value(Qt::ImEnabled).toBool();
  }
  // A window that gets the focus back (the library shown over the game) restores the focus to the
  // text field it had: that is no reason for a keyboard. Shown only when the focus moves to a text
  // field within the same window; hidden whenever it leaves one.
  QObject* const window = QGuiApplication::focusWindow();
  const bool same_window = window == m_keyboard_window;
  m_keyboard_window = window;
  if (wanted && !same_window)
    return;
  // Only a keyboard this shows is hidden again: one the user opened from Phosh stays.
  if (wanted == m_keyboard_shown)
    return;
  m_keyboard_shown = wanted;
  QDBusMessage call = QDBusMessage::createMethodCall(
      QStringLiteral("sm.puri.OSK0"), QStringLiteral("/sm/puri/OSK0"), QStringLiteral("sm.puri.OSK0"),
      QStringLiteral("SetVisible"));
  call << wanted;
  QDBusConnection::sessionBus().asyncCall(call, 2000);
}

void FreedesktopIntegration::OnScreenSaverActive(bool active)
{
  if (active == m_locked)
    return;
  m_locked = active;
  emit message(QStringLiteral("session %1").arg(active ? "locked" : "unlocked"));
  emit sessionLockedChanged(active);
}
