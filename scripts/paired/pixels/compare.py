#!/usr/bin/env python3
"""Compares the frames the patched Rust bench (r_*.raw) and the nax dump driver (n_*.raw) wrote.

    python3 -I compare.py <dump dir> [--png <out dir>] [--worst N] [--scale 2]

For each scene and frame present on both sides it prints the number of differing pixels, the max
channel difference, the count above a few thresholds (anti-aliasing noise vs. real differences),
and the bounding boxes of the differing regions in logical pixels. For each region it also tries
whether the nax pixels are the Rust pixels moved by a small offset (a layout shift). With --png it
writes, for the N worst frames, the Rust frame, the nax frame and a diff image (red = differs),
cropped to the differing area when the frame is large. --pick 1:5,7:40 limits it to those
scene:frame pairs; --crop x0,y0,x1,y1 (logical) and --zoom K pick and enlarge an area.

Raw files are little-endian 0xAARRGGBB u32, named <side>_<scene>_<frame>_<w>x<h>.raw[.gz].
"""
import gzip
import os
import re
import struct
import sys
import zlib

import numpy as np

NAMES = [
    'idle', 'hover', 'typing', 'full', 'arabic', 'list', 'tree', 'select', 'notes 10K',
    'list 6K', 'list full 6K', 'subpixel 6K', 'cards', 'cards 6K',
]
PAT = re.compile(r'^([rn])_(\d+)_(\d+)_(\d+)x(\d+)\.raw(\.gz)?$')


def load(path, w, h):
    if path.endswith('.gz'):
        with gzip.open(path, 'rb') as f:
            a = np.frombuffer(f.read(), dtype='<u4')
    else:
        a = np.fromfile(path, dtype='<u4')
    if a.size != w * h:
        raise ValueError(f'{path}: {a.size} pixels, want {w * h}')
    return a.reshape(h, w)


def channels(a):
    return np.stack([(a >> 16) & 255, (a >> 8) & 255, a & 255, (a >> 24) & 255], axis=-1).astype(np.int16)


def regions(mask, tile):
    """Connected groups of tiles that hold a differing pixel; returns [(x0, y0, x1, y1, count)]."""
    h, w = mask.shape
    th, tw = (h + tile - 1) // tile, (w + tile - 1) // tile
    padded = np.zeros((th * tile, tw * tile), bool)
    padded[:h, :w] = mask
    counts = padded.reshape(th, tile, tw, tile).sum(axis=(1, 3))
    seen = np.zeros((th, tw), bool)
    out = []
    for ty, tx in zip(*np.nonzero(counts)):
        if seen[ty, tx]:
            continue
        stack = [(ty, tx)]
        seen[ty, tx] = True
        y0, x0, y1, x1, n = ty, tx, ty, tx, 0
        while stack:
            y, x = stack.pop()
            n += counts[y, x]
            y0, x0, y1, x1 = min(y0, y), min(x0, x), max(y1, y), max(x1, x)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < th and 0 <= xx < tw and not seen[yy, xx] and counts[yy, xx]:
                        seen[yy, xx] = True
                        stack.append((yy, xx))
        # Tighten to the differing pixels inside the tiles.
        sub = mask[y0 * tile:(y1 + 1) * tile, x0 * tile:(x1 + 1) * tile]
        ys, xs = np.nonzero(sub)
        out.append((x0 * tile + xs.min(), y0 * tile + ys.min(), x0 * tile + xs.max() + 1,
                    y0 * tile + ys.max() + 1, int(n)))
    out.sort(key=lambda r: -r[4])
    return out


def best_shift(r, n, box, reach=12):
    """Whether nax's pixels in `box` are Rust's moved by (dx, dy): the offset with the fewest
    mismatches, as (dx, dy, mismatches at that offset, mismatches unmoved), in physical pixels."""
    h, w = r.shape
    x0, y0, x1, y1 = box[:4]
    x0, y0 = max(x0 - 4, reach), max(y0 - 4, reach)
    x1, y1 = min(x1 + 4, w - reach), min(y1 + 4, h - reach)
    if x1 <= x0 or y1 <= y0:
        return None
    # Keep the search cheap on big regions.
    if (x1 - x0) * (y1 - y0) > 600 * 600:
        x1, y1 = min(x1, x0 + 600), min(y1, y0 + 600)
    nn = n[y0:y1, x0:x1]
    base = int((nn != r[y0:y1, x0:x1]).sum())
    best = (0, 0, base)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            m = int((nn != r[y0 - dy:y1 - dy, x0 - dx:x1 - dx]).sum())
            if m < best[2]:
                best = (dx, dy, m)
    return best[0], best[1], best[2], base


def png(path, rgb):
    h, w, _ = rgb.shape
    raw = b''.join(b'\x00' + rgb[y].astype(np.uint8).tobytes() for y in range(h))

    def chunk(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)

    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n')
        f.write(chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)))
        f.write(chunk(b'IDAT', zlib.compress(raw, 6)))
        f.write(chunk(b'IEND', b''))


