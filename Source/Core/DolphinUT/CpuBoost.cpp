// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DolphinUT/CpuBoost.h"

#include <algorithm>
#include <cerrno>
#include <cstdint>
#include <filesystem>
#include <set>
#include <string>
#include <thread>

#include <sched.h>
#include <sys/syscall.h>
#include <unistd.h>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QList>
#include <QVariant>

namespace CpuBoost
{
const Config::Info<int> UT_CPU_BOOST{{Config::System::Main, "UbuntuTouch", "CPUBoost"}, 1024};

namespace
{
// struct sched_attr (linux/sched/types.h) with the utilization clamps.
struct SchedAttr
{
  std::uint32_t size;
  std::uint32_t sched_policy;
  std::uint64_t sched_flags;
  std::int32_t sched_nice;
  std::uint32_t sched_priority;
  std::uint64_t sched_runtime;
  std::uint64_t sched_deadline;
  std::uint64_t sched_period;
  std::uint32_t sched_util_min;
  std::uint32_t sched_util_max;
};

constexpr std::uint64_t FLAG_KEEP_POLICY = 0x08;
constexpr std::uint64_t FLAG_KEEP_PARAMS = 0x10;
constexpr std::uint64_t FLAG_UTIL_CLAMP_MIN = 0x20;

constexpr char BOOST_SERVICE[] = "io.github.alphaliu01.utdeck.Boost1";
constexpr char BOOST_PATH[] = "/io/github/alphaliu01/utdeck/Boost1";

// The value last applied, and the threads that have it (directly or through the service).
int s_value = -1;
std::set<pid_t> s_done;
// The service failed for this value: not asked again until the value changes.
bool s_service_failed = false;
bool s_service_logged = false;

void AskService(int util_min, const QList<uint>& tids,
                const std::function<void(const QString&)>& log)
{
  QDBusMessage call = QDBusMessage::createMethodCall(
      QString::fromLatin1(BOOST_SERVICE), QString::fromLatin1(BOOST_PATH),
      QString::fromLatin1(BOOST_SERVICE), QStringLiteral("ClampThreads"));
  call << static_cast<uint>(util_min) << QVariant::fromValue(tids);
  auto* watcher =
      new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call, 10000));
  QObject::connect(
      watcher, &QDBusPendingCallWatcher::finished, watcher,
      [util_min, log](QDBusPendingCallWatcher* self) {
        const QDBusPendingReply<uint, uint> reply = *self;
        self->deleteLater();
        if (util_min != s_value)
          return;
        if (reply.isError())
        {
          if (!s_service_failed && log)
          {
            log(QStringLiteral("CPU boost: the kernel refuses it and %1 did not set it (%2)")
                    .arg(QString::fromLatin1(BOOST_SERVICE), reply.error().message()));
          }
          s_service_failed = true;
          s_done.clear();  // nothing was set through it
          return;
        }
        if (!s_service_logged && log)
        {
          log(QStringLiteral("CPU boost %1 set on %2 threads through %3 (%4 refused)")
                  .arg(util_min)
                  .arg(reply.argumentAt<0>())
                  .arg(QString::fromLatin1(BOOST_SERVICE))
                  .arg(reply.argumentAt<1>()));
          s_service_logged = true;
        }
      });
}
}  // namespace

bool Available()
{
  static const bool available = [] {
    int error = 0;
    std::thread probe([&error] {
      SchedAttr current{};
      if (syscall(SYS_sched_getattr, 0, &current, sizeof(current), 0) != 0)
      {
        error = errno;
        return;
      }
      SchedAttr attr{};
      attr.size = sizeof(attr);
      attr.sched_flags = FLAG_KEEP_POLICY | FLAG_KEEP_PARAMS | FLAG_UTIL_CLAMP_MIN;
      attr.sched_nice = current.sched_nice;
      attr.sched_priority = current.sched_priority;
      attr.sched_util_min = 0;
      attr.sched_util_max = 1024;
      if (syscall(SYS_sched_setattr, 0, &attr, 0) != 0)
        error = errno;
    });
    probe.join();
    // EOPNOTSUPP: built without CONFIG_UCLAMP_TASK. EINVAL: older than 5.3, no such flags.
    return error != EOPNOTSUPP && error != EINVAL && error != ENOSYS;
  }();
  return available;
}

Result Apply(int util_min, const std::function<void(const QString&)>& log)
{
  util_min = std::clamp(util_min, 0, 1024);
  if (util_min != s_value)
  {
    s_value = util_min;
    s_done.clear();
    s_service_failed = false;
    s_service_logged = false;
  }

  Result result;
  std::set<pid_t> alive;
  QList<uint> refused;
  std::error_code error;
  for (const auto& entry : std::filesystem::directory_iterator("/proc/self/task", error))
  {
    const pid_t tid = static_cast<pid_t>(std::stoi(entry.path().filename().string()));
    alive.insert(tid);
    if (s_done.contains(tid))
      continue;
    // The thread's own policy, nice and priority (see CpuBoost.h).
    SchedAttr current{};
    if (syscall(SYS_sched_getattr, tid, &current, sizeof(current), 0) != 0)
      continue;
    const bool background = current.sched_policy == SCHED_BATCH ||
                            current.sched_policy == SCHED_IDLE || current.sched_nice > 0;
    SchedAttr attr{};
    attr.size = sizeof(attr);
    attr.sched_flags = FLAG_KEEP_POLICY | FLAG_KEEP_PARAMS | FLAG_UTIL_CLAMP_MIN;
    attr.sched_nice = current.sched_nice;
    attr.sched_priority = current.sched_priority;
    attr.sched_util_min = background ? 0 : static_cast<std::uint32_t>(util_min);
    attr.sched_util_max = 1024;
    if (background)
    {
      ++result.background;
      s_done.insert(tid);  // tried once: a background thread is not handed to the service
      syscall(SYS_sched_setattr, tid, &attr, 0);
      continue;
    }
    if (syscall(SYS_sched_setattr, tid, &attr, 0) == 0)
    {
      ++result.direct;
      s_done.insert(tid);
    }
    else if (errno == EPERM && !s_service_failed)
    {
      refused.append(static_cast<uint>(tid));
      s_done.insert(tid);
    }
  }
  // Forget threads that have ended (their ids can be reused).
  std::erase_if(s_done, [&alive](pid_t tid) { return !alive.contains(tid); });

  if (!refused.isEmpty())
  {
    result.service = static_cast<int>(refused.size());
    AskService(util_min, refused, log);
  }
  return result;
}
}  // namespace CpuBoost
