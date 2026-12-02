#!/bin/sh
# vkdrv-ab.sh [SECONDS]: the test games on three Vulkan drivers with the same Dolphin build (stage 7,
# "A Linux Turnip for Dolphin"): the phone's own driver (through libhybris), an Android Turnip
# (through libhybris and the stand-in libvndksupport, stage 4) and a Linux (glibc) Turnip, which
# Dolphin reaches through the Khronos loader instead of libhybris' Vulkan library: the loader's folder
# first in LD_LIBRARY_PATH, so Dolphin's dlopen("libvulkan.so.1") finds it, and VK_DRIVER_FILES
# naming the driver. No Dolphin code changes between the three.
#
# Each game runs from its save state in slot 1 through bench.sh (speed, fps, clocks); this adds the
# process's CPU use from 15 s to the end, which Vulkan driver was mapped (from run-dolphin.sh's copy
# of /proc/PID/maps) and the lost-GPU alerts. Then Wind Waker boots on each driver without a state
# (the title screen hung the phone's driver, stage 4). Results: /home/phablet/dolphin-ut-user-w/vkdrv-ab.txt
#   LINUX_TURNIP    folder with loader/libvulkan.so.1 and vulkan/icd.json (default: UTDeck's runtime)
#   ANDROID_TURNIP  an installed Android driver folder (default: Turnip v26.0.0 R8, as in stage 4)
#   ONLY            run only these drivers (for example "linux")
#   GAMES           run only these games (NFS, TWW, NSMBW; the boot test belongs to TWW)
# A game setting that forces another backend is set aside during the test (each line names the
# backend that ran).
secs=${1:-60}
P=/home/phablet/dolphin-ut-probe
U=/home/phablet/dolphin-ut-user-w
L=${LINUX_TURNIP:-/home/phablet/utdeck-probe/wine/runtime-11.16-20261129.7/lib/gpu}
A=${ANDROID_TURNIP:-/home/phablet/dolphin-ut-user-gpu/GpuDrivers/Mesa_Turnip_driver_v26.0.0_-_R8-v1}
out=$U/vkdrv-ab.txt
drivers=${ONLY:-"vendor android linux"}
games=${GAMES:-"NFS TWW NSMBW"}
cd $P || exit 1
hz=$(getconf CLK_TCK)

# A game's own settings override the command line, and the user folder keeps Wind Waker on OpenGL ES
# (GameSettings/GZLP01.ini): such files are set aside for the test and put back at the end.
aside=""
for f in $U/GameSettings/*.ini; do
  if grep -qE "^GFXBackend *= *" "$f" && ! grep -qE "^GFXBackend *= *Vulkan" "$f"; then
    mv "$f" "$f.vkdrv-ab" && aside="$aside $f"
  fi
done
trap 'for f in $aside; do mv "$f.vkdrv-ab" "$f"; done' EXIT
trap 'exit 1' INT TERM

backend() { sed -n 's/.*title: .*| \(Vulkan\|OpenGL ES\|OpenGL\) |.*/\1/p' "$1" | tail -1; }

with_driver() {  # with_driver DRIVER command...: runs the command with that driver chosen
  d=$1; shift
  case $d in
    vendor)  env -u DOLPHIN_UT_GPU_DRIVER "$@" ;;
    android) DOLPHIN_UT_GPU_DRIVER=$A "$@" ;;
    linux)   LD_LIBRARY_PATH="$L/loader${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
             VK_DRIVER_FILES="$L/vulkan/icd.json" "$@" ;;
  esac
}

ticks() { awk '{ print $14 + $15 }' /proc/$1/stat 2>/dev/null; }
own() { pgrep -f "^./dolphin-ut -u $U" | head -1; }

cpu_sampler() {  # prints the process's CPU use (% of one core) from 15 s after it starts to its end
  i=0; while [ $i -lt 100 ] && [ -z "$(own)" ]; do sleep 0.1; i=$((i+1)); done
  p=$(own); [ -z "$p" ] && { echo "cpu ?"; return; }
  sleep 15; t0=$(ticks $p); s0=$(date +%s.%N); t1=$t0; s1=$s0
  # Which driver, read while the game runs: Dolphin unloads the Vulkan library when the game stops,
  # and only libhybris keeps its libraries mapped, so run-dolphin.sh's last copy of the map, taken
  # during the stop, does not show a Linux driver.
  which_driver $p > $U/vkdrv-driver
  while kill -0 $p 2>/dev/null; do
    t=$(ticks $p); [ -n "$t" ] && { t1=$t; s1=$(date +%s.%N); }; sleep 1
  done
  awk -v a=$t0 -v b=$t1 -v s=$s0 -v e=$s1 -v hz=$hz 'BEGIN { if (e > s) printf "cpu %.0f%% of a core", (b - a) / hz / (e - s) * 100; else print "cpu ?" }'
}

which_driver() {  # which_driver PID: the Vulkan driver the process has mapped
  grep -oE "libvulkan_freedreno\.so|GpuDrivers/[^/]*/vulkan\.adreno\.so|/vendor/lib64/hw/vulkan\.adreno\.so" "/proc/$1/maps" 2>/dev/null \
    | sort -u | tr '\n' ' '
}

lost() { grep -cE "DEVICE_LOST|alert:" "$U/run-ut-start.log" 2>/dev/null; }

{
  echo "== $(date '+%F %T'), $secs s per run; Dolphin $(md5sum /home/phablet/dolphin-ut-arm64/dolphin-ut | cut -c1-8)"
  echo "   linux: $(sed -n 's/^mesa version: //p' $L/BUILD-INFO) ($L); android: ${A##*/}"
  echo "   screen: $(cat /sys/class/backlight/*/brightness 2>/dev/null | head -1) brightness"
} >> $out

for g in "NFS|/home/phablet/dolphin-ut-games/Need for Speed - Most Wanted.iso" \
         "TWW|/home/phablet/Documents/Dolphin/Games/windwaker.iso" \
         "NSMBW|/home/phablet/dolphin-ut-games/Newer Super Mario Bros. 1.3.0 [SMNW03].wbfs"; do
  name=${g%%|*}; game=${g#*|}
  case " $games " in *" $name "*) ;; *) continue ;; esac
  for d in $drivers; do
    cpu_sampler > $U/vkdrv-cpu &
    s=$!
    line=$(GAME="$game" with_driver $d sh bench.sh "$name-$d" "$secs" - | tail -1)
    wait $s
    echo "$line | $(cat $U/vkdrv-cpu) | $(backend $U/bench-$name-$d.log), driver: $(cat $U/vkdrv-driver 2>/dev/null)| alerts $(lost)" >> $out
    sleep 5
  done
done

case " $games " in *" TWW "*) boot=$drivers ;; *) boot="" ;; esac
for d in $boot; do
  ( i=0; while [ $i -lt 100 ] && [ -z "$(own)" ]; do sleep 0.1; i=$((i+1)); done
    sleep 15; which_driver "$(own)" > $U/vkdrv-driver ) &
  GAME=/home/phablet/Documents/Dolphin/Games/windwaker.iso with_driver $d \
    sh run-dolphin.sh ut-start 40 -C Dolphin.DSP.Volume=0 > $U/vkdrv-boot.out 2>&1
  wait
  echo "TWW boot-$d: $(grep -E "stopped after|exited by itself|crashed" $U/vkdrv-boot.out | head -1) | $(backend $U/run-ut-start.log), driver: $(cat $U/vkdrv-driver 2>/dev/null)| alerts $(lost)" >> $out
  sleep 5
done
echo "== done $(date '+%T')" >> $out
