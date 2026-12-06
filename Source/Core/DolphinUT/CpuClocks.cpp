// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DolphinUT/CpuClocks.h"

#include <algorithm>
#include <cstdint>
#include <fstream>
#include <optional>
#include <string>
#include <vector>

#include <unistd.h>

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDBusVariant>
#include <QList>
#include <QStringList>
#include <QVariant>

namespace
{
// One (device, kHz) pair of HoldProfile's a(su).
struct Ceiling
{
  QString device;
  uint khz = 0;
};
}  // namespace

Q_DECLARE_METATYPE(Ceiling)

namespace
{
QDBusArgument& operator<<(QDBusArgument& argument, const Ceiling& ceiling)
{
  argument.beginStructure();
  argument << ceiling.device << ceiling.khz;
  argument.endStructure();
  return argument;
}

const QDBusArgument& operator>>(const QDBusArgument& argument, Ceiling& ceiling)
{
  argument.beginStructure();
  argument >> ceiling.device >> ceiling.khz;
  argument.endStructure();
  return argument;
}
}  // namespace

namespace CpuClocks
{
const Config::Info<int> UT_CPU_CLOCKS{{Config::System::Main, "UbuntuTouch", "CPUClocks"}, 0};
const Config::Info<int> UT_CPU_CLOCKS_CUSTOM{
    {Config::System::Main, "UbuntuTouch", "CPUClocksCustom"}, 60};

namespace
{
constexpr char SERVICE[] = "io.github.alphaliu01.utdeck.Performance1";
constexpr char PATH[] = "/io/github/alphaliu01/utdeck/Performance1";
constexpr int CALL_TIMEOUT_MS = 10000;

struct Policy
{
  QString name;            // "policy7"
  std::vector<uint> khz;   // the service's table, lowest first
  int capacity = 0;        // the kernel's cpu_capacity of its first CPU
};

std::optional<bool> s_available;
std::optional<std::vector<Policy>> s_policies;  // read once, at the first hold
bool s_unsupported = false;                     // no Tables: not asked again
int s_want = 0;          // the share asked for
int s_held_percent = 0;  // the share of the hold in force
uint s_hold_id = 0;      // 0: none
bool s_busy = false;     // a call in flight
std::function<void(const QString&)> s_log;

void Log(const QString& line)
{
  if (s_log)
    s_log(line);
}

void RegisterTypes()
{
  static const bool registered = [] {
    qDBusRegisterMetaType<Ceiling>();
    qDBusRegisterMetaType<QList<Ceiling>>();
    return true;
  }();
  (void)registered;
}

QDBusMessage Call(const QString& method)
{
  return QDBusMessage::createMethodCall(QString::fromLatin1(SERVICE), QString::fromLatin1(PATH),
                                        QString::fromLatin1(SERVICE), method);
}

int ReadInt(const std::string& path, int fallback)
{
  std::ifstream file(path);
  int value = fallback;
  if (!(file >> value))
    return fallback;
  return value;
}

// cpu_capacity of the first CPU of /sys/devices/system/cpu/cpufreq/<policy>.
int Capacity(const QString& policy)
{
  std::ifstream related("/sys/devices/system/cpu/cpufreq/" + policy.toStdString() +
                        "/related_cpus");
  int cpu = -1;
  if (!(related >> cpu) || cpu < 0)
    return 0;
  return ReadInt("/sys/devices/system/cpu/cpu" + std::to_string(cpu) + "/cpu_capacity", 0);
}

std::vector<Policy> ParseTables(const QVariant& value)
{
  std::vector<Policy> policies;
  const QDBusArgument argument = value.value<QDBusVariant>().variant().value<QDBusArgument>();
  argument.beginArray();
  while (!argument.atEnd())
  {
    Policy policy;
    QList<uint> clocks;
    argument.beginStructure();
    argument >> policy.name >> clocks;
    argument.endStructure();
    if (!policy.name.startsWith(QStringLiteral("policy")) || clocks.isEmpty())
      continue;  // the GPU keeps its own governor
    policy.khz.assign(clocks.begin(), clocks.end());
    std::sort(policy.khz.begin(), policy.khz.end());
    policy.capacity = Capacity(policy.name);
    policies.push_back(std::move(policy));
  }
  argument.endArray();
  return policies;
}

// The ceilings by role (see CpuClocks.h). The service rounds each down to an entry of its table.
QList<Ceiling> CeilingsFor(int percent, std::vector<Policy> policies)
{
  // Largest first: by the kernel's capacity, or by the top clock where it is not readable.
  std::sort(policies.begin(), policies.end(), [](const Policy& a, const Policy& b) {
    if (a.capacity != b.capacity)
      return a.capacity > b.capacity;
    return a.khz.back() > b.khz.back();
  });
  QList<Ceiling> ceilings;
  if (policies.empty())
    return ceilings;
  const auto share = [](const Policy& policy, double fraction) {
    return static_cast<uint>(static_cast<double>(policy.khz.back()) * fraction);
  };
  const uint big = share(policies.front(), percent / 100.0);
  for (size_t i = 0; i < policies.size(); ++i)
  {
    uint khz;
    if (i == 0)
      khz = big;
    else if (i == policies.size() - 1)
      khz = share(policies[i], percent / 200.0);  // the smallest cores: half the share
    else if (i == 1)
      khz = std::min(big, policies[i].khz.back());  // the next largest: the same clock
    else
      khz = share(policies[i], percent * 37.0 / 6000.0);  // in between: 37/60 of the share
    ceilings.append({policies[i].name, khz});
  }
  return ceilings;
}

void Update();

void Finished()
{
  s_busy = false;
  Update();
}

void Release()
{
  if (s_hold_id == 0)
    return;
  QDBusMessage call = Call(QStringLiteral("Release"));
  call << s_hold_id;
  QDBusConnection::systemBus().asyncCall(call, CALL_TIMEOUT_MS);
  Log(QStringLiteral("CPU clocks: full speed again (hold %1 released)").arg(s_hold_id));
  s_hold_id = 0;
  s_held_percent = 0;
}

void Hold(int percent)
{
  const QList<Ceiling> ceilings = CeilingsFor(percent, *s_policies);
  if (ceilings.isEmpty())
  {
    Log(QStringLiteral("CPU clocks: the service lists no CPU clocks"));
    s_unsupported = true;
    return;
  }
  QDBusMessage call = Call(QStringLiteral("HoldProfile"));
  // Level 0: the port's own thermal rules.
  call << 0u << QVariant::fromValue(ceilings) << static_cast<uint>(getpid());
  s_busy = true;
  auto* watcher =
      new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call, CALL_TIMEOUT_MS));
  QObject::connect(watcher, &QDBusPendingCallWatcher::finished, watcher,
                   [percent](QDBusPendingCallWatcher* self) {
                     self->deleteLater();
                     const QDBusMessage reply = self->reply();
                     if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().size() < 2)
                     {
                       Log(QStringLiteral("CPU clocks: not set (%1)").arg(reply.errorMessage()));
                       s_unsupported = true;
                       Finished();
                       return;
                     }
                     s_hold_id = reply.arguments().at(0).toUInt();
                     s_held_percent = percent;
                     const auto set =
                         qdbus_cast<QList<Ceiling>>(reply.arguments().at(1).value<QDBusArgument>());
                     QStringList parts;
                     for (const Ceiling& ceiling : set)
                       parts.append(QStringLiteral("%1 %2").arg(ceiling.device).arg(ceiling.khz));
                     Log(QStringLiteral("CPU clocks %1 %: ceilings (kHz) %2 (hold %3)")
                             .arg(percent)
                             .arg(parts.join(QStringLiteral(", ")))
                             .arg(s_hold_id));
                     Finished();
                   });
}

