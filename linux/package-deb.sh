#!/bin/sh
# Stage 8 of docs/linux-mobile/roadmap.md: the .deb for Linux phones (arm64 Debian 13: Droidian,
# Mobian), from linux/build.sh's release build, in the dolphin-linux-cross container.
#
#   linux/package-deb.sh              release build, then build-linux/dolphin-mobile_<version>_arm64.deb
#   linux/package-deb.sh --no-build   package the release build as it is
#
# The built-in Turnip comes from build-ut/turnip (ut/mesa/build-turnip.sh), as in the click.
# Maintainer: $DEBFULLNAME <$DEBEMAIL> if set, otherwise git's user.name and user.email.
#
# Layout:
#   /usr/bin/dolphin-mobile -> ../lib/dolphin-mobile/dolphin-mobile
#   /usr/lib/dolphin-mobile/   the program, Sys (-> /usr/share/dolphin-mobile/Sys: Dolphin takes
#                              Sys/ beside the program first), lib/turnip/ (GpuDrivers.cpp)
#   /usr/share/applications, icons/hicolor, metainfo: under the app id
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
image=dolphin-linux-cross
app_id=io.github.alphaliu01.dolphin-mobile
build=build-linux/release
turnip=build-ut/turnip

build_first=1
for arg in "$@"; do
  case "$arg" in
    --no-build) build_first=0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

[ "$build_first" = 1 ] && "$root/linux/build.sh" --release

[ -f "$root/$build/Binaries/dolphin-ut" ] || { echo "no release build: run linux/build.sh --release" >&2; exit 1; }
[ -f "$root/$turnip/libvulkan_freedreno.so" ] || { echo "no built-in Turnip in $turnip: run ut/mesa/build-turnip.sh" >&2; exit 1; }

# Dolphin's version (git describe, as in the About page): 2609-289 -> 2609.289, a dirty tree +dirty.
desc=$(sed -n 's/^#define SCM_DESC_STR "\(.*\)"$/\1/p' "$root/$build/Source/Core/Common/scmrev.h")
version=$(printf '%s' "$desc" | sed 's/-dirty$/+dirty/; s/-/./g')
[ -n "$version" ] || { echo "no version in $build/Source/Core/Common/scmrev.h" >&2; exit 1; }

name=${DEBFULLNAME:-$(git -C "$root" config user.name || true)}
email=${DEBEMAIL:-$(git -C "$root" config user.email || true)}
[ -n "$name" ] && [ -n "$email" ] || { echo "set DEBFULLNAME and DEBEMAIL (or git's user.name and user.email)" >&2; exit 1; }

deb="build-linux/dolphin-mobile_${version}_arm64.deb"

docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$root:/src" -w /src \
  -e VERSION="$version" -e MAINTAINER="$name <$email>" -e APP_ID="$app_id" -e BUILD="$build" \
  -e TURNIP="$turnip" -e DEB="$deb" "$image" sh -euc '
  stage=build-linux/deb
  rm -rf $stage
  lib=$stage/root/usr/lib/dolphin-mobile
  share=$stage/root/usr/share
  doc=$share/doc/dolphin-mobile
  mkdir -p $lib/lib/turnip $stage/root/usr/bin $share/dolphin-mobile $share/applications \
           $share/icons/hicolor/scalable/apps $share/metainfo $doc $stage/root/DEBIAN

  # The program, without its symbols (31 MB to about 20).
  aarch64-linux-gnu-strip --strip-unneeded --remove-section=.comment --remove-section=.note \
    -o $lib/dolphin-mobile $BUILD/Binaries/dolphin-ut
  ln -s ../lib/dolphin-mobile/dolphin-mobile $stage/root/usr/bin/dolphin-mobile
  cp -r Data/Sys $share/dolphin-mobile/Sys
  ln -s ../../share/dolphin-mobile/Sys $lib/Sys

  # The built-in Turnip and its loader, with their licenses (as ut/click/build-click.sh).
  for f in libvulkan_freedreno.so libvulkan.so.1 icd.json meta.json BUILD-INFO; do
    cp $TURNIP/$f $lib/lib/turnip/
  done
  cp -r $TURNIP/licenses $lib/lib/turnip/licenses

  cp linux/data/$APP_ID.desktop $share/applications/
  cp Data/dolphin-emu.svg $share/icons/hicolor/scalable/apps/$APP_ID.svg
  cp linux/data/$APP_ID.metainfo.xml $share/metainfo/
  cp linux/debian/copyright COPYING $doc/
  cp -r LICENSES $doc/LICENSES

  # Plain permissions whatever the checkout has: directories and programs 755, the rest 644.
  find $stage/root -type d -exec chmod 755 {} +
  find $stage/root -type f -exec chmod 644 {} +
  chmod 755 $lib/dolphin-mobile $lib/lib/turnip/*.so*

  # The libraries the program and the driver link to, as Debian package dependencies.
  mkdir -p $stage/shlibs/debian
  printf "Source: dolphin-mobile\n\nPackage: dolphin-mobile\nArchitecture: arm64\n" > $stage/shlibs/debian/control
  shlibs=$(cd $stage/shlibs && dpkg-architecture -a arm64 -c dpkg-shlibdeps -O \
             ../root/usr/lib/dolphin-mobile/dolphin-mobile \
             ../root/usr/lib/dolphin-mobile/lib/turnip/libvulkan_freedreno.so 2>/dev/null |
           sed -n "s/^shlibs:Depends=//p")
  [ -n "$shlibs" ] || { echo "dpkg-shlibdeps found nothing" >&2; exit 1; }

  size=$(du -sk --exclude=DEBIAN $stage/root | cut -f1)
  sed -e "s|@VERSION@|$VERSION|" -e "s|@MAINTAINER@|$MAINTAINER|" -e "s|@INSTALLED_SIZE@|$size|" \
      -e "s|@SHLIBS@|$shlibs|" linux/debian/control.in > $stage/root/DEBIAN/control
  chmod 644 $stage/root/DEBIAN/control

  dpkg-deb --root-owner-group -Zxz --build $stage/root $DEB >/dev/null
  echo "Depends: $(sed -n "s/^Depends: //p" $stage/root/DEBIAN/control | head -c 400)…"
'
ls -l "$root/$deb"
