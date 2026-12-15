# Ubuntu Touch frontend: a touch-first QML UI modeled on the Android app (docs/ut-port/stage3-roadmap.md).

find_package(Qt6 6.2 REQUIRED COMPONENTS Core Gui Quick DBus)
if(Qt6_VERSION VERSION_GREATER_EQUAL 6.10.0)
  find_package(Qt6 REQUIRED COMPONENTS GuiPrivate)
endif()

add_executable(dolphin-ut
  main.cpp
  Host.cpp
  Controllers.cpp
  CpuBoost.cpp
  CpuBoost.h
  CpuClocks.cpp
  CpuClocks.h
  Controllers.h
  Emulator.cpp
  Emulator.h
  GameList.cpp
  GameList.h
  GameWindow.cpp
  GameWindow.h
  HotkeyScheduler.cpp
  HotkeyScheduler.h
  PlatformIntegration.cpp
  PlatformIntegration.h
  OverlayLayout.cpp
  SettingsModel.cpp
  SettingsModel.h
  SettingsTable.inc
  PortDefaults.cpp
  PortDefaults.h
  Storage.cpp
  Storage.h
  GpuDrivers.cpp
  GpuDrivers.h
  VulkanDriver.cpp
  WiiSystem.cpp
  WiiSystem.h
  Cheats.cpp
  Cheats.h
  Riivolution.cpp
  Riivolution.h
  DiscConverter.cpp
  DiscConverter.h
  UserData.cpp
  UserData.h
  PhoneSensors.cpp
  PhoneSensors.h
  Achievements.cpp
  Achievements.h
  Figures.cpp
  Figures.h
  VulkanDriver.h
  OverlayLayout.h
  OverlayDefaults.inc
  TouchOverlay.cpp
  TouchOverlay.h
)

# The touch overlay drives the same InputOverrider the Android overlay uses. InputCommon only builds
# it for Android, so build it here instead of changing InputCommon.
target_sources(dolphin-ut PRIVATE
  ${PROJECT_SOURCE_DIR}/Source/Core/InputCommon/ControllerInterface/Touch/InputOverrider.cpp
)

set_target_properties(dolphin-ut PROPERTIES AUTOMOC ON)

# Stage 7: development aids (test command-line options, environment hooks, periodic speed logging,
# the App Log page's switches). On for development builds; the click is built with them off
# (ut/build.sh --release, ut/click/build-click.sh).
option(DOLPHIN_UT_DEV_TOOLS "Build dolphin-ut's development and test aids" ON)
if(DOLPHIN_UT_DEV_TOOLS)
  target_compile_definitions(dolphin-ut PRIVATE DOLPHIN_UT_DEV_TOOLS)
endif()

# The platform the frontend is built for (docs/linux-mobile/roadmap.md, stage 1): "ubuntu-touch"
# (Lomiri, the click) or "linux" (other Linux phones with a mobile shell, such as Phosh on Droidian
# or Mobian). Only the platform layer and the QML toolkit differ; the pages and the emulator are
# shared.
set(DOLPHIN_UT_PLATFORM "ubuntu-touch" CACHE STRING "Platform of the dolphin-ut frontend: ubuntu-touch or linux")
set_property(CACHE DOLPHIN_UT_PLATFORM PROPERTY STRINGS ubuntu-touch linux)
# The platform's PlatformIntegration (stage 3).
if(DOLPHIN_UT_PLATFORM STREQUAL "ubuntu-touch")
  target_compile_definitions(dolphin-ut PRIVATE DOLPHIN_UT_PLATFORM_UBUNTU_TOUCH)
  target_sources(dolphin-ut PRIVATE LomiriIntegration.cpp LomiriIntegration.h)
elseif(DOLPHIN_UT_PLATFORM STREQUAL "linux")
  target_compile_definitions(dolphin-ut PRIVATE DOLPHIN_UT_PLATFORM_LINUX)
  target_sources(dolphin-ut PRIVATE FreedesktopIntegration.cpp FreedesktopIntegration.h)
  # The GPU Driver page asks the system's Vulkan driver its name (GpuDrivers::GetSystemDriver).
  target_include_directories(dolphin-ut PRIVATE ${PROJECT_SOURCE_DIR}/Externals/Vulkan-Headers/include)
else()
  message(FATAL_ERROR "DOLPHIN_UT_PLATFORM must be ubuntu-touch or linux, not '${DOLPHIN_UT_PLATFORM}'")
