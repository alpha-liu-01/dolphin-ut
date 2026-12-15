// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QString>
#include <QVariant>

// Custom Vulkan drivers (stage 4, docs/ut-port/stage4-adreno.md), as the Android app's
// Graphics → GPU Driver: driver packages in the AdrenoTools format (a zip with meta.json and the
// driver library, e.g. Mesa Turnip from K11MCH1/AdrenoToolsDrivers) are installed into
// <user folder>/GpuDrivers/<name-vVersion>/, and one is chosen for Vulkan.
//
// The driver is loaded by libhybris, which starts with the app (VulkanDriver.h): the choice
// applies from the next start. It is kept in Dolphin.ini, [UbuntuTouch] GpuDriver (the folder
// name; empty: the phone's own driver). Dolphin's DriverLibName setting is the Android app's
// (libadrenotools) and stays unused here.
//
// Stage 7: the clicks also ship a Linux (glibc) build of Mesa Turnip in lib/turnip (ut/mesa), id
// "@turnip", listed first on phones with an Adreno GPU. It does not go through libhybris: Dolphin
// opens the Khronos loader shipped next to it (LIBVULKAN_PATH, VulkanLoader.cpp), which loads only
// that driver (VK_DRIVER_FILES). Also from the next start, as the environment is set before Qt.
// With it, Dolphin's Vulkan queues can ask for a low GPU priority (DOLPHIN_VULKAN_QUEUE_PRIORITY,
// VulkanContext.cpp), so Lomiri's drawing goes first: [UbuntuTouch] GpuLowPriority, off by
// default, also from the next start.
class GpuDrivers : public QObject
{
  Q_OBJECT
  // [{id, name, version, driverVersion, vendor, author, description, builtin}]: the built-in
  // Turnip first (if usable here), then the installed packages by name.
  Q_PROPERTY(QVariantList drivers READ GetDrivers NOTIFY changed)
  // The chosen driver's id, or "" for the system driver.
  Q_PROPERTY(QString selected READ GetSelected NOTIFY changed)
  // The driver this run uses: its id, a folder (DOLPHIN_UT_GPU_DRIVER), or "" for the system's.
  Q_PROPERTY(QString active READ GetActive CONSTANT)
  // Why the chosen driver is not in use, if it is not.
  Q_PROPERTY(QString activeError READ GetActiveError CONSTANT)
  Q_PROPERTY(QString folder READ GetFolder CONSTANT)
  // The low GPU priority setting (built-in Turnip only), and whether this run uses it.
  Q_PROPERTY(bool lowPriority READ GetLowPriority NOTIFY changed)
  Q_PROPERTY(bool lowPriorityActive READ GetLowPriorityActive CONSTANT)
  // Stage 5 (docs/linux-mobile/stage5-gpu.md): whether driver packages (Android builds, loaded through
  // libhybris by ut/vkdriver) can be used here. Only on Ubuntu Touch: Droidian's libhybris has no
  // Vulkan.
  Q_PROPERTY(bool packagesSupported READ PackagesSupported CONSTANT)
  // The system's Vulkan driver as Vulkan names it ("Turnip Adreno (TM) 619, Mesa 26.3.1"), "" if the
  // system has none, or "?" if it cannot be asked in this run (another driver is in use). Linux
  // builds only; Ubuntu Touch's is the phone's Qualcomm driver through libhybris.
  Q_PROPERTY(QString systemDriver READ GetSystemDriver CONSTANT)

public:
  // In main(), after the user folder is set and before QGuiApplication (libhybris starts with
  // Qt's EGL). DOLPHIN_UT_GPU_DRIVER (a folder, for tests; development builds only) overrides the setting. Returns a line
  // for the log, or "" when the system driver is used as chosen.
  static std::string ApplyAtStart();
  // Stage 6.8: whether a file is a driver package (a zip with meta.json), for files that come from
  // other apps (content-hub). From any thread.
  static bool IsDriverPackage(const QString& path);

  explicit GpuDrivers(QObject* parent = nullptr);

  QVariantList GetDrivers() const;
  QString GetSelected() const;
  QString GetActive() const;
  QString GetActiveError() const;
  QString GetFolder() const;
  bool GetLowPriority() const;
  bool GetLowPriorityActive() const;
  bool PackagesSupported() const;
  QString GetSystemDriver() const;

  // Installs the package at PATH: {ok, id, name, error}. A package with the same name and version
  // replaces the installed one.
  Q_INVOKABLE QVariantMap install(const QString& path);
  // Chooses ID ("" for the system driver) for the next start.
  Q_INVOKABLE void select(const QString& id);
  // The low GPU priority for the next start (used only with the built-in Turnip).
  Q_INVOKABLE void setLowPriority(bool low_priority);
  // Removes the installed driver ID (and chooses the system driver if it was chosen). The built-in
  // Turnip cannot be removed.
  Q_INVOKABLE bool remove(const QString& id);

signals:
  void changed();
};
