import allocator as ac
import libc
import cpui.src.core

// Decodes damaged images, for FUZZ_SECONDS from the seed FUZZ_SEED on. Every round takes one of the good files, whose paths
// are in FUZZ_FILES with a space after each, changes it as its seed says and decodes it. The input ends at a page that may not
// be read (for one seed of eight it starts after one), and it is in the file FUZZ_STATE (311296 bytes) with its seed, place and length, so
// that they are there after a crash or a hang, which SIGALRM ends after 2 seconds. FUZZ_SECONDS=0 decodes the files as they are and
// prints what comes out. image_fuzz.sh runs it on several cores and collects the faults.

#linkid mmap
fn c_mmap(anyptr at, u64 len, i32 prot, i32 flags, i32 fd, i64 off):anyptr
#linkid mprotect
fn c_mprotect(anyptr at, u64 len, i32 prot):i32
#linkid open
fn c_open(anyptr path, i32 flags, i32 mode):i32
#linkid read
fn c_read(i32 fd, anyptr to, u64 n):i64
#linkid close
fn c_close(i32 fd):i32

const ROOM = 262144
const PAGE = 16384

u64 g_rng = 0
fn rnd(int n):int {
    g_rng = g_rng ^ (g_rng << 13)
    g_rng = g_rng ^ (g_rng >> 7)
    g_rng = g_rng ^ (g_rng << 17)
    return ((g_rng >> 11) % (n as u64)) as int
}

type file_t = struct {
    anyptr p
    int len
}

fn load(anyptr path):file_t {
    var fd = c_open(path, 0, 0)
    assert(fd >= 0)
    var p = libc.malloc(ROOM as u64)
    var n = c_read(fd, p, ROOM as u64) as int
    c_close(fd)
    return file_t{p: p, len: n}
}

fn at(int p, int i):ptr<u8> { return (p + i) as anyptr as ptr<u8> }

// Where the eight bytes with the size of an image are.
fn size_at(int p, int len):int {
    var first = *at(p, 0)
    if first == 137 { return 16 }
    if first == 82 { return 21 }
    if first != 255 { return 4 }
    var end = len - 9
    for i in 0..end {
        if *at(p, i) == 255 && *at(p, i + 1) >= 0xc0 && *at(p, i + 1) <= 0xc2 { return i + 3 }
    }
    return 0
}

// Changes the `len` bytes at `p`; the new length.
fn change(int p, int len):int {
    var times = 1 + rnd(4)
    for times > 0 && len > 12 {
        times -= 1
        var kind = rnd(13)
        // most of what matters is in the first bytes
        var i = rnd(len)
        if rnd(2) == 0 && len > 64 { i = rnd(64) }
        if rnd(3) == 0 && len > 700 { i = rnd(700) }
        if kind < 3 {
            *at(p, i) = *at(p, i) ^ ((1 << rnd(8)) as u8)
        } else if kind < 5 {
            *at(p, i) = rnd(256) as u8
        } else if kind == 5 {
            [int; 6] odd = [0, 255, 128, 127, 1, 254]
            var n = 1 + rnd(4)
            var v = odd[rnd(6)]
            for n > 0 && i < len {
                *at(p, i) = v as u8
                i += 1
                n -= 1
            }
        } else if kind == 6 {
            if rnd(3) == 0 { len = 1 + rnd(len) }
        } else if kind == 7 {
            // two bytes change places, as in a length of the other byte order
            var j = i + 1 + rnd(3)
            if j < len {
                var a = *at(p, i)
                *at(p, i) = *at(p, j)
                *at(p, j) = a
            }
        } else if kind < 10 {
            // a piece again, somewhere else
            var n = 1 + rnd(200)
            var to = rnd(len)
            if i + n > len { n = len - i }
            if len + n > ROOM / 2 { continue }
            libc.memmove(at(p, to + n) as anyptr, at(p, to) as anyptr, (len - to) as u64)
            libc.memmove(at(p, to) as anyptr, at(p, i) as anyptr, n as u64)
            len += n
        } else if kind == 10 {
            // the width or the height, in either byte order
            var size = size_at(p, len) + rnd(8)
            [int; 8] odd = [0, 1, 16, 63, 64, 128, 255, 32]
            if size + 1 < len {
                *at(p, size) = odd[rnd(8)] as u8
                *at(p, size + 1) = odd[rnd(8)] as u8
            }
        } else {
            // a piece missing
            var n = 1 + rnd(200)
            if i + n > len { n = len - i }
            if n >= len { continue }
            libc.memmove(at(p, i) as anyptr, at(p, i + n) as anyptr, (len - i - n) as u64)
            len -= n
        }
    }
    return len
}

