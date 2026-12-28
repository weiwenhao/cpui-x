from pathlib import Path
from statistics import median
from subprocess import check_output, run
from tempfile import TemporaryDirectory
import shutil


here = Path(__file__).resolve().parent
root = here.parents[1]
crates = root / '.vendors/cpui/crates'
source = crates / 'cpui/src'
count = 1048576


def portion(path, start, end=None):
    text = path.read_text()
    first = text.index(start)
    last = text.index(end, first) if end else len(text)
    return text[first:last] + '\n'


def build(directory):
    reference = ''.join([
        portion(source / 'id.rs', '#[derive(Default)]\npub(crate) struct FxHasher'),
        portion(source / 'motion.rs', '#[derive(Debug, Clone, Copy, PartialEq)]\n#[non_exhaustive]', '#[cfg(test)]'),
        portion(source / 'context.rs', '#[derive(Clone, Copy)]\npub(crate) struct Transition', '/// Whether logical pixels at'),
        portion(crates / 'cpui-render/src/geometry.rs', '#[derive(Debug, Clone, Copy, PartialEq, Default)]\npub struct Rect', '    /// Converts to physical pixels,'),
        '}\n',
    ])
    (directory / 'reference.rs').write_text(reference)
    for folder in ('core', 'render'):
        shutil.copytree(root / folder, directory / folder)
    for path in [root / 'package.toml', here / 'driver.rs', here / 'driver.x']:
        shutil.copy(path, directory)
    run(['rustc', '--edition=2024', '-C', 'opt-level=3', 'driver.rs', '-o', 'rust'], cwd=directory, check=True)
    run(['nax', 'build', '-o', 'nax-x', 'driver.x'], cwd=directory, check=True)


def measure(binary):
    rows = check_output([binary], text=True).splitlines()
    keys = ['hash', 'rect', 'transition']
    if binary.name == 'nax-x':
        keys.append('hash_asm')
    if [row.split()[0] for row in rows] != keys * 2:
        raise ValueError(rows)
    result = {}
    for row in rows:
        key, elapsed, digest = row.split()
        if int(elapsed) <= 0 or (key in result and result[key][1] != digest):
            raise ValueError(row)
        result[key] = int(elapsed) / count, digest
    return result


def compare(directory):
    samples = {}
    checks = {}
    for trial in range(11):
        order = ['rust', 'nax-x'] if trial % 2 == 0 else ['nax-x', 'rust']
        for name in order:
            for key, (ns, digest) in measure(directory / name).items():
                group = 'hash' if key == 'hash_asm' else key
                if checks.setdefault(group, digest) != digest:
                    raise ValueError((trial, name, key, digest, checks[group]))
                samples.setdefault((name, key), []).append(ns)
                print('sample', trial, name, key, ns, digest)
    for key in ['hash', 'rect', 'transition', 'hash_asm']:
        baseline = 'hash' if key == 'hash_asm' else key
        rust = median(samples['rust', baseline])
        nax = median(samples['nax-x', key])
        print(f'{key} Rust {rust:.3f} ns/op, Nax {nax:.3f} ns/op, ratio {nax/rust:.2f}x')


if __name__ == '__main__':
    for compiler in ['rustc', 'nax']:
        run([compiler, '--version'], check=True)
    with TemporaryDirectory(prefix='cpui-paired-') as scratch:
        directory = Path(scratch)
        build(directory)
        compare(directory)
