#!/usr/bin/env python3
# build_time.py <rounds> <rust workspace> <nax>: how long screens.x and hello.x and their Rust halves take to build from nothing,
# in seconds, with the packages already downloaded, and how large they are, in MB: nax the median of the rounds, Rust once. The
# Rust workspace is the work dir of cpui/build.sh. Each is built as it is released. CPU is that of all threads.
import os
import resource
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

rounds, rust, nax = int(sys.argv[1]), os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3])
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp(prefix='build_time', dir=os.environ.get('BUILD_TMP'))


def timed(args, cwd, **env):
    before, began = resource.getrusage(resource.RUSAGE_CHILDREN), time.time()
    r = subprocess.run(args, cwd=cwd, env=dict(os.environ, **env), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    took, after = time.time() - began, resource.getrusage(resource.RUSAGE_CHILDREN)
    if r.returncode:
        sys.exit(' '.join(args) + '\n' + r.stdout[-2000:])
    return took, after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime


rows = []
try:
    for name, bin in (('screens', 'ui-scenes'), ('hello', 'hello')):
        target = os.path.join(tmp, 'target-' + bin)
        took = timed(['cargo', 'build', '--release', '-p', 'ui-scenes', '--bin', bin, '--offline'], rust, CARGO_TARGET_DIR=target)
        rows.append((name, 'CPUI', *took, os.path.getsize(os.path.join(target, 'release', bin))))
        flags, out = '-s -no_exported_symbols' if sys.platform == 'darwin' else '-s', os.path.join(tmp, name)
        all = [timed([nax, 'build', '--ldflags', flags, '-o', out, 'benchmark/%s.x' % name], here) for _ in range(rounds)]
        rows.append((name, 'cpui-x', *(statistics.median(x[k] for x in all) for k in range(2)), os.path.getsize(out)))
finally:
    shutil.rmtree(tmp)
print('| program | | seconds | CPU | MB |\n|---|---|---:|---:|---:|')
for name, who, took, cpu, size in rows:
    print('| %s | %s | %.1f | %.1f | %.2f |' % (name, who, took, cpu, size / 1048576))
