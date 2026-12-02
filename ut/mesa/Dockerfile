# Cross-build environment for the built-in Linux Turnip (Mesa's Vulkan driver for Adreno, glibc,
# KGSL), stage 7 (docs/ut-port/stage7-release.md). The same setup as UTDeck's tools/mesa-build, where
# this driver comes from, limited to what a Turnip-only build needs.
#
# Host: amd64 Ubuntu 24.04. Target: arm64, from the archives the phone uses: Ubuntu noble
# (ports.ubuntu.com) plus repo.ubports.com 24.04-2.x pinned at 2000, as ut/docker.
#
# Build:  docker build -t dolphin-ut-mesa ut/mesa   (ut/mesa/build-turnip.sh does it when missing)

FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8

# amd64 from archive.ubuntu.com, arm64 from ports.ubuntu.com.
RUN sed -i 's/^Types: deb$/Types: deb\nArchitectures: amd64/' /etc/apt/sources.list.d/ubuntu.sources \
 && printf '%s\n' \
      'Types: deb' 'Architectures: arm64' 'URIs: http://ports.ubuntu.com/ubuntu-ports/' \
      'Suites: noble noble-updates noble-security' 'Components: main universe restricted multiverse' \
      'Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg' \
      > /etc/apt/sources.list.d/ubuntu-ports.sources \
 && dpkg --add-architecture arm64

# UBports 24.04-2.x, as on the phone.
COPY ubports.gpg /etc/apt/trusted.gpg.d/ubports.gpg
RUN echo 'deb [arch=amd64,arm64] http://repo.ubports.com/ 24.04-2.x main' > /etc/apt/sources.list.d/ubports.list \
 && printf '%s\n' 'Package: *' 'Pin: release o=UBports,a=24.04-2.x' 'Pin-Priority: 2000' \
      > /etc/apt/preferences.d/ubports.pref

# Host tools. meson from pip: Mesa 26.3 needs 1.4 or later, noble has 1.3.2. glslang-tools: Mesa
# compiles some of its shaders with glslangValidator. build-essential: Mesa builds a few helper
# programs for the build machine.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates git ninja-build pkgconf file python3 python3-pip python3-venv \
      python3-mako python3-yaml python3-ply python3-packaging \
      bison flex glslang-tools build-essential crossbuild-essential-arm64 \
      libwayland-bin wayland-protocols \
 && rm -rf /var/lib/apt/lists/* \
 && python3 -m venv --system-site-packages /opt/meson \
 && /opt/meson/bin/pip install --no-cache-dir 'meson==1.6.1'
ENV PATH=/opt/meson/bin:$PATH

# wayland-protocols 1.50: Mesa 26.3 asks for 1.49 or later, UBports has 1.45. XML protocol files
# only, used while building: nothing of it reaches the phone. The checksum is the one published with
# the release.
RUN python3 -c "import urllib.request; urllib.request.urlretrieve('https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/1.50/downloads/wayland-protocols-1.50.tar.xz', '/tmp/wp.tar.xz')" \
 && echo '4460c20cfcf68b994a5ee206ed15fc19ad312f16c96075186e83b0e3f4aa48a5  /tmp/wp.tar.xz' | sha256sum -c - \
 && python3 -c "import tarfile; tarfile.open('/tmp/wp.tar.xz').extractall('/tmp', filter='data')" \
 && meson setup /tmp/wp-build /tmp/wayland-protocols-1.50 --prefix=/opt/wayland-protocols-1.50 -Dtests=false > /dev/null \
 && meson install -C /tmp/wp-build > /dev/null \
 && rm -rf /tmp/wp.tar.xz /tmp/wp-build /tmp/wayland-protocols-1.50

# Target libraries (arm64): what a Turnip-only build links (all present on the phone, 24.04-1.x and
# 2.x alike).
RUN apt-get update && apt-get install -y --no-install-recommends \
      libwayland-dev:arm64 libdrm-dev:arm64 libexpat1-dev:arm64 zlib1g-dev:arm64 \
      libzstd-dev:arm64 libelf-dev:arm64 \
 && rm -rf /var/lib/apt/lists/*
