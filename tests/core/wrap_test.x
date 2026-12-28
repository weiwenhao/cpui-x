import allocator as ac
import cpui.src.core
import cpui.src.font.{text_metrics_t}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }

fn put_utf8(ptr<vec<u8>> out, int cp) {
    if cp < 0x80 {
        out.push(cp as u8)
    } else if cp < 0x800 {
        out.push((0xC0 | (cp >> 6)) as u8)
        out.push((0x80 | (cp & 0x3F)) as u8)
    } else if cp < 0x10000 {
        out.push((0xE0 | (cp >> 12)) as u8)
        out.push((0x80 | ((cp >> 6) & 0x3F)) as u8)
        out.push((0x80 | (cp & 0x3F)) as u8)
    } else {
        out.push((0xF0 | (cp >> 18)) as u8)
        out.push((0x80 | ((cp >> 12) & 0x3F)) as u8)
        out.push((0x80 | ((cp >> 6) & 0x3F)) as u8)
        out.push((0x80 | (cp & 0x3F)) as u8)
    }
}

// The table of class pairs the line breaker reads gives what the rules alone give, for strings
// of characters of every line break class.
fn test_break_pairs_match_rules() {
    [int; 78] pool = [0x61, 0x5A, 0x31, 0x39, 0x20, 0x20, 0x28, 0x29, 0x5B, 0x5D, 0x7B, 0x7D, 0x22, 0x27, 0x2D, 0x2C, 0x2E, 0x3B, 0x3A, 0x21, 0x3F, 0x2F, 0x25, 0x24, 0x23, 0x0A, 0x0D, 0x09, 0x5B57, 0x3041, 0x3002, 0x3001, 0x300C, 0x300D, 0xFF08, 0xFF09, 0x30FC, 0xAC00, 0xAC01, 0x1100, 0x1161, 0x11A8, 0x0E01, 0x0301, 0x200D, 0x200B, 0x00A0, 0x2060, 0x1F600, 0x1F44D, 0x1F3FB, 0x1F1E6, 0x1F1E8, 0x201C, 0x201D, 0x2018, 0x2019, 0x00AB, 0x00BB, 0x24B6, 0x00AD, 0x2013, 0x2014, 0x25CC, 0x05D0, 0x00A5, 0x00B0, 0x2024, 0x1B05, 0x1B44, 0x1B34, 0x0915, 0x094D, 0x2026, 0x30A1, 0xFE10, 0x2E3A, 0x1F46A]
    var n = 78
    var seed = 12345
    var mismatches = 0
    var k = 0
    for k < 4000 {
        var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
        seed = (seed * 1103515245 + 12345) % 2147483648
        var len = 1 + seed % 12
        var j = 0
        for j < len {
            seed = (seed * 1103515245 + 12345) % 2147483648
            put_utf8(&buf, pool[(seed / 7) % n])
            j += 1
        }
        var text = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
        var fast = core.text_wrap_breaks(text)
        var rules = core.text_wrap_breaks_by_rules(text)
        var same = fast.len() == rules.len()
        var i = 0
        for same && i < fast.len() {
            if fast[i] != rules[i] { same = false }
            i += 1
        }
        if !same { mismatches += 1 }
        fast.deinit()
        rules.deinit()
        text.deinit()
        buf.deinit()
        k += 1
    }
    check(mismatches == 0, 'line break pair table agrees with the rules')
}

fn main() {
    test_break_pairs_match_rules()
    check(core.line_advance(10.0, 10.0) == 15.0 && core.line_advance(20.0, 10.0) == 20.0, 'line_advance max/size')
    var m = text_metrics_t{ascent: 10.2, descent: 3.1, cell: 8.0}
    var lb = core.line_box_new(m, 14.0, false, 0.0)
    check(lb.glyphs == 14.0 && lb.line == 14.0 && lb.advance == 21.0, 'LineBox new from metrics')
    check(lb.height(1) == 14.0 && lb.height(3) == 56.0, 'LineBox height')
    check(near(lb.glyph_top(), 0.0) && lb.overflow() == 0.0, 'glyph_top/overflow')
    var lb2 = core.line_box_new(m, 14.0, true, 20.0)
    check(lb2.line == 20.0 && lb2.advance == 20.0, 'LineBox fixed line height')
    check(core.wrap_align_offset(core.ALIGN_CENTER, 10.0, false) == 5.0, 'align_offset center')
    check(core.wrap_align_offset(core.ALIGN_END, 10.0, true) == 0.0 && core.wrap_align_offset(core.ALIGN_START, 10.0, true) == 10.0, 'align_offset rtl')
    println('core_wrap tests:', g_pass, 'passed,', g_fail, 'failed')
}
