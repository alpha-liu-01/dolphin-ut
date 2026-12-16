#!/usr/bin/env python3
# Stage 7 (docs/linux-mobile/stage7-cpu.md), on the phone as the app's user: threads.py PID [VALUE]
# Each thread of PID: name, policy, scheduling flags, rt priority, nice, uclamp_min; then tries
# uclamp_min VALUE as CpuBoost asks for it (keep policy and params, the thread's own nice and
# priority in the request) and prints the result. It does set the clamp.
import ctypes, os, struct, sys
libc = ctypes.CDLL(None, use_errno=True)
pid = int(sys.argv[1]); value = int(sys.argv[2]) if len(sys.argv) > 2 else -1
POL = {0: "OTHER", 1: "FIFO", 2: "RR", 3: "BATCH", 5: "IDLE", 6: "DEADLINE"}
for tid in sorted(int(t) for t in os.listdir(f"/proc/{pid}/task")):
    try: comm = open(f"/proc/{pid}/task/{tid}/comm").read().strip()
    except OSError: continue
    out = ctypes.create_string_buffer(56)
    r = libc.syscall(275, tid, out, 56, 0)
    if r: print(tid, comm, "getattr", os.strerror(ctypes.get_errno())); continue
    size, pol, flags, nice, prio, *_ , umin, umax = struct.unpack("IIQiIQQQII", out.raw)
    res = ""
    if value >= 0:
        attr = ctypes.create_string_buffer(struct.pack("IIQiIQQQII", 56, 0, 0x08 | 0x10 | 0x20, nice, prio, 0, 0, 0, value, 1024))
        r = libc.syscall(274, tid, attr, 0)
        res = "set ok" if r == 0 else "set " + os.strerror(ctypes.get_errno())
    print(f"{tid:6} {comm:16} {POL.get(pol, pol):8} flags={flags:#x} prio={prio} nice={nice} umin={umin} {res}")
