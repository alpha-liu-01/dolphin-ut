#!/usr/bin/env python3
# Stage 5 (docs/linux-mobile/stage5-gpu.md), on the phone as root, with /tmp/asuser.sh (stage 0) and the
# test install in ~droidian/dolphin-dev: dmeasure.py NAME SECONDS GAME [ENV=VAL ...] [-- dolphin args]
# Runs dolphin-ut as droidian for SECONDS with GAME, then reports, over the steady part (after WARM s):
# the app's perf lines (fps, vps, speed), the GPU's busy share and mean clock (KGSL), and the CPU
# and Video threads' share of a core; stage 7 added each CPU cluster's mean clock.
import os, re, subprocess, sys, time
WARM = 15
name, secs, game = sys.argv[1], float(sys.argv[2]), sys.argv[3]
rest = sys.argv[4:]
env, args = [], []
if "--" in rest:
    i = rest.index("--"); env, args = rest[:i], rest[i + 1:]
else:
    env = rest
K = "/sys/class/kgsl/kgsl-3d0/"
def rd(p): return open(K + p).read().strip()
D = "/home/droidian/dolphin-dev"
cmd = ["sh", "/tmp/asuser.sh", "env"] + env + [D + "/dolphin-ut", "--start", game,
       "-C", "Dolphin.Android.EmulationOrientation=0"] + args
log = open("/tmp/dm-%s.log" % name, "w")
p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)
time.sleep(WARM)
def dolphin_pid():
    out = subprocess.run(["pgrep", "-u", "droidian", "-x", "dolphin-ut"], capture_output=True, text=True).stdout.split()
    return int(out[0]) if out else None
pid = dolphin_pid()
def thread_ticks(pid):
    t = {}
    for tid in os.listdir("/proc/%d/task" % pid):
        try:
            comm = open("/proc/%d/task/%s/comm" % (pid, tid)).read().strip()
            f = open("/proc/%d/task/%s/stat" % (pid, tid)).read().rsplit(")", 1)[1].split()
            t[comm] = t.get(comm, 0) + int(f[11]) + int(f[12])
        except OSError:
            pass
    return t
rd("gpubusy")
busy = tot = 0; clk = []
C = "/sys/devices/system/cpu/cpufreq/"
policies = sorted(d for d in os.listdir(C) if d.startswith("policy"))
cpuclk = {d: [] for d in policies}
t_start = time.time(); ticks0 = thread_ticks(pid) if pid else {}
while time.time() - t_start < secs - WARM:
    time.sleep(0.5)
    b, t = map(int, rd("gpubusy").split()); busy += b; tot += t
    clk.append(int(rd("gpuclk")) // 1000000)
    for d in policies:
        cpuclk[d].append(int(open(C + d + "/scaling_cur_freq").read()) // 1000)
elapsed = time.time() - t_start
ticks1 = thread_ticks(pid) if pid else {}
hz = os.sysconf("SC_CLK_TCK")
subprocess.run(["pkill", "-INT", "-u", "droidian", "-x", "dolphin-ut"])
try: p.wait(timeout=15)
except subprocess.TimeoutExpired: subprocess.run(["pkill", "-KILL", "-u", "droidian", "-x", "dolphin-ut"]); p.wait()
log.close()
text = open("/tmp/dm-%s.log" % name, errors="replace").read()
perf = [m for m in re.finditer(r"(\d\d):(\d\d):(\d\d)\.\d+ perf: ([\d.]+) fps, ([\d.]+) vps, (\d+)% speed", text)]
steady = perf[WARM // 5:] if len(perf) > WARM // 5 else perf
def avg(i): return sum(float(m.group(i)) for m in steady) / max(len(steady), 1)
top = sorted(((v - ticks0.get(k, 0)) / hz / elapsed * 100, k) for k, v in ticks1.items())[::-1][:4]
title = re.search(r"title: (.*)", text)
print("== %s: %s" % (name, title.group(1).split("| ", 1)[-1] if title else "(no title)"))
print("   %.1f fps, %.1f vps, %.0f %% speed (%d samples); GPU busy %.1f %% at %d MHz" % (
    avg(4), avg(5), avg(6), len(steady), 100.0 * busy / max(tot, 1), sum(clk) / max(len(clk), 1)))
print("   threads: " + ", ".join("%s %.0f %%" % (k, v) for v, k in top))
print("   CPU clocks: " + ", ".join("%s %d MHz" % (d, sum(v) / max(len(v), 1)) for d, v in cpuclk.items()))
for l in re.findall(r".*(?:GPU driver|UTDECK|rows tall|copying|backend|Vulkan device|failed|Failed).*", text)[:4]:
    print("   " + l.strip()[:160])
