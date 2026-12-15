// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DolphinUT/LomiriCompat.h"

#include <cmath>

#include <QColor>
#include <QDirIterator>
#include <QFont>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHash>
#include <QIcon>
#include <QImage>
#include <QPainter>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QStandardPaths>
#include <QSvgRenderer>
#include <QtQml/qqml.h>

#include "DolphinUT/Emulator.h"

namespace
{
// Lomiri's (Suru) icon names the pages use, and the freedesktop names Adwaita has for them.
const QHash<QString, QString>& IconAliases()
{
  static const QHash<QString, QString> aliases{
      {QStringLiteral("add"), QStringLiteral("list-add")},
      {QStringLiteral("back"), QStringLiteral("go-previous")},
      {QStringLiteral("next"), QStringLiteral("go-next")},
      {QStringLiteral("delete"), QStringLiteral("edit-delete")},
      {QStringLiteral("edit"), QStringLiteral("document-edit")},
      {QStringLiteral("import"), QStringLiteral("folder-download")},
      {QStringLiteral("info"), QStringLiteral("dialog-information")},
      {QStringLiteral("ok"), QStringLiteral("object-select")},
      {QStringLiteral("tick"), QStringLiteral("object-select")},
      {QStringLiteral("reload"), QStringLiteral("view-refresh")},
      {QStringLiteral("search"), QStringLiteral("system-search")},
      {QStringLiteral("settings"), QStringLiteral("preferences-system")},
      {QStringLiteral("home"), QStringLiteral("user-home")},
      {QStringLiteral("sdcard"), QStringLiteral("media-flash")},
      {QStringLiteral("save-to"), QStringLiteral("folder-download")},
      {QStringLiteral("empty"), QStringLiteral("text-x-generic")},
      {QStringLiteral("contextual-menu"), QStringLiteral("view-more")},
      {QStringLiteral("close"), QStringLiteral("window-close")},
  };
  return aliases;
}

// Symbolic icons of the system's icon theme, found by name once ("folder-symbolic.svg" →
// "folder"). The phone has no Qt SVG icon engine plugin, so QIcon::fromTheme cannot draw them;
// they are rendered here with QSvgRenderer.
class IconIndex
{
public:
  IconIndex()
  {
    QStringList themes;
    if (!QIcon::themeName().isEmpty())
      themes.append(QIcon::themeName());
    themes.append({QStringLiteral("Adwaita"), QStringLiteral("hicolor")});
    for (const QString& theme : themes)
    {
      for (const QString& data :
           QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation))
      {
        const QString root = data + QStringLiteral("/icons/") + theme;
        if (!QFileInfo(root).isDir())
          continue;
        QDirIterator it(root, {QStringLiteral("*.svg")}, QDir::Files,
                        QDirIterator::Subdirectories);
        while (it.hasNext())
        {
          const QString path = it.next();
          QString name = QFileInfo(path).completeBaseName();
          if (name.endsWith(QStringLiteral("-symbolic")))
            name.chop(9);
          // The first theme wins; within a theme, the symbolic variant.
          const auto existing = m_paths.constFind(name);
          const bool symbolic = path.contains(QStringLiteral("symbolic"));
          if (existing == m_paths.cend() ||
              (symbolic && existing->startsWith(root) &&
               !existing->contains(QStringLiteral("symbolic"))))
          {
            m_paths.insert(name, path);
          }
        }
      }
    }
  }

  QString Find(QString name) const
  {
    if (name.endsWith(QStringLiteral("-symbolic")))
      name.chop(9);
    if (const auto it = m_paths.find(name); it != m_paths.end())
      return *it;
    if (const auto alias = IconAliases().find(name); alias != IconAliases().end())
      return m_paths.value(*alias);
    return {};
  }

  qsizetype Size() const { return m_paths.size(); }

private:
  QHash<QString, QString> m_paths;
};

