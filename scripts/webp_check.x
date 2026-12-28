import cpui.core as core
import cpui.render as render
import allocator as ac
import libc

// webp_check: decodes WebP files with core.bitmap_from_webp, as the Rust webpref tool does with
// cpui::Bitmap::from_webp, to compare the two.
//   WEBP_LIST=<file of paths> WEBP_OUT=<output file> webp_check
//     one line per file: name, then OK WxH <fnv64 of the RGBA> | ERR <message> | PANIC
//   WEBP_ITERS=<n> as well: name, median and min decode time in microseconds

fn env(string name):string {
    var raw = libc.getenv(name.to_cstr())
    if raw == (0 as libc.cstr) {
        return ''
    }
    var n = libc.strlen(raw) as int
    return string.alloc(&ac.heap, raw as anyptr, n)
}

fn load(string path, ptr<vec<u8>> out):bool {
    var f = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if f == (0 as libc.fileptr) {
        return false
    }
    libc.fseek(f, 0 as i64, libc.SEEK_END)
    var len = libc.ftell(f) as int
    libc.fseek(f, 0 as i64, libc.SEEK_SET)
    var data = vec<u8>.alloc(&ac.heap, 0, len + 1)
    if len > 0 {
        libc.fread(&data[0] as anyptr, 1 as u64, len as u64, f)
    }
    libc.fclose(f)
    *out = data
    return true
}

type line_t = struct {
    vec<u8> bytes
}

fn line_text(ptr<line_t> l, string s) {
    var i = 0
    for i < s.len() {
        l.bytes.push(s[i] as u8)
        i += 1
    }
}

fn line_num(ptr<line_t> l, u64 n, u64 base, int width) {
    [u8; 24] digits = [0; 24]
    var count = 0
    for true {
        var d = (n % base) as int
        if d < 10 {
            digits[count] = (48 + d) as u8
        } else {
            digits[count] = (87 + d) as u8
        }
        count += 1
        n = n / base
        if n == (0 as u64) && count >= width {
            break
        }
    }
    for count > 0 {
        count -= 1
        l.bytes.push(digits[count])
    }
}

fn main() {
    var list_path = env('WEBP_LIST')
    var out_path = env('WEBP_OUT')
    var iters_text = env('WEBP_ITERS')
    var iters = 0
    var k = 0
    for k < iters_text.len() {
        iters = iters * 10 + (iters_text[k] as int - 48)
        k += 1
    }
    var list = vec<u8>.alloc(&ac.heap, 0, 0)
    if !load(list_path, &list) {
        println('cannot read WEBP_LIST')
        return
    }
    var out = libc.fopen(out_path.to_cstr(), 'wb'.to_cstr())
    var start = 0
    var i = 0
    var n = list.len() - 1
    for i <= n {
        if i == n || list[i] == 10 {
            if i > start {
                var path = string.alloc(&ac.heap, &list[start] as anyptr, i - start)
                var name_at = start
                var j = start
                for j < i {
                    if list[j] == 47 {
                        name_at = j + 1
                    }
                    j += 1
                }
                var line = line_t{bytes: vec<u8>.alloc(&ac.heap, 0, 0)}
                var name = string.alloc(&ac.heap, &list[name_at] as anyptr, i - name_at)
                line_text(&line, name)
                line.bytes.push(9)
                var data = vec<u8>.alloc(&ac.heap, 0, 0)
                if !load(path, &data) {
                    line_text(&line, 'MISSING')
                } else if iters > 0 {
                    var times = vec<u64>.alloc(&ac.heap, 0, iters)
                    var it = 0
                    for it < iters {
                        var t0 = core.monotonic_now_ns()
                        var b = core.bitmap_from_webp(&data[0] as anyptr, data.len() - 1)
                        var t1 = core.monotonic_now_ns()
                        if b.ok {
                            b.bitmap.rgba.deinit()
                        }
                        times[it] = t1 - t0
                        it += 1
                    }
                    // insertion sort
                    var a = 1
                    for a < iters {
                        var v = times[a]
                        var c = a - 1
                        for c >= 0 && times[c] > v {
                            times[c + 1] = times[c]
                            c -= 1
                        }
                        times[c + 1] = v
                        a += 1
                    }
                    line_text(&line, 'median ')
                    var med = times[iters / 2]
                    line_num(&line, med / (1000 as u64), 10 as u64, 1)
                    line.bytes.push(46)
                    line_num(&line, (med % (1000 as u64)) / (100 as u64), 10 as u64, 1)
                    line_text(&line, '\tmin ')
                    var mn = times[0]
                    line_num(&line, mn / (1000 as u64), 10 as u64, 1)
                    line.bytes.push(46)
                    line_num(&line, (mn % (1000 as u64)) / (100 as u64), 10 as u64, 1)
                    times.deinit()
                } else {
                    var r = render.webp_decode(&data[0] as anyptr, data.len() - 1, 256 * 1024 * 1024)
                    if r.ok {
                        line_text(&line, 'OK ')
                        line_num(&line, r.width as u64, 10 as u64, 1)
                        line.bytes.push(120)
                        line_num(&line, r.height as u64, 10 as u64, 1)
                        line.bytes.push(32)
                        u64 h = 0xcbf29ce484222325
                        var p = 0
                        var m = r.rgba.len()
                        for p < m {
                            h = (h ^ (r.rgba[p] as u64)) * (0x100000001b3 as u64)
                            p += 1
                        }
                        line_num(&line, h, 16 as u64, 16)
                        r.rgba.deinit()
                    } else if r.panicked {
                        line_text(&line, 'PANIC')
                    } else {
                        line_text(&line, 'ERR cannot decode the image: ')
                        line_text(&line, r.error)
                    }
                }
                data.deinit()
                line.bytes.push(10)
                libc.fwrite(&line.bytes[0] as anyptr, 1 as u64, line.bytes.len() as u64, out)
                line.bytes.deinit()
            }
            start = i + 1
        }
        i += 1
    }
    libc.fclose(out)
}
