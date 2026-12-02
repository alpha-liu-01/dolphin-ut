#!/bin/sh
# vkprio-ab.sh [SECONDS]: what the built-in Turnip's low GPU priority does (stage 7, "The built-in
# Linux Turnip"). Need for Speed runs from its state through bench.sh (speed, fps) on the built-in
# Turnip twice, chosen in Dolphin.ini as the GPU Driver page does: at the default priority, and with
# GpuLowPriority on. Meanwhile a probe standing in for Lomiri, a tiny compute dispatch through the
# vendor driver every 50 ms (UTDeck's spvrun and a shader from its test folder, as in UTDeck stage
# 1.2's preemption test), records how long each of its dispatches waits.
# Results: /home/phablet/dolphin-ut-user-w/vkprio-ab.txt. Needs UTDeck's test folder on the phone.
secs=${1:-60}
P=/home/phablet/dolphin-ut-probe
U=/home/phablet/dolphin-ut-user-w
X=/home/phablet/utdeck-probe
out=$U/vkprio-ab.txt
cd $P || exit 1
cp $U/Config/Dolphin.ini $U/Config/Dolphin.ini.vkprio-ab
trap 'mv $U/Config/Dolphin.ini.vkprio-ab $U/Config/Dolphin.ini' EXIT
trap 'exit 1' INT TERM

probe() {  # probe LABEL: 400 tiny dispatches, 50 ms apart, from 15 s into the game
  sleep 15
  tiny=$(ls $X/spirv-dump/0x2bb37fe79e*.comp)
  (cd $X/vkcompute && GLIBC_TUNABLES=glibc.rtld.optional_static_tls=4096 \
     LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libtls-padding.so ./spvrun $tiny --spec 1=64 --spec 2=1 \
     --spec 3=1 --push 1000,1 --buf randf:4096 --buf zero:4096 --groups 8,1,1 --repeat 400 \
     --interval 50 > $U/vkprio-probe-$1.txt 2>&1)
}

summary() {  # the probe's waits: median, 95th percentile, worst, and how many over 8 and 16 ms
  awk '/^dispatch/ { print $(NF-1) }' $U/vkprio-probe-$1.txt | sort -n | awk '
    { v[NR] = $1; if ($1 > 8) a++; if ($1 > 16) b++ }
    END { if (NR) printf "probe %d dispatches: median %.2f ms, 95%% %.2f ms, worst %.2f ms, over 8 ms %d, over 16 ms %d",
          NR, v[int(NR/2)+1], v[int(NR*0.95)+1], v[NR], a, b }'
}

game="/home/phablet/dolphin-ut-games/Need for Speed - Most Wanted.iso"
echo "== $(date '+%F %T'), $secs s per run" >> $out
for mode in default low; do
  sed -i '/^GpuDriver = /d; /^GpuLowPriority = /d' $U/Config/Dolphin.ini
  sed -i '/^\[UbuntuTouch\]/a GpuDriver = @turnip' $U/Config/Dolphin.ini
  [ $mode = low ] && sed -i '/^\[UbuntuTouch\]/a GpuLowPriority = True' $U/Config/Dolphin.ini
  probe $mode &
  line=$(GAME="$game" sh bench.sh "NFS-prio-$mode" "$secs" - | tail -1)
  wait
  low=$(grep -c "low queue priority" $U/bench-NFS-prio-$mode.log)
  echo "$line | low priority logged: $low | $(summary $mode)" >> $out
  sleep 5
done
echo "== done $(date '+%T')" >> $out