fn hash(core.bitmap_result_t r):u64 {
    u64 h = 0xcbf29ce484222325
    for i in 0..r.bitmap.rgba.len() { h = (h ^ (r.bitmap.rgba[i] as u64)) * 0x100000001b3 }
    return h ^ (r.bitmap.width as u64 << 32) ^ (r.bitmap.height as u64)
}

// The decoder that the first bytes are for.
fn decode(anyptr p, int len, bool say):bool {
    var first = 0
    if len > 0 { first = *at(p as int, 0) as int }
    if first == 137 || first == 255 || first == 82 {
        var r = core.bitmap_result_t{}
        if first == 137 {
            r = core.bitmap_from_png(p, len)
        } else if first == 255 {
            r = core.bitmap_from_jpeg(p, len)
        } else {
            r = core.bitmap_from_webp(p, len)
        }
        if say { println(r.ok, r.bitmap.width, r.bitmap.height, hash(r), r.error) }
        r.bitmap.rgba.deinit()
        return r.ok
    }
    var d = core.clipboard_dib_rgba(p, len)
    if say { println(d.ok, d.width, d.height, d.rgba.len()) }
    d.rgba.deinit()
    return d.ok
}

fn now():int {
    libc.time_t t = 0
    return libc.time(&t) as int
}

fn setting(string name):anyptr {
    var v = libc.getenv(name.to_cstr()) as anyptr
    assert(v != null)
    return v
}

fn main() {
    var seconds = libc.atoi(setting('FUZZ_SECONDS') as libc.cstr) as int
    var seed = libc.atoi(setting('FUZZ_SEED') as libc.cstr) as int
    var fd = c_open(setting('FUZZ_STATE'), 2, 0)
    assert(fd >= 0)
    // seed and length, a page that may not be read, the input, and another such page
    var state = c_mmap(null, (PAGE * 3 + ROOM) as u64, 3, 1, fd, 0) as int
    c_mprotect((state + PAGE) as anyptr, PAGE as u64, 0)
    c_mprotect((state + PAGE * 2 + ROOM) as anyptr, PAGE as u64, 0)
    var room = state + PAGE * 2
    var files = vec<file_t>.alloc(&ac.heap, file_t{}, 0)
    var path = setting('FUZZ_FILES') as int
    var end = path
    for *at(end, 0) != 0 {
        if *at(end, 0) == 32 {
            *at(end, 0) = 0
            files.push(load(path as anyptr))
            path = end + 1
        }
        end += 1
    }
    if seconds == 0 {
        for i in 0..files.len() {
            var f = files[i]
            var to = room + ROOM - f.len
            libc.memcpy(to as anyptr, f.p, f.len as u64)
            decode(to as anyptr, f.len, true)
        }
        return
    }
    var work = libc.malloc(ROOM as u64) as int
    var until = now() + seconds
    var rounds = 0
    var good = 0
    for now() < until {
        g_rng = (seed as u64) * 0x9e3779b97f4a7c15 + 1
        rnd(2)
        var f = files[rnd(files.len())]
        libc.memcpy(work as anyptr, f.p, f.len as u64)
        var len = change(work, f.len)
        var to = room + ROOM - len
        if seed % 8 == 0 { to = room }
        libc.memcpy(to as anyptr, work as anyptr, len as u64)
        *(state as anyptr as ptr<int>) = seed
        *((state + 8) as anyptr as ptr<int>) = to - state
        *((state + 16) as anyptr as ptr<int>) = len
        libc.alarm(2)
        if decode(to as anyptr, len, false) { good += 1 }
        seed += 1
        rounds += 1
    }
    println('rounds', rounds, 'decoded', good, 'next seed', seed)
}
