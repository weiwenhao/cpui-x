mod bench

import allocator as ac
import libc
import cpui.core as core

// Frame dump for the pixel check against Rust (scripts/paired/cpui_x_frame_dump.x,
// scripts/paired/pixels/): with DUMP_DIR set, each runner loop writes the frames listed in
// DUMP_FRAMES (default "0,40") as raw little-endian 0xAARRGGBB u32 pixels to
// <DUMP_DIR>/n_<scene>_<frame>_<w>x<h>.raw, as the patched Rust bench writes r_<...>.raw.
// Off unless bench_frame_dump_init found DUMP_DIR, so the bench itself only pays one branch.

type bench_frame_dump_t = struct {
    bool on
    string dir
    string frames
}

var bench_frame_dump_cfg = bench_frame_dump_t{}

fn bench_frame_dump_env(string name):string {
    var raw = libc.getenv(name.to_cstr())
    if (raw as anyptr) == (0 as anyptr) {
        return ''
    }
    var n = 0
    for n < 4096 {
        var b = *((raw as anyptr as int + n) as anyptr as ptr<u8>)
        if b == 0 {
            break
        }
        n += 1
    }
    if n == 0 {
        return ''
    }
    return string.alloc(&ac.heap, raw as anyptr, n)
}

// Reads DUMP_DIR and DUMP_FRAMES; returns whether dumping is on.
pub fn bench_frame_dump_init():bool {
    var dir = bench_frame_dump_env('DUMP_DIR')
    var frames = bench_frame_dump_env('DUMP_FRAMES')
    if frames.len() == 0 {
        frames = '0,40'
    }
    bench_frame_dump_cfg.dir = dir
    bench_frame_dump_cfg.frames = frames
    bench_frame_dump_cfg.on = dir.len() > 0
    return bench_frame_dump_cfg.on
}

// DUMP_ONLY: the one scene to run, or -1 for all.
pub fn bench_frame_dump_only():int {
    var s = bench_frame_dump_env('DUMP_ONLY')
    if s.len() == 0 {
        return -1
    }
    var v = 0
    var i = 0
    for i < s.len() {
        v = v * 10 + (s[i] as int - 48)
        i += 1
    }
    return v
}

// Whether `frame` is in the comma-separated list.
fn bench_frame_dump_wanted(int frame):bool {
    var list = bench_frame_dump_cfg.frames
    var v = -1
    var i = 0
    for i <= list.len() {
        var c = 44
        if i < list.len() {
            c = list[i] as int
        }
        if c >= 48 && c <= 57 {
            if v < 0 {
                v = 0
            }
            v = v * 10 + (c - 48)
        } else {
            if v == frame {
                return true
            }
            v = -1
        }
        i += 1
    }
    return false
}

fn bench_frame_dump_put_str(ptr<vec<u8>> buf, string s):void {
    var i = 0
    for i < s.len() {
        buf.push(s[i])
        i += 1
    }
}

fn bench_frame_dump_put_int(ptr<vec<u8>> buf, int v):void {
    if v >= 10 {
        bench_frame_dump_put_int(buf, v / 10)
    }
    buf.push((48 + v % 10) as u8)
}

pub fn bench_frame_dump(int scene, int frame, ptr<core.offscreen_t> target):void {
    if !bench_frame_dump_cfg.on {
        return
    }
    if !bench_frame_dump_wanted(frame) {
        return
    }
    var w = target.target.width as int
    var h = target.target.height as int
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    bench_frame_dump_put_str(&buf, bench_frame_dump_cfg.dir)
    bench_frame_dump_put_str(&buf, '/n_')
    bench_frame_dump_put_int(&buf, scene)
    bench_frame_dump_put_str(&buf, '_')
    bench_frame_dump_put_int(&buf, frame)
    bench_frame_dump_put_str(&buf, '_')
    bench_frame_dump_put_int(&buf, w)
    bench_frame_dump_put_str(&buf, 'x')
    bench_frame_dump_put_int(&buf, h)
    bench_frame_dump_put_str(&buf, '.raw')
    var path = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
    buf.deinit()
    var mode = 'wb'
    var f = libc.fopen(path.to_cstr(), mode.to_cstr())
    if (f as anyptr) == (0 as anyptr) {
        println('frame dump: cannot open', path)
        path.deinit()
        return
    }
    var n = target.target.pixels.len()
    var written = libc.fwrite(&target.target.pixels[0] as anyptr, 4 as u64, n as u64, f)
    libc.fclose(f)
    if written != n as u64 {
        println('frame dump: short write', path)
    }
    path.deinit()
}
