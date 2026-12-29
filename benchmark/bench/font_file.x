mod bench

import allocator as ac
import libc

// Reads an installed CJK font file into bytes of its own. The candidate paths are in one place: CPUI-X does not
// scan the font files of the system.

pub fn bench_font_load_file(string path, ptr<vec<u8>> out_bytes):bool {
    var f = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if f == (0 as libc.fileptr) {
        return false
    }
    if libc.fseek(f, 0 as i64, libc.SEEK_END) != 0 {
        libc.fclose(f)
        return false
    }
    var len = libc.ftell(f)
    if len <= 0 {
        libc.fclose(f)
        return false
    }
    if libc.fseek(f, 0 as i64, libc.SEEK_SET) != 0 {
        libc.fclose(f)
        return false
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, len as int)
    var got = libc.fread(&data[0] as anyptr, 1 as u64, len as u64, f)
    libc.fclose(f)
    if got != (len as u64) {
        data.deinit()
        return false
    }
    *out_bytes = data
    return true
}

// Tried in order: macOS system Heiti/PingFang, then Windows Microsoft YaHei /
// SimSun. The first readable file is enough for the single-face Hello scene
// (it contains both Latin and CJK glyphs). Returns '' when none is available.
pub fn bench_hello_font_load(ptr<vec<u8>> out_bytes):string {
    var p = '/System/Library/Fonts/STHeiti Light.ttc'
    if bench_font_load_file(p, out_bytes) {
        return p
    }
    p = '/System/Library/Fonts/PingFang.ttc'
    if bench_font_load_file(p, out_bytes) {
        return p
    }
    p = 'C:/Windows/Fonts/msyh.ttc'
    if bench_font_load_file(p, out_bytes) {
        return p
    }
    p = 'C:/Windows/Fonts/msyh.ttf'
    if bench_font_load_file(p, out_bytes) {
        return p
    }
    p = 'C:/Windows/Fonts/simsun.ttc'
    if bench_font_load_file(p, out_bytes) {
        return p
    }
    return ''
}

// Linux has no one font for Latin, Arabic and Hebrew: Noto Sans is followed by the Noto Arabic and Hebrew faces, the
// ones fontconfig chains to it.
pub const BENCH_LINUX_SANS = '/usr/share/fonts/noto/NotoSans-Regular.ttf'
pub const BENCH_LINUX_ARABIC = '/usr/share/fonts/noto/NotoSansArabic-Regular.ttf'
pub const BENCH_LINUX_HEBREW = '/usr/share/fonts/noto/NotoSansHebrew-Regular.ttf'
