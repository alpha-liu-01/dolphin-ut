# Cross-build environment for Dolphin on Linux phones with a mobile shell (arm64), stage 1 of
# docs/linux-mobile/roadmap.md.
#
# Host: amd64 Debian 13 (trixie). Target: arm64 Debian 13 multiarch, the base of Droidian and
# Mobian. Droidian ships the same Qt 6.8.2 packages and headers as Debian; it only replaces the
# Qt Gui library with a GLES build (libqt6gui6-gles, which provides libqt6gui6), so building
# against Debian's packages is building against Droidian's (docs/linux-mobile/stage0-probe.md).
#
# Build:  docker build -t dolphin-linux-cross linux/docker
# Use:    linux/build.sh (mounts the source tree at /src)

FROM debian:trixie

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8

RUN dpkg --add-architecture arm64

# Host tools. qt6-base-dev(-tools) and qt6-declarative-dev(-tools) for amd64 provide moc, rcc, uic,
# qmlcachegen and the Qt6*Tools CMake packages that a cross build finds through QT_HOST_PATH; they
# must be the same Qt version as the target.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates git cmake ninja-build pkgconf python3 file qemu-user \
      crossbuild-essential-arm64 \
      gettext libwayland-bin wayland-protocols \
      qt6-base-dev qt6-base-dev-tools \
      qt6-declarative-dev qt6-declarative-dev-tools \
 && rm -rf /var/lib/apt/lists/*

# Target libraries (arm64). As in ut/docker, everything else comes from Dolphin's Externals
# (USE_SYSTEM_LIBS=OFF), so the binary needs only what a Phosh image already has.
RUN apt-get update && apt-get install -y --no-install-recommends \
      qt6-base-dev:arm64 qt6-base-private-dev:arm64 qt6-svg-dev:arm64 \
      qt6-declarative-dev:arm64 \
      libegl-dev:arm64 libgl-dev:arm64 libgles-dev:arm64 \
      libx11-dev:arm64 libxi-dev:arm64 libxrandr-dev:arm64 \
      libwayland-dev:arm64 libxkbcommon-dev:arm64 \
      libevdev-dev:arm64 libudev-dev:arm64 libsystemd-dev:arm64 \
      libpulse-dev:arm64 libasound2-dev:arm64 libbluetooth-dev:arm64 \
 && rm -rf /var/lib/apt/lists/*

# Stage 8 (linux/package-deb.sh): dpkg-shlibdeps for the .deb's library dependencies. A layer of
# its own, so adding it kept the layers above.
RUN apt-get update && apt-get install -y --no-install-recommends dpkg-dev \
 && rm -rf /var/lib/apt/lists/*

COPY aarch64-linux-gnu.cmake /opt/aarch64-linux-gnu.cmake
WORKDIR /src
