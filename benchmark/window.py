#!/usr/bin/env python3
# window.py <rounds> <program>...: opens the window of each program (window.x, cpui/src/bin/window.rs) in turn, and prints
# for each the time from starting the process to its window being on the screen (ms), and the memory (MB) and the CPU
# time (ms) of the process 2 s later, when the window rests, all medians. macOS only; ZH=1 has the texts of the window in Chinese.
import ctypes
import os
import signal
import statistics
import subprocess
import sys
import time

CG = ctypes.CDLL('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics')
CF = ctypes.CDLL('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')
SYSTEM = ctypes.CDLL('/usr/lib/libSystem.B.dylib')
CG.CGWindowListCopyWindowInfo.restype = ctypes.c_void_p
CF.CFArrayGetCount.argtypes, CF.CFArrayGetCount.restype = [ctypes.c_void_p], ctypes.c_long
CF.CFArrayGetValueAtIndex.argtypes, CF.CFArrayGetValueAtIndex.restype = [ctypes.c_void_p, ctypes.c_long], ctypes.c_void_p
CF.CFDictionaryGetValue.argtypes, CF.CFDictionaryGetValue.restype = [ctypes.c_void_p, ctypes.c_void_p], ctypes.c_void_p
CF.CFNumberGetValue.argtypes = [ctypes.c_void_p, ctypes.c_long, ctypes.c_void_p]
CF.CFRelease.argtypes = [ctypes.c_void_p]
OWNER, LAYER = (ctypes.c_void_p.in_dll(CG, name) for name in ('kCGWindowOwnerPID', 'kCGWindowLayer'))


class Timebase(ctypes.Structure):
    _fields_ = [('numer', ctypes.c_uint32), ('denom', ctypes.c_uint32)]


BASE = Timebase()
SYSTEM.mach_timebase_info(ctypes.byref(BASE))


def number(window, key):
    value = ctypes.c_int(-1)
    CF.CFNumberGetValue(CF.CFDictionaryGetValue(window, key), 9, ctypes.byref(value))
    return value.value


def on_screen(pid):
    # Those on the screen, without the desktop's.
    windows = CG.CGWindowListCopyWindowInfo(1 | 16, 0)
    all_of = (CF.CFArrayGetValueAtIndex(windows, i) for i in range(CF.CFArrayGetCount(windows)))
    found = any(number(w, OWNER) == pid and number(w, LAYER) == 0 for w in all_of)
    CF.CFRelease(windows)
    return found


def used(pid):
    """The footprint in MB and the CPU time in ms: fields of rusage_info_v0."""
    info = (ctypes.c_uint64 * 64)()
    SYSTEM.proc_pid_rusage(pid, 0, info)
    return info[9] / (1 << 20), (info[2] + info[3]) * BASE.numer / BASE.denom / 1e6


def measure(path):
    began = time.monotonic()
    p = subprocess.Popen([path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        while not on_screen(p.pid):
            if p.poll() is not None or time.monotonic() - began > 8:
                sys.exit(f'{path}: no window')
            time.sleep(0.0002)
        shown = (time.monotonic() - began) * 1000
        time.sleep(2)
        return shown, *used(p.pid)
    finally:
        p.send_signal(signal.SIGKILL)
        p.wait()


rounds, programs = int(sys.argv[1]), [os.path.abspath(p) for p in sys.argv[2:]]
for path in programs:
    measure(path)  # macOS checks a program the first time it runs
took = {path: [] for path in programs}
for _ in range(rounds):
    for path in programs:
        took[path].append(measure(path))
        time.sleep(0.15)
for path in programs:
    shown, memory, cpu = (statistics.median(v) for v in zip(*took[path]))
    print(f'{os.path.basename(path):<20} on the screen {shown:6.1f} ms   memory {memory:5.1f} MB   cpu {cpu:6.1f} ms')
