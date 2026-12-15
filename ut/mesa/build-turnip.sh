#!/bin/sh
# Builds the built-in Linux Turnip that the clicks ship (stage 7, docs/ut-port/stage7-release.md,
# "The built-in Linux Turnip"): Mesa's Vulkan driver for Adreno GPUs, for glibc and Qualcomm's KGSL
# kernel driver, with the Khronos Vulkan loader that loads it.
#
#   sh ut/mesa/build-turnip.sh      -> build-ut/turnip/ (ut/click/build-click.sh copies it to lib/turnip/)
#
# Source: Mesa's tag mesa-26.3.1 (commit checked below) with ut/mesa/patches/*.patch, which come
# from UTDeck's tools/mesa-build/patches-26.3 (the ones for the Vulkan driver and its Wayland
# presentation):
#   0000  Droidian's patch (panxiao81): present through libhybris' android_wlegl gralloc buffers, as
#         Lomiri offers no linux-dmabuf. Without it Mesa cannot show a frame on Lomiri.
#   0001  Vulkan's queue priority passed to KGSL (an app may ask to be below the compositor).
#   0002  One KGSL submission per command buffer (KGSL's 2 s limit applies per submission).
#   0005  Only the RGBA byte order on android_wlegl (BGRA would be blended by Lomiri).
#   0007  GPU timestamps for calibrated timestamps on KGSL.
#   0012  Draw straight into the android_wlegl gralloc buffers instead of copying into them (UTDeck's
#         optimization A, docs/linux-mobile/stage5-gpu.md); UTDECK_WLEGL_DIRECT=0 keeps the copy.
#   0018  Those buffers as tall as the driver's layout needs (heights not a multiple of 4).
# Meson options as UTDeck's build: Vulkan only, KGSL only, Wayland only, no driconf (xmlconfig).
#
# The loader is Ubuntu noble's libvulkan1 (pinned version and checksum below), the same as UTDeck's
# runtime. It is not the phone's libvulkan.so.1: on 24.04-2.x that is libhybris' (Android's loader),
# and Dolphin opens this one by its path only when the built-in Turnip is chosen.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
image=dolphin-ut-mesa
mesa_url=https://gitlab.freedesktop.org/mesa/mesa.git
mesa_tag=mesa-26.3.1
mesa_commit=fec8830e9c94b1d67f3d8469467d5529fb2978cd
loader_version=1.3.275.0-1build1
loader_url=http://ports.ubuntu.com/ubuntu-ports/pool/main/v/vulkan-loader/libvulkan1_${loader_version}_arm64.deb
loader_sha256=9459488a53ead304d00587c874f9b31d56d59c9aeae5c46b6f78801a89d53e63
src=$root/build-ut/mesa-src
work=$root/build-ut/turnip-build
out=$root/build-ut/turnip

# The pinned source, clean, with the patches.
[ -d "$src/.git" ] || git init -q "$src"
if ! git -C "$src" rev-parse -q --verify "refs/tags/$mesa_tag^{commit}" >/dev/null; then
  git -C "$src" fetch --depth 1 --no-tags "$mesa_url" "refs/tags/$mesa_tag:refs/tags/$mesa_tag"
fi
git -C "$src" checkout -q --force --detach "$mesa_tag"
git -C "$src" clean -fdq
[ "$(git -C "$src" rev-parse HEAD)" = "$mesa_commit" ] || {
  echo "$mesa_tag is not commit $mesa_commit" >&2; exit 1; }
patches=$(ls "$root"/ut/mesa/patches/*.patch)
for p in $patches; do git -C "$src" apply "$p"; done

docker image inspect "$image" >/dev/null 2>&1 || docker build -t "$image" "$root/ut/mesa"
mkdir -p "$work"
rm -rf "$out" && mkdir -p "$out/licenses/mesa" "$out/licenses/vulkan-loader"
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$src":/mesa:ro -v "$work":/work -v "$out":/out -v "$root/ut/mesa":/cfg:ro "$image" sh -euc "
  meson setup /work/build /mesa --cross-file /cfg/cross-aarch64.ini --wipe --wrap-mode=nofallback \
      --buildtype release -Db_ndebug=true \
      -Dvulkan-drivers=freedreno -Dfreedreno-kmds=kgsl -Dgallium-drivers= \
      -Dplatforms=wayland -Dopengl=false -Dgbm=disabled -Dglx=disabled -Degl=disabled \
      -Dllvm=disabled -Dvulkan-layers= -Dtools= -Dvideo-codecs= -Dxmlconfig=disabled \
      > /work/meson-setup.log 2>&1 || { tail -40 /work/meson-setup.log; exit 1; }
  ninja -C /work/build src/freedreno/vulkan/libvulkan_freedreno.so \
      src/freedreno/vulkan/freedreno_icd.aarch64.json > /work/ninja.log 2>&1 \
      || { tail -40 /work/ninja.log; exit 1; }
  aarch64-linux-gnu-strip -o /out/libvulkan_freedreno.so /work/build/src/freedreno/vulkan/libvulkan_freedreno.so
  # The manifest, with the library next to it (a relative path is relative to the manifest).
  python3 -c '
import json, sys
icd = json.load(open(sys.argv[1]))
icd[\"ICD\"][\"library_path\"] = \"./libvulkan_freedreno.so\"
json.dump(icd, open(sys.argv[2], \"w\"), indent=4)
' /work/build/src/freedreno/vulkan/freedreno_icd.aarch64.json /out/icd.json
  # The Khronos loader. ports.ubuntu.com refuses Python's own User-Agent (403), so a plain one.
  python3 -c '
import sys, urllib.request
request = urllib.request.Request(sys.argv[1], headers={\"User-Agent\": \"dolphin-ut-build\"})
open(sys.argv[2], \"wb\").write(urllib.request.urlopen(request).read())
' '$loader_url' /work/libvulkan1.deb
  echo '$loader_sha256  /work/libvulkan1.deb' | sha256sum -c - >/dev/null
  rm -rf /work/loader && dpkg-deb -x /work/libvulkan1.deb /work/loader
  cp -L /work/loader/usr/lib/aarch64-linux-gnu/libvulkan.so.1 /out/libvulkan.so.1
  cp /work/loader/usr/share/doc/libvulkan1/copyright /out/licenses/vulkan-loader/copyright
  cp /mesa/docs/license.rst /out/licenses/mesa/license.rst
"

version=$(cat "$src/VERSION")
api=$(sed -n 's/.*"api_version": *"\([^"]*\)".*/\1/p' "$out/icd.json")
# What the GPU Driver page shows (GpuDrivers.cpp reads it as it reads a package's meta.json).
cat > "$out/meta.json" <<EOF
{
    "name": "Mesa Turnip (built in)",
    "driverVersion": "Mesa $version",
    "vendor": "Mesa",
    "description": "Mesa's open-source Vulkan driver for Adreno GPUs, on Qualcomm's KGSL kernel driver (Vulkan $api). Loaded without libhybris."
}
EOF
{
  echo "source: $mesa_url (tag $mesa_tag)"
  echo "commit: $mesa_commit"
  echo "mesa version: $version"
  echo "patches: $(for p in $patches; do printf '%s ' "$(basename "$p")"; done)"
  echo "loader: libvulkan1 $loader_version ($loader_url)"
  echo "built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  (cd "$out" && sha256sum libvulkan_freedreno.so libvulkan.so.1)
} > "$out/BUILD-INFO"
cat "$out/BUILD-INFO"
