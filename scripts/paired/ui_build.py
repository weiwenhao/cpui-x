#!/usr/bin/env python3
# ui_build.py <rounds> <rust workspace> <nax>: how long the two programs of ui_scenes take to build from nothing, in seconds, with
# the packages already downloaded: nax the median of the rounds, Rust once. The Rust workspace is the work dir of
# ui_scenes_rs/build.sh. Rust is built with its release profile, which the benchmarks use, and with its dev profile; nax has one way
# to build. CPU is that of all threads.
import os
import resource
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

rounds, rust, nax = int(sys.argv[1]), os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3])
here = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
tmp = tempfile.mkdtemp(prefix='ui_build', dir=os.environ.get('BUILD_TMP'))


def timed(args, cwd, **env):
    before, began = resource.getrusage(resource.RUSAGE_CHILDREN), time.time()
    r = subprocess.run(args, cwd=cwd, env=dict(os.environ, **env), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    took, after = time.time() - began, resource.getrusage(resource.RUSAGE_CHILDREN)
    if r.returncode:
        sys.exit(' '.join(args) + '\n' + r.stdout[-2000:])
    return took, after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime


got = {}
try:
    for name, args in (('Rust, release', ['--release']), ('Rust, dev', [])):
        cargo = ['cargo', 'build', '-p', 'ui-scenes', '--offline'] + args
        got[name] = [timed(cargo, rust, CARGO_TARGET_DIR=os.path.join(tmp, name))]
    flags = '-s -no_exported_symbols' if sys.platform == 'darwin' else '-s'
    build = [nax, 'build', '--ldflags', flags, '-o', os.path.join(tmp, 'ui_scenes'), 'scripts/paired/ui_scenes.x']
    got['nax'] = [timed(build, here) for _ in range(rounds)]
finally:
    shutil.rmtree(tmp)
print('| build | seconds | CPU |\n|---|---:|---:|')
for name, all in got.items():
    print('| %s |' % name + ''.join(' %.1f |' % statistics.median(x[k] for x in all) for k in range(2)))
