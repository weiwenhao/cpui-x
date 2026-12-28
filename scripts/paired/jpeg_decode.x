import cpui.core as core
import allocator as ac
import libc

// Bitmap::from_jpeg over files, against tools/jpegref of cpui-ref:
//   JPEG_MODE=hash JPEG_LIST=<file of paths>: one line per path, "<path>\tOK w h fnv64" or "<path>\tERR {message:?}"
//   JPEG_MODE=time JPEG_ROUNDS=n JPEG_LIST=...: the median decode time of each path in microseconds
//   JPEG_MODE=dump JPEG_LIST=<one path> JPEG_OUT=<file>: the RGBA bytes

fn env(string name):string {
    var raw = libc.getenv(name.to_cstr())
    if raw as anyptr == (0 as anyptr) {
        return ''
    }
    var base = raw as anyptr as int
    var n = 0
    for *((base + n) as anyptr as ptr<u8>) != 0 {
        n += 1
    }
    return string.alloc(&ac.heap, base as anyptr, n)
}

fn read_file(string path, ptr<vec<u8>> out):bool {
    var f = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if f == (0 as libc.fileptr) {
        return false
    }
    libc.fseek(f, 0 as i64, libc.SEEK_END)
    var len = libc.ftell(f)
    libc.fseek(f, 0 as i64, libc.SEEK_SET)
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, (len as int) + 1)
    if len > 0 {
        libc.fread(&data[0] as anyptr, 1 as u64, len as u64, f)
    }
    libc.fclose(f)
    *out = data
    return true
}

fn hex16(u64 v):string {
    [u8; 16] b = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var x = v
    var i = 15
    for i >= 0 {
        var d = (x & 15) as int
        if d < 10 {
            b[i] = (48 + d) as u8
        } else {
            b[i] = (87 + d) as u8
        }
        x = x >> 4
        i -= 1
    }
    return string.alloc(&ac.heap, &b[0] as anyptr, 16)
}

// {:?} of a string
fn quoted(string s):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, s.len() * 2 + 2)
    var n = 0
    out[n] = 34
    n += 1
    for i in 0..s.len() {
        var c = s[i]
        if c == 34 || c == 92 {
            out[n] = 92
            out[n + 1] = c
            n += 2
        } else if c == 10 {
            out[n] = 92
            out[n + 1] = 110
            n += 2
        } else {
            out[n] = c
            n += 1
        }
    }
    out[n] = 34
    n += 1
    return string.alloc(&ac.heap, &out[0] as anyptr, n)
}

fn fnv(anyptr data, int n):u64 {
    u64 h = 14695981039346656037
    for i in 0..n {
        h = h ^ ((*((data as int + i) as anyptr as ptr<u8>)) as u64)
        h = h * 1099511628211
    }
    return h
}

fn main() {
    var mode = env('JPEG_MODE')
    var list = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if !read_file(env('JPEG_LIST'), &list) {
        println('no list')
        return
    }
    var rounds = 1
    var r = env('JPEG_ROUNDS')
    if r.len() > 0 {
        rounds = 0
        for i in 0..r.len() {
            rounds = rounds * 10 + ((r[i] as int) - 48)
        }
    }
    var start = 0
    var total = list.len() - 1
    for start < total {
        var end = start
        for end < total && list[end] != 10 {
            end += 1
        }
        if end > start {
            var path = string.alloc(&ac.heap, &list[start] as anyptr, end - start)
            var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
            if read_file(path, &bytes) {
                var n = bytes.len() - 1
                if mode == 'time' {
                    var times = vec<u64>.alloc(&ac.heap, 0 as u64, rounds)
                    for k in 0..rounds {
                        var t0 = core.monotonic_now_ns()
                        var b = core.bitmap_from_jpeg(&bytes[0] as anyptr, n)
                        var t1 = core.monotonic_now_ns()
                        if b.ok {
                            b.bitmap.rgba.deinit()
                        }
                        times[k] = t1 - t0
                    }
                    // insertion sort, then the median
                    for a in 1..rounds {
                        var v = times[a]
                        var j = a - 1
                        for j >= 0 && times[j] > v {
                            times[j + 1] = times[j]
                            j -= 1
                        }
                        times[j + 1] = v
                    }
                    var med = times[rounds / 2]
                    print(path)
                    print('\t')
                    print((med / 1000) as int)
                    print('.')
                    println(((med % 1000) / 100) as int)
                } else if mode == 'dump' {
                    var b = core.bitmap_from_jpeg(&bytes[0] as anyptr, n)
                    if b.ok {
                        var f = libc.fopen(env('JPEG_OUT').to_cstr(), 'wb'.to_cstr())
                        libc.fwrite(&b.bitmap.rgba[0] as anyptr, 1 as u64, b.bitmap.rgba.len() as u64, f)
                        libc.fclose(f)
                    }
                } else {
                    var b = core.bitmap_from_jpeg(&bytes[0] as anyptr, n)
                    if b.ok {
                        var h = fnv(&b.bitmap.rgba[0] as anyptr, b.bitmap.rgba.len())
                        print(path)
                        print('\tOK ')
                        print(b.bitmap.width)
                        print(' ')
                        print(b.bitmap.height)
                        print(' ')
                        println(hex16(h))
                        b.bitmap.rgba.deinit()
                    } else {
                        print(path)
                        print('\tERR ')
                        println(quoted(b.message()))
                    }
                }
            }
            bytes.deinit()
        }
        start = end + 1
    }
}
