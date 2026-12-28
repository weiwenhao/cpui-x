#!/usr/bin/env python3
# ui_scenes.py <rounds> <rust binary> <nax binary>...: runs every scene of ui_scenes in a process of its own, the programs
# in turn, and prints for each scene the median p50 (us), the ratios to Rust, whether the frames of the first nax program
# have Rust's pixels, the start (ms) and the peak memory (MB); then the size of the programs. The start is the time from
# starting the process to the end of its first frame, without making the text and icons the scenes show; each round takes
# the median of three. Memory is what
# /usr/bin/time calls the peak footprint on macOS, which leaves out files and libraries shared with others, and the peak
# resident set on Linux. ONLY=0,3,7 takes some of the scenes; CHECK=1 compares every frame instead of five, and names
# the first that differs.
import math
import os
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

rounds, bins = int(sys.argv[1]), sys.argv[2:]
only = os.environ.pop('ONLY', '')
mac = sys.platform == 'darwin'


def run(path, scene):
    env = dict(os.environ, ONLY=str(scene))
    with tempfile.TemporaryFile('w+') as out, tempfile.TemporaryFile('w+') as err:
        p = subprocess.Popen((['/usr/bin/time', '-l'] if mac else []) + [path], stdout=out, stderr=err, env=env)
        _, status, used = os.wait4(p.pid, 0)
        p.returncode = status
        out.seek(0)
        err.seek(0)
        lines, told = [l for l in out if l.startswith('SCENE|')], err.read()
    if status or not lines:
        return None
    memory = used.ru_maxrss / 1024
    if mac:
        memory = int(re.search(r'(\d+)\s+peak memory footprint', told)[1]) / (1 << 20)
    p = [x.strip() for x in lines[0].split('|')]
    return p[2], float(p[3]) * 1000, float(p[4]) * 1000, float(p[5]), p[6].split(), memory


def start(path, scene):
    """From starting the process to the end of the first frame, in ms."""
    took = []
    for _ in range(3):
        began = time.time_ns()
        told = subprocess.run([path], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env=dict(os.environ, ONLY=str(scene), START='1')).stdout
        line = [l for l in told.splitlines() if l.startswith('START|')]
        if line:
            _, entered, frame = line[0].split('|')
            took.append((int(entered) - began) / 1e6 + float(frame))
    return statistics.median(took) if took else None


def size(path):
    """The file, and what is left of it without symbols, in MB."""
    with tempfile.TemporaryDirectory() as d:
        bare = shutil.copy(path, os.path.join(d, 'bare'))
        subprocess.run(['strip', bare], stderr=subprocess.DEVNULL)
        return os.path.getsize(path) / (1 << 20), os.path.getsize(bare) / (1 << 20)


scenes = [int(x) for x in only.split(',')] if only else range(46)
got = {b: {} for b in bins}
for r in range(rounds):
    for s in scenes:
        for b in bins if (r + s) % 2 == 0 else bins[::-1]:
            one, first = run(b, s), start(b, s)
            if one and first:
                got[b].setdefault(s, []).append(one + (first,))

mid = lambda b, s, k: statistics.median(x[k] for x in got[b][s])
short = [os.path.basename(b)[:12] for b in bins]
print('%-22s' % 'scene' + ''.join('%12s' % n for n in short) + ''.join('%8s' % 'x rust' for _ in bins[1:])
      + '%9s%20s%20s' % ('pixels', 'start ms', 'memory MB') + ''.join('%8s' % 'x rust' for _ in bins[1:]))
logs, bad = [[] for _ in bins], []
room, begin = [[] for _ in bins], [[] for _ in bins]
for s in scenes:
    have = [s in got[b] for b in bins]
    if not have[0]:
        print('%2d no result from %s' % (s, short[0]))
        continue
    line = '%2d %-19s' % (s, got[bins[0]][s][0][0]) + ''.join('%12.1f' % mid(b, s, 1) if h else '%12s' % 'FAILED' for b, h in zip(bins, have))
    for i, b in enumerate(bins[1:], 1):
        if have[i]:
            gain = mid(bins[0], s, 1) / mid(b, s, 1)
            logs[i].append(math.log(gain))
            room[i].append(math.log(mid(b, s, 5) / mid(bins[0], s, 5)))
            begin[i].append(math.log(mid(b, s, 6) / mid(bins[0], s, 6)))
            line += '%8.2f' % gain
        else:
            line += '%8s' % '-'
    if len(bins) > 1 and have[1]:
        a, b = got[bins[0]][s][0][4], got[bins[1]][s][0][4]
        same = sum(x == y for x, y in zip(a, b))
        line += '%9s' % ('same' if same == len(a) else '%d of %d' % (same, len(a)))
        if same < len(a):
            bad.append('%s: hash %d of %d differs first' % (got[bins[0]][s][0][0], next(i for i, (x, y) in enumerate(zip(a, b)) if x != y), len(a)))
    line += '%20s' % ' / '.join('%.1f' % mid(b, s, 6) if h else '-' for b, h in zip(bins, have))
    line += '%20s' % ' / '.join('%.0f' % mid(b, s, 5) if h else '-' for b, h in zip(bins, have))
    line += ''.join('%8.2f' % (mid(b, s, 5) / mid(bins[0], s, 5)) if h else '%8s' % '-' for b, h in zip(bins[1:], have[1:]))
    print(line)
for b in bad:
    print(b)
mean = lambda v: math.exp(sum(v) / len(v))
sizes = [size(b) for b in bins]
print('\n%-14s%16s%8s%14s%14s%12s%14s' % ('mean of %d' % len(logs[1]) if len(bins) > 1 else '', 'speed x rust', 'slower', 'start', 'memory', 'file MB', 'no symbols'))
for i, n in enumerate(short):
    if i and logs[i]:
        line = '%-14s%16.2f%8d%13.2fx%13.2fx' % (n, mean(logs[i]), sum(x < 0 for x in logs[i]), mean(begin[i]), mean(room[i]))
    else:
        line = '%-14s%16s%8s%14s%14s' % (n, '', '', '', '')
    print(line + '%12.2f%14.2f' % sizes[i])