def write_pngs(out, tag, rc, nc, diff, boxes, crop=None, zoom=1):
    h, w = diff.shape
    # A large frame is cropped to the box around its biggest regions.
    if crop:
        x0, y0, x1, y1 = crop
    elif boxes and w * h > 1800 * 1400:
        x0 = min(b[0] for b in boxes[:3]); y0 = min(b[1] for b in boxes[:3])
        x1 = max(b[2] for b in boxes[:3]); y1 = max(b[3] for b in boxes[:3])
        x0, y0 = max(0, x0 - 40), max(0, y0 - 40)
        x1, y1 = min(w, max(x1 + 40, x0 + 400)), min(h, max(y1 + 40, y0 + 300))
        x1, y1 = min(x1, x0 + 2400), min(y1, y0 + 1600)
    else:
        x0, y0, x1, y1 = 0, 0, w, h
    rs, ns, ds = rc[y0:y1, x0:x1, :3], nc[y0:y1, x0:x1, :3], diff[y0:y1, x0:x1]
    if zoom > 1:
        rs, ns, ds = (np.repeat(np.repeat(a, zoom, axis=0), zoom, axis=1) for a in (rs, ns, ds))
    png(os.path.join(out, f'{tag}_rust.png'), rs)
    png(os.path.join(out, f'{tag}_nax.png'), ns)
    grey = rs.mean(axis=-1, keepdims=True) * 0.25 + 191
    img = np.repeat(grey, 3, axis=-1)
    on = ds > 0
    level = np.clip(80 + ds.astype(np.int32) * 3, 0, 255)
    img[on] = np.stack([level[on], np.zeros_like(level[on]), np.zeros_like(level[on])], axis=-1)
    png(os.path.join(out, f'{tag}_diff.png'), img)
    return (x0, y0, x1, y1)


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return 2
    d = args[0]
    out = None
    worst = 6
    scale = 2.0
    pick = None
    crop = None
    zoom = 1
    i = 1
    while i < len(args):
        if args[i] == '--png':
            out = args[i + 1]; i += 2
        elif args[i] == '--worst':
            worst = int(args[i + 1]); i += 2
        elif args[i] == '--scale':
            scale = float(args[i + 1]); i += 2
        elif args[i] == '--pick':
            pick = {tuple(int(v) for v in p.split(':')) for p in args[i + 1].split(',')}; i += 2
        elif args[i] == '--crop':
            crop = [int(float(v) * 2) for v in args[i + 1].split(',')]; i += 2
        elif args[i] == '--zoom':
            zoom = int(args[i + 1]); i += 2
        else:
            print('unknown argument', args[i]); return 2
    files = {}
    for name in os.listdir(d):
        m = PAT.match(name)
        if m:
            side, scene, frame, w, h, _ = m.groups()
            files[(side, int(scene), int(frame))] = (os.path.join(d, name), int(w), int(h))
    keys = sorted({(s, f) for (side, s, f) in files})
    rows = []
    print(f'{"scene":<16}{"frame":>6}{"size":>12}{"differ":>10}{"%":>8}{">8":>9}{">32":>9}'
          f'{"max":>5}  regions (logical x,y w×h: px)')
    for scene, frame in keys:
        if pick and (scene, frame) not in pick:
            continue
        if ('r', scene, frame) not in files or ('n', scene, frame) not in files:
            side = 'nax' if ('r', scene, frame) in files else 'Rust'
            print(f'{NAMES[scene] if scene < len(NAMES) else scene:<16}{frame:>6}  missing on the {side} side')
            continue
        rp, rw, rh = files[('r', scene, frame)]
        np_, nw, nh = files[('n', scene, frame)]
        label = f'{scene} {NAMES[scene] if scene < len(NAMES) else ""}'
        if (rw, rh) != (nw, nh):
            print(f'{label:<16}{frame:>6}  size differs: Rust {rw}x{rh}, nax {nw}x{nh}')
            continue
        r = load(rp, rw, rh)
        n = load(np_, nw, nh)
        rc, nc = channels(r), channels(n)
        diff = np.abs(rc - nc).max(axis=-1)
        mask = diff > 0
        count = int(mask.sum())
        maxd = int(diff.max())
        over8 = int((diff > 8).sum())
        over32 = int((diff > 32).sum())
        boxes = regions(mask, 16) if count else []
        desc = []
        for b in boxes[:6]:
            x0, y0, x1, y1, c = b
            s = f'{x0 / scale:.0f},{y0 / scale:.0f} {(x1 - x0) / scale:.0f}×{(y1 - y0) / scale:.0f}: {c}'
            sh = best_shift(r, n, b) if c > 50 else None
            if sh and sh[2] * 4 < sh[3] and (sh[0] or sh[1]):
                s += f' [nax = Rust moved {sh[0] / scale:+g},{sh[1] / scale:+g}; {sh[2]} left]'
            desc.append(s)
        more = f' +{len(boxes) - 6} more' if len(boxes) > 6 else ''
        pct = 100.0 * count / (rw * rh)
        print(f'{label:<16}{frame:>6}{f"{rw}x{rh}":>12}{count:>10}{pct:>8.3f}{over8:>9}{over32:>9}{maxd:>5}  '
              + '; '.join(desc) + more)
        rows.append((over8, count, scene, frame, rc, nc, diff, boxes))
    if out:
        os.makedirs(out, exist_ok=True)
        rows.sort(key=lambda t: (-t[0], -t[1]))
        for over8, count, scene, frame, rc, nc, diff, boxes in rows[:worst]:
            if count == 0:
                continue
            box = write_pngs(out, f's{scene}_f{frame}', rc, nc, diff, boxes, crop, zoom)
            print(f'png s{scene}_f{frame}: crop {box[0]},{box[1]}-{box[2]},{box[3]} (physical) in {out}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
