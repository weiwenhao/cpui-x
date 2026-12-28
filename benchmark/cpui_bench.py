#!/usr/bin/env python3
"""cpui_bench.py <rounds> <nax program>...: the 14 scenes of CPUI's own cpui-bench, that against builds of cpui_bench.x.

Every scene of cpui_bench.x runs in its own process (ONLY=i), taking turns with cpui-bench, which runs all of its scenes
each time and of which one is taken; the table holds the median of the p50 of each scene, in microseconds. RUST_BENCH is
the Rust binary; SCENES (e.g. 3,4,12) picks some scenes.
"""
import os
import re
import statistics
import subprocess
import sys

rounds, builds = int(sys.argv[1]), sys.argv[2:]
rust = os.environ['RUST_BENCH']
scenes = [int(s) for s in os.environ.get('SCENES', ','.join(map(str, range(14)))).split(',')]
names, times = {}, {who: {s: [] for s in scenes} for who in ['rust', *builds]}


def run_rust(scene):
    out = subprocess.run([rust, '--skip-window'], text=True, stdout=subprocess.PIPE, env=dict(os.environ, ONLY=str(scene))).stdout
    rows = [m for m in (re.match(r'^(.*?)\s{2,}([\d.]+)\s+[\d.]+\s+[\d.]+\s+\w+$', line) for line in out.splitlines()[1:]) if m]
    names[scene] = rows[scene].group(1).strip()
    return float(rows[scene].group(2))


def run_nax(build, scene):
    out = subprocess.check_output([build], text=True, env=dict(os.environ, ONLY=str(scene)))
    row = next(line for line in out.splitlines() if line.startswith('SCENE|')).split('|')
    if row[3].strip() != '1' and row[3].strip() != 'true':
        raise SystemExit(f'{build}: scene {scene} was not measured')
    return float(row[4])


for turn in range(rounds):
    for scene in scenes:
        order = ['rust', *builds] if (turn + scene) % 2 == 0 else [*builds, 'rust']
        for who in order:
            times[who][scene].append(run_rust(scene) if who == 'rust' else run_nax(who, scene))

print('%-28s %9s' % ('scene (own process), us', 'rust') + ''.join(' %12s %7s' % (os.path.basename(b)[:12], 'faster') for b in builds))
for scene in scenes:
    base = statistics.median(times['rust'][scene]) * 1000
    row = '%-28s %9.2f' % (names[scene][:28], base)
    for build in builds:
        own = statistics.median(times[build][scene]) * 1000
        row += ' %12.2f %6.1fx' % (own, base / own)
    print(row)
