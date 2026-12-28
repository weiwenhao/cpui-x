#!/usr/bin/env python3
# cpu.py <rounds> <rust program> <nax program>...: how busy the screens keep the processor when they draw 60 frames a second,
# as in a window: the CPU time of all threads, in percent of one core, over 240 frames and the start. The median of the
# rounds. ONLY=0,3,7 takes some of the screens.
import math
import os
import statistics
import subprocess
import sys
import time

rounds, bins = int(sys.argv[1]), [os.path.abspath(p) for p in sys.argv[2:]]
only = os.environ.pop('ONLY', '')
scenes = [int(x) for x in only.split(',')] if only else range(46)


def run(path, scene):
    began = time.monotonic()
    p = subprocess.Popen([path], env=dict(os.environ, ONLY=str(scene), PACE='16667'), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    out = p.stdout.read()
    _, _, used = os.wait4(p.pid, 0)
    p.returncode = 0
    name = next(line for line in out.splitlines() if line.startswith('SCENE|')).split('|')[2].strip()
    return name, 100 * (used.ru_utime + used.ru_stime) / (time.monotonic() - began)


got = {}
for r in range(rounds):
    for s in scenes:
        for b in bins if (r + s) % 2 == 0 else bins[::-1]:
            got.setdefault((s, b), []).append(run(b, s))

print('%-22s' % 'percent of a core' + ''.join('%12s' % os.path.basename(b)[:12] for b in bins) + ''.join('%8s' % 'x rust' for _ in bins[1:]))
share = [[] for _ in bins]
for s in scenes:
    percent = [statistics.median(x[1] for x in got[s, b]) for b in bins]
    for i, value in enumerate(percent):
        share[i].append(value / percent[0])
    print('%2d %-19s' % (s, got[s, bins[0]][0][0]) + ''.join('%12.1f' % v for v in percent) + ''.join('%8.2f' % (v / percent[0]) for v in percent[1:]))
print('%-22s' % ('mean of %d' % len(share[0])) + ' ' * 12 * len(bins) + ''.join('%8.2f' % math.exp(sum(map(math.log, v)) / len(v)) for v in share[1:]))
