#!/bin/sh
# Cross-build Dolphin for Linux phones with a mobile shell (arm64 Debian 13: Droidian, Mobian) in
# the dolphin-linux-cross container (docs/linux-mobile/roadmap.md, stage 1). The Ubuntu Touch
# build stays ut/build.sh.
#
#   linux/build.sh                 configure (first time) and build into build-linux/dolphin
#   linux/build.sh --reconfigure   wipe the CMake cache first
#   linux/build.sh --package       also make build-linux/dolphin-linux-arm64.tar.gz (binaries + Sys)
#   linux/build.sh --release       the release build instead: build-linux/release, dolphin-ut only,
#                                  without its development aids (-DDOLPHIN_UT_DEV_TOOLS=OFF)
#   linux/build.sh --image         (re)build the container image first
#
# Extra CMake options can be passed in $DOLPHIN_CMAKE_ARGS.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
image=dolphin-linux-cross
build=build-linux/dolphin
reconfigure=0
package=0
release=0
target=

for arg in "$@"; do
  case "$arg" in
    --reconfigure) reconfigure=1 ;;
    --package) package=1 ;;
    --release) release=1 ;;
    --image) docker build -t "$image" "$root/linux/docker" ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

release_args=
if [ "$release" = 1 ]; then
  build=build-linux/release
  target=dolphin-ut
  release_args="-DDOLPHIN_UT_DEV_TOOLS=OFF -DENABLE_QT=OFF -DENABLE_NOGUI=OFF -DENABLE_CLI_TOOL=OFF"
fi

docker image inspect "$image" >/dev/null 2>&1 || docker build -t "$image" "$root/linux/docker"

[ "$reconfigure" = 1 ] && rm -rf "$root/$build/CMakeCache.txt" "$root/$build/CMakeFiles"

# As in ut/build.sh: the bundled curl needs the CA store's place when cross-compiling; Debian keeps
# it where Ubuntu does.
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$root:/src" -w /src "$image" sh -euc "
  if [ ! -f $build/CMakeCache.txt ]; then
    cmake -S . -B $build -G Ninja \
      -DCMAKE_TOOLCHAIN_FILE=/opt/aarch64-linux-gnu.cmake \
      -DCMAKE_BUILD_TYPE=Release \
      -DUSE_SYSTEM_LIBS=OFF \
      -DENABLE_QT=ON -DENABLE_NOGUI=ON -DENABLE_CLI_TOOL=ON \
      -DENABLE_TESTS=OFF -DENABLE_LLVM=OFF \
      -DENABLE_AUTOUPDATE=OFF -DENABLE_ANALYTICS=OFF -DUSE_DISCORD_PRESENCE=OFF \
      -DENCODE_FRAMEDUMPS=OFF \
      -DENABLE_UT_FRONTEND=ON -DDOLPHIN_UT_PLATFORM=linux \
      -DCURL_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt -DCURL_CA_PATH=/etc/ssl/certs \
      $release_args ${DOLPHIN_CMAKE_ARGS:-}
  fi
  ninja -C $build $target
"

if [ "$package" = 1 ]; then
  out="$root/build-linux/dolphin-linux-arm64"
  rm -rf "$out"
  mkdir -p "$out"
  for b in dolphin-ut dolphin-emu dolphin-emu-nogui dolphin-tool; do
    [ -f "$root/$build/Binaries/$b" ] && cp "$root/$build/Binaries/$b" "$out/"
  done
  cp -r "$root/Data/Sys" "$out/Sys"
  [ -d "$root/$build/Binaries/Languages" ] && cp -r "$root/$build/Binaries/Languages" "$out/Languages"
  tar -C "$root/build-linux" -czf "$root/build-linux/dolphin-linux-arm64.tar.gz" dolphin-linux-arm64
  ls -l "$root/build-linux/dolphin-linux-arm64.tar.gz"
fi