void Update()
{
  if (s_busy)
    return;
  if (s_hold_id != 0 && s_held_percent != s_want)
    Release();
  if (s_want == 0 || s_hold_id != 0 || s_unsupported)
    return;

  if (s_policies)
  {
    Hold(s_want);
    return;
  }
  // The clock tables first (version 2 of the service).
  QDBusMessage call = QDBusMessage::createMethodCall(
      QString::fromLatin1(SERVICE), QString::fromLatin1(PATH),
      QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
  call << QString::fromLatin1(SERVICE) << QStringLiteral("Tables");
  s_busy = true;
  auto* watcher =
      new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call, CALL_TIMEOUT_MS));
  QObject::connect(watcher, &QDBusPendingCallWatcher::finished, watcher,
                   [](QDBusPendingCallWatcher* self) {
                     self->deleteLater();
                     const QDBusMessage reply = self->reply();
                     if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
                     {
                       Log(QStringLiteral("CPU clocks: the phone's performance service has no "
                                          "clock ceilings (%1)")
                               .arg(reply.errorMessage()));
                       s_unsupported = true;
                     }
                     else
                     {
                       s_policies = ParseTables(reply.arguments().at(0));
                     }
                     Finished();
                   });
}
}  // namespace

bool Available()
{
  if (!s_available)
  {
    const QDBusReply<QStringList> names =
        QDBusConnection::systemBus().interface()->activatableServiceNames();
    s_available = names.isValid() && names.value().contains(QString::fromLatin1(SERVICE));
  }
  return *s_available;
}

int Percent()
{
  const int clocks = Config::Get(UT_CPU_CLOCKS);
  if (clocks <= 0)
    return 0;
  const int percent = clocks == 1 ? Config::Get(UT_CPU_CLOCKS_CUSTOM) : clocks;
  return std::clamp(percent, 20, 100);
}

void Apply(int percent, const std::function<void(const QString&)>& log)
{
  s_log = log;
  if (percent == s_want)
    return;
  s_want = percent;
  if (percent > 0 && !Available())
  {
    s_want = 0;
    return;
  }
  RegisterTypes();
  Update();
}
}  // namespace CpuClocks