// image://lomiri-icon/<name>/<AARRGGBB>: the named icon, in one colour (symbolic icons are
// single-colour shapes; Lomiri tints its icons the same way).
class IconProvider : public QQuickImageProvider
{
public:
  IconProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}

  QImage requestImage(const QString& id, QSize* size, const QSize& requested) override
  {
    const qsizetype slash = id.lastIndexOf(QLatin1Char('/'));
    const QString name = slash < 0 ? id : id.left(slash);
    const QColor color(slash < 0 ? QStringLiteral("#808080") : QLatin1Char('#') + id.mid(slash + 1));
    const int width = requested.width() > 0 ? requested.width() : 48;
    const int height = requested.height() > 0 ? requested.height() : width;
    QImage image(width, height, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    if (size)
      *size = image.size();

    static const IconIndex index;
    const QString path = index.Find(name);
    if (path.isEmpty())
    {
      Emulator::LogFromAnyThread(QStringLiteral("lomiri-compat: no icon \"%1\"").arg(name));
      return image;
    }
    QSvgRenderer svg(path);
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing);
    // Keep the icon's aspect, centred.
    QSizeF shape = svg.defaultSize();
    shape.scale(width, height, Qt::KeepAspectRatio);
    svg.render(&painter, QRectF((width - shape.width()) / 2, (height - shape.height()) / 2,
                                shape.width(), shape.height()));
    painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
    painter.fillRect(image.rect(), color);
    return image;
  }
};
}  // namespace

LomiriCompatUnits::LomiriCompatUnits(QObject* parent) : QObject(parent)
{
  bool ok = false;
  const double from_environment = qEnvironmentVariable("DOLPHIN_GRID_UNIT_PX").toDouble(&ok);
  if (ok && from_environment >= 4.0)
    m_grid_unit = from_environment;
}

double LomiriCompatUnits::Round(double logical) const
{
  // Whole device pixels, as Lomiri's units are.
  const double ratio = qApp ? qApp->devicePixelRatio() : 1.0;
  return std::round(logical * ratio) / ratio;
}

double LomiriCompatUnits::gu(double value) const
{
  return Round(value * m_grid_unit);
}

double LomiriCompatUnits::dp(double value) const
{
  return Round(value * m_grid_unit / 8.0);
}

int LomiriCompatUnits::compatSlotPosition(QObject* item) const
{
  auto* attached = qobject_cast<LomiriCompatSlotsLayoutAttached*>(
      qmlAttachedPropertiesObject<LomiriCompatSlotsLayout>(item, false));
  return attached ? attached->Position() : LomiriCompatSlotsLayout::Trailing;
}

void LomiriCompatSlotsLayoutAttached::SetPosition(int position)
{
  if (position == m_position)
    return;
  m_position = position;
  emit positionChanged();
}

namespace LomiriCompat
{
void Install(QQmlApplicationEngine& engine)
{
  // The module's QML files (qml-compat/, bundled under :/lomiri-compat by CMake). Development:
  // DOLPHIN_LOMIRI_COMPAT_DIR loads them from a folder instead, to try changes without a build.
  QString root = QStringLiteral("qrc:/lomiri-compat");
#ifdef DOLPHIN_UT_DEV_TOOLS
  if (const QString dir = qEnvironmentVariable("DOLPHIN_LOMIRI_COMPAT_DIR"); !dir.isEmpty())
    root = QUrl::fromLocalFile(dir).toString();
#endif
  engine.addImportPath(root);
  qmlRegisterUncreatableType<LomiriCompatSlotsLayout>(
      "Lomiri.Components", 1, 3, "SlotsLayout", QStringLiteral("SlotsLayout is attached only"));

  // Pages that differ on this platform (qml/+linux/).
  engine.setExtraFileSelectors({QStringLiteral("linux")});

  auto* units = new LomiriCompatUnits(&engine);
  engine.rootContext()->setContextProperty(QStringLiteral("units"), units);

  QQmlComponent theme_component(&engine, QUrl(root + QStringLiteral("/Lomiri/Components/Theme.qml")));
  QObject* theme = theme_component.create(engine.rootContext());
  if (!theme)
  {
    Emulator::LogFromAnyThread(
        QStringLiteral("lomiri-compat: no theme: %1").arg(theme_component.errorString()));
  }
  else
  {
    theme->setParent(&engine);
    engine.rootContext()->setContextProperty(QStringLiteral("theme"), theme);
  }

  engine.addImageProvider(QStringLiteral("lomiri-icon"), new IconProvider);
  // The pages ask for Ubuntu's fonts by name (the App Log and cheat codes for "Ubuntu Mono"); here
  // they are the system's monospace font.
  QFont::insertSubstitution(QStringLiteral("Ubuntu Mono"), QStringLiteral("monospace"));
  Emulator::LogFromAnyThread(QStringLiteral("lomiri-compat: %1, grid unit %2 px, scale %3")
                                 .arg(root)
                                 .arg(units->GridUnit())
                                 .arg(qApp->devicePixelRatio()));
}
}  // namespace LomiriCompat
