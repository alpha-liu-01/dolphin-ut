// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

class QQmlApplicationEngine;

// The Lomiri.Components stand-in for Linux phones without Lomiri (docs/linux-mobile/roadmap.md,
// stage 2, decision 1). Debian and Droidian have no Qt 6 Lomiri toolkit, so the frontend's pages
// import a small module of the same name instead: the types and singletons they use, written on Qt
// Quick Controls (qml-compat/). This part is what QML cannot provide by itself: the "units" and
// "theme" context properties Lomiri's plugin sets, the SlotsLayout attached property, symbolic icons
// from the system's icon theme, and the "linux" file selector for the pages that differ (ImportPage
// and SharePage, which use content-hub on Ubuntu Touch). Only built for DOLPHIN_UT_PLATFORM=linux.
namespace LomiriCompat
{
// Before the engine loads anything.
void Install(QQmlApplicationEngine& engine);
}  // namespace LomiriCompat

// units.gu() and units.dp(): Lomiri's grid unit is 8 px at scale 1. Qt on Wayland already scales by
// the output's scale (3 on the Redmi Note 12 5G under Phosh), so here 1 grid unit is 8 logical px
// (DOLPHIN_GRID_UNIT_PX overrides it).
class LomiriCompatUnits : public QObject
{
  Q_OBJECT
  Q_PROPERTY(double gridUnit READ GridUnit CONSTANT)

public:
  explicit LomiriCompatUnits(QObject* parent = nullptr);

  double GridUnit() const { return m_grid_unit; }
  Q_INVOKABLE double gu(double value) const;
  Q_INVOKABLE double dp(double value) const;
  // Not Lomiri's: where an item inside a ListItemLayout asked to go (its SlotsLayout.position,
  // Trailing when it did not say), for the stand-in ListItemLayout.
  Q_INVOKABLE int compatSlotPosition(QObject* item) const;

private:
  double Round(double logical) const;

  double m_grid_unit = 8.0;
};

class LomiriCompatSlotsLayoutAttached : public QObject
{
  Q_OBJECT
  Q_PROPERTY(int position READ Position WRITE SetPosition NOTIFY positionChanged)

public:
  explicit LomiriCompatSlotsLayoutAttached(QObject* parent) : QObject(parent) {}

  int Position() const { return m_position; }
  void SetPosition(int position);

signals:
  void positionChanged();

private:
  int m_position = 2;  // Trailing, as Lomiri's default
};

// SlotsLayout.position: SlotsLayout.Leading / Trailing on the items inside a ListItemLayout.
class LomiriCompatSlotsLayout : public QObject
{
  Q_OBJECT
  QML_ATTACHED(LomiriCompatSlotsLayoutAttached)

public:
  enum Position
  {
    Leading,
    First,
    Trailing,
    Last
  };
  Q_ENUM(Position)

  static LomiriCompatSlotsLayoutAttached* qmlAttachedProperties(QObject* object)
  {
    return new LomiriCompatSlotsLayoutAttached(object);
  }
};