endif()
message(STATUS "dolphin-ut frontend platform: ${DOLPHIN_UT_PLATFORM}")

# Linux phones without Lomiri (stage 2): the Lomiri.Components stand-in (LomiriCompat.h; its QML in
# qml-compat/, found under qrc:/lomiri-compat) and the pages that differ there (qml/+linux/, picked
# by the "linux" file selector).
if(DOLPHIN_UT_PLATFORM STREQUAL "linux")
  find_package(Qt6 REQUIRED COMPONENTS Svg)
  target_sources(dolphin-ut PRIVATE LomiriCompat.cpp LomiriCompat.h)
  target_link_libraries(dolphin-ut PRIVATE Qt6::Svg)
  file(GLOB_RECURSE DOLPHIN_UT_LOMIRI_COMPAT CONFIGURE_DEPENDS
       RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_SOURCE_DIR}/qml-compat/*")
  qt_add_resources(dolphin-ut "lomiri_compat"
    PREFIX "/lomiri-compat"
    BASE qml-compat
    FILES ${DOLPHIN_UT_LOMIRI_COMPAT}
  )
  qt_add_resources(dolphin-ut "linux_pages"
    PREFIX "/qt/qml/DolphinUT/qml"
    BASE qml
    FILES qml/+linux/ImportPage.qml qml/+linux/SharePage.qml
  )
endif()

# QTP0001: put the module under qrc:/qt/qml/, which is on the QML import path, so
# QQmlApplicationEngine::loadFromModule("DolphinUT", "Main") finds it.
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)
# The Android app's overlay graphics (drawable-xxhdpi, this phone's density), bundled as Qt resources
# under :/overlay/ (stage 3.3).
file(GLOB DOLPHIN_UT_OVERLAY_IMAGES
     "${PROJECT_SOURCE_DIR}/Source/Android/app/src/main/res/drawable-xxhdpi/gcpad_*.png"
     "${PROJECT_SOURCE_DIR}/Source/Android/app/src/main/res/drawable-xxhdpi/gcwii_*.png"
     "${PROJECT_SOURCE_DIR}/Source/Android/app/src/main/res/drawable-xxhdpi/wiimote_*.png"
     "${PROJECT_SOURCE_DIR}/Source/Android/app/src/main/res/drawable-xxhdpi/nunchuk_*.png"
     "${PROJECT_SOURCE_DIR}/Source/Android/app/src/main/res/drawable-xxhdpi/classic_*.png")
qt_add_resources(dolphin-ut "overlay_images"
  PREFIX "/overlay"
  BASE "${PROJECT_SOURCE_DIR}/Source/Android/app/src/main/res/drawable-xxhdpi"
  FILES ${DOLPHIN_UT_OVERLAY_IMAGES}
)

# The settings menus generated from the Android app (ut/tools/gen-settings.py), under :/settings/.
qt_add_resources(dolphin-ut "settings_menus"
  PREFIX "/settings"
  FILES settings.json
)

qt_add_qml_module(dolphin-ut
  URI DolphinUT
  VERSION 1.0
  QML_FILES
    qml/Main.qml
    qml/LibraryPage.qml
    qml/GameCard.qml
    qml/GameDetailsPage.qml
    qml/GameFoldersPage.qml
    qml/FolderPickerPage.qml
    qml/DeveloperPage.qml
    qml/ControllersPage.qml
    qml/GameCubePortPage.qml
    qml/WiimotePage.qml
    qml/MappingPage.qml
    qml/SettingsPage.qml
    qml/ImportPage.qml
    qml/UserDataPage.qml
    qml/GpuDriversPage.qml
    qml/HotkeysPage.qml
    qml/WiiSystemPage.qml
    qml/CheatsPage.qml
    qml/RiivolutionPage.qml
    qml/ConvertPage.qml
    qml/SharePage.qml
    qml/FiguresPage.qml
)

target_include_directories(dolphin-ut PRIVATE ${Qt6Gui_PRIVATE_INCLUDE_DIRS})

target_link_libraries(dolphin-ut
PRIVATE
  core
  uicommon
  cpp-optparse
  inputcommon
  videocommon
  imgui
  Qt6::Quick
  Qt6::DBus
  MINIZIP::minizip-ng
)
if(TARGET Qt6::GuiPrivate)
  target_link_libraries(dolphin-ut PRIVATE Qt6::GuiPrivate)
endif()
