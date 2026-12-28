import allocator as ac
import cpui.src.core
import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_KIND_CUSTOM, FONT_KIND_UI, FONT_PLATFORM_APPLE, FONT_PLATFORM_WEB, GENERIC_SANS_SERIF,
    OUTLINE_CMD_CLOSE, OUTLINE_CMD_LINE, OUTLINE_CMD_MOVE, OUTLINE_CMD_QUAD, font_catalog_count, font_catalog_find_name,
    font_catalog_find_path, font_catalog_find_styled, font_catalog_new, font_catalog_resolve_spec, font_set_default,
    font_sfnt_advance, font_sfnt_class_index, font_sfnt_coverage_index, font_sfnt_face_metrics,
    font_sfnt_gdef_glyph_class, font_sfnt_glyph, font_sfnt_glyph_commands, font_sfnt_glyph_props, font_sfnt_metrics,
    font_sfnt_open, font_sfnt_outline, font_sfnt_outline_metrics, font_spec_bytes, font_spec_generic, font_spec_name,
    font_spec_path, font_stack_proportional, font_str_char, font_str_concat, font_system_load_catalog,
    font_system_shaping_t, font_system_t, shaper_glyph_info_t, shaper_settings_t,
}
import cpui.src.render as r
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.0002 as f32) }

// ---------------------------------------------------------------------------
// Tiny synthetic TrueType builder ported from cpui-render/src/text/test_font.rs
// (sfnt directory, OS/2, cmap 4/12, glyf/loca, head/hhea/hmtx/maxp/name/post).

pub type test_glyph_t = struct {
    int cp
    int advance
    bool has_rect
    int y1
    int shape
    int comp_gid
    int dx
    int dy
}

pub type test_table_t = struct {
    string tag
    vec<u8> data
}

pub type test_kern_t = struct {
    int left
    int right
    int value
}

fn t_u16(ptr<vec<u8>> out, int v):void {
    (*out).push(((v >> 8) & 255) as u8)
    (*out).push((v & 255) as u8)
}

fn t_u32(ptr<vec<u8>> out, int v):void {
    (*out).push(((v >> 24) & 255) as u8)
    (*out).push(((v >> 16) & 255) as u8)
    (*out).push(((v >> 8) & 255) as u8)
    (*out).push((v & 255) as u8)
}

fn t_bytes(ptr<vec<u8>> out, string s):void {
    var i = 0
    for i < s.len() {
        (*out).push(s[i])
        i += 1
    }
}

fn t_zeros(ptr<vec<u8>> out, int n):void {
    var i = 0
    for i < n {
        (*out).push(0)
        i += 1
    }
}

fn t_checksum(vec<u8> data):int {
    var sum = 0
    var i = 0
    for i < data.len() {
        var j = 0
        var word = 0
        for j < 4 {
            word = word << 8
            if i + j < data.len() { word = word | (data[i + j] as int) }
            j += 1
        }
        sum = (sum + word) & 0xffffffff
        i += 4
    }
    return sum
}

fn t_os2(ptr<vec<u8>> out, int weight, bool bold, bool italic, bool heights):void {
    var version = 1
    if heights { version = 4 }
    t_u16(out, version)
    t_u16(out, 500)
    t_u16(out, weight)
    t_u16(out, 5)
    t_u16(out, 0)
    t_u16(out, 650)
    t_u16(out, 600)
    t_u16(out, 0)
    t_u16(out, 75)
    t_u16(out, 650)
    t_u16(out, 600)
    t_u16(out, 0)
    t_u16(out, 350)
    t_u16(out, 50)
    t_u16(out, 250)
    t_u16(out, 0)
    t_zeros(out, 10)
    t_zeros(out, 16)
    t_bytes(out, 'CPUI')
    var selection = 0
    if bold { selection = selection | 0x20 }
    if italic { selection = selection | 1 }
    if !bold && !italic { selection = selection | 0x40 }
    t_u16(out, selection)
    t_u16(out, 0xffff)
    t_u16(out, 0)
    t_u16(out, 800)
    t_u16(out, -200)
    t_u16(out, 0)
    t_u16(out, 800)
    t_u16(out, 200)
    t_u32(out, 1)
    t_u32(out, 0)
    if heights {
        t_u16(out, 500)
        t_u16(out, 700)
        t_u16(out, 0)
        t_u16(out, 32)
        t_u16(out, 1)
    }
}

fn t_cmap4(vec<test_glyph_t> glyphs):vec<u8> {
    var sub = vec<u8>.alloc(&ac.heap, 0, 0)
    var segments = glyphs.len() + 1
    var power = 1
    for power * 2 <= segments {
        power = power * 2
    }
    var selector = 0
    var p = power
    for p > 1 {
        p = p / 2
        selector += 1
    }
    t_u16(&sub, 4)
    t_u16(&sub, 16 + 8 * segments)
    t_u16(&sub, 0)
    t_u16(&sub, 2 * segments)
    t_u16(&sub, 2 * power)
    t_u16(&sub, selector)
    t_u16(&sub, 2 * segments - 2 * power)
    var i = 0
    for i < glyphs.len() {
        t_u16(&sub, glyphs[i].cp)
        i += 1
    }
    t_u16(&sub, 0xffff)
    t_u16(&sub, 0)
    i = 0
    for i < glyphs.len() {
        t_u16(&sub, glyphs[i].cp)
        i += 1
    }
    t_u16(&sub, 0xffff)
    i = 0
    for i < glyphs.len() {
        t_u16(&sub, (i + 1 - glyphs[i].cp) & 0xffff)
        i += 1
    }
    t_u16(&sub, 1)
    i = 0
    for i < segments {
        t_u16(&sub, 0)
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 0)
    t_u16(&out, 1)
    t_u16(&out, 3)
    t_u16(&out, 1)
    t_u32(&out, 12)
    i = 0
    for i < sub.len() {
        out.push(sub[i])
        i += 1
    }
    sub.deinit()
    return out
}

fn t_cmap12(vec<test_glyph_t> glyphs):vec<u8> {
    var sub = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&sub, 12)
    t_u16(&sub, 0)
    t_u32(&sub, 16 + 12 * glyphs.len())
    t_u32(&sub, 0)
    t_u32(&sub, glyphs.len())
    var i = 0
    for i < glyphs.len() {
        t_u32(&sub, glyphs[i].cp)
        t_u32(&sub, glyphs[i].cp)
        t_u32(&sub, i + 1)
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 0)
    t_u16(&out, 1)
    t_u16(&out, 3)
    t_u16(&out, 10)
    t_u32(&out, 12)
    i = 0
    for i < sub.len() {
        out.push(sub[i])
        i += 1
    }
    sub.deinit()
    return out
}

fn t_name(string family, string subfamily, string postscript):vec<u8> {
    var values = vec<string>.alloc(&ac.heap, '', 0)
    values.push(family)
    values.push(subfamily)
    var full = font_str_concat(family, font_str_concat(' ', subfamily))
    values.push(full)
    values.push(postscript)
    values.push(family)
    values.push(subfamily)
    [int; 6] ids = [1, 2, 4, 6, 16, 17]
    var records = vec<u8>.alloc(&ac.heap, 0, 0)
    var storage = vec<u8>.alloc(&ac.heap, 0, 0)
    var offset = 0
    var i = 0
    for i < 6 {
        var s = values[i]
        t_u16(&records, 3)
        t_u16(&records, 1)
        t_u16(&records, 0x0409)
        t_u16(&records, ids[i])
        t_u16(&records, s.len() * 2)
        t_u16(&records, offset)
        offset += s.len() * 2
        var j = 0
        for j < s.len() {
            storage.push(0)
            storage.push(s[j])
            j += 1
        }
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 0)
    t_u16(&out, 6)
    t_u16(&out, 6 + 12 * 6)
    i = 0
    for i < records.len() {
        out.push(records[i])
        i += 1
    }
    i = 0
    for i < storage.len() {
        out.push(storage[i])
        i += 1
    }
    records.deinit()
    storage.deinit()
    return out
}

fn t_head(bool bold, bool italic):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u32(&out, 0x00010000)
    t_u32(&out, 0x00010000)
    t_u32(&out, 0)
    t_u32(&out, 0x5f0f3cf5)
    t_u16(&out, 3)
    t_u16(&out, 1000)
    t_zeros(&out, 16)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 1000)
    t_u16(&out, 1000)
    var style = 0
    if bold { style = style | 1 }
    if italic { style = style | 2 }
    t_u16(&out, style)
    t_u16(&out, 8)
    t_u16(&out, 2)
    t_u16(&out, 0)
    t_u16(&out, 0)
    return out
}

fn t_hhea(int glyphs, int max_advance):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u32(&out, 0x00010000)
    t_u16(&out, 800)
    t_u16(&out, -200)
    t_u16(&out, 0)
    t_u16(&out, max_advance)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, max_advance)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_zeros(&out, 8)
    t_u16(&out, 0)
    t_u16(&out, glyphs)
    return out
}

fn t_maxp(int glyphs, bool outlines):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u32(&out, 0x00010000)
    t_u16(&out, glyphs)
    var points = 0
    var contours = 0
    if outlines {
        points = 4
        contours = 1
    }
    t_u16(&out, points)
    t_u16(&out, contours)
    t_zeros(&out, 22)
    return out
}

fn t_hmtx(vec<test_glyph_t> glyphs):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 500)
    t_u16(&out, 0)
    var i = 0
    for i < glyphs.len() {
        t_u16(&out, glyphs[i].advance)
        t_u16(&out, 0)
        i += 1
    }
    return out
}

fn t_glyph_rect(ptr<vec<u8>> glyf, int y1):void {
    t_u16(glyf, 1)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, 450)
    t_u16(glyf, y1)
    t_u16(glyf, 3)
    t_u16(glyf, 0)
    (*glyf).push(1)
    (*glyf).push(1)
    (*glyf).push(1)
    (*glyf).push(1)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, 450)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, y1)
    t_u16(glyf, 0)
    t_u16(glyf, -y1)
}

// Simple quadratic glyph: (0,0) on, (100,500) off, (400,500) off, (500,0) on.
// Contour conversion must emit Move, Quad(ctrl1, implied midpoint), Quad(ctrl2, end), Close.
fn t_glyph_quad(ptr<vec<u8>> glyf):void {
    t_u16(glyf, 1)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, 500)
    t_u16(glyf, 500)
    t_u16(glyf, 3)
    t_u16(glyf, 0)
    (*glyf).push(1)
    (*glyf).push(0)
    (*glyf).push(0)
    (*glyf).push(1)
    t_u16(glyf, 0)
    t_u16(glyf, 100)
    t_u16(glyf, 300)
    t_u16(glyf, 100)
    t_u16(glyf, 0)
    t_u16(glyf, 500)
    t_u16(glyf, 0)
    t_u16(glyf, -500)
}

// Composite glyph referencing `comp_gid`. When `scale` is set a 0.5 uniform
// scale (F2Dot14 0x2000) is applied before the (dx,dy) translation.
fn t_glyph_composite(ptr<vec<u8>> glyf, int comp_gid, int dx, int dy, bool scale):void {
    t_u16(glyf, -1)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, 1000)
    t_u16(glyf, 1000)
    var flags = 3
    if scale { flags = flags | 8 }
    t_u16(glyf, flags)
    t_u16(glyf, comp_gid)
    t_u16(glyf, dx)
    t_u16(glyf, dy)
    if scale { t_u16(glyf, 0x2000) }
}

// Rectangle 200x200 with a collinear point, encoded with short/same deltas and
// the REPEAT flag: flags [0x31, 0x3B repeat=1, 0x35, 0x23].
fn t_glyph_flags(ptr<vec<u8>> glyf):void {
    t_u16(glyf, 1)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, 200)
    t_u16(glyf, 200)
    t_u16(glyf, 4)
    t_u16(glyf, 0)
    (*glyf).push(0x31)
    (*glyf).push(0x3b)
    (*glyf).push(1)
    (*glyf).push(0x35)
    (*glyf).push(0x23)
    // x: p1 +100, p2 +100 (repeat), p4 -200.
    (*glyf).push(100)
    (*glyf).push(100)
    (*glyf).push(200)
    // y: p3 +200.
    (*glyf).push(200)
}

// All three contour points are off-curve; the start is the implied midpoint
// of the last and first points, producing three quadratic segments.
fn t_glyph_all_off(ptr<vec<u8>> glyf):void {
    t_u16(glyf, 1)
    t_u16(glyf, 0)
    t_u16(glyf, 0)
    t_u16(glyf, 200)
    t_u16(glyf, 400)
    t_u16(glyf, 2)
    t_u16(glyf, 0)
    (*glyf).push(0)
    (*glyf).push(0)
    (*glyf).push(0)
    t_u16(glyf, 0)
    t_u16(glyf, 200)
    t_u16(glyf, -200)
    t_u16(glyf, 0)
    t_u16(glyf, 200)
    t_u16(glyf, 200)
}

fn t_kern(vec<test_kern_t> pairs):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 0)
    t_u16(&out, 1)
    var n = pairs.len()
    var power = 1
    for power * 2 <= n {
        power = power * 2
    }
    var selector = 0
    var p = power
    for p > 1 {
        p = p / 2
        selector += 1
    }
    t_u16(&out, 0)
    t_u16(&out, 14 + 6 * n)
    t_u16(&out, 1)
    t_u16(&out, n)
    t_u16(&out, 6 * power)
    t_u16(&out, selector)
    t_u16(&out, 6 * n - 6 * power)
    var i = 0
    for i < n {
        t_u16(&out, pairs[i].left)
        t_u16(&out, pairs[i].right)
        t_u16(&out, pairs[i].value)
        i += 1
    }
    return out
}

fn t_gpos_script():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_bytes(&out, 'DFLT')
    t_u16(&out, 8)
    t_u16(&out, 4)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 0xffff)
    t_u16(&out, 1)
    t_u16(&out, 0)
    return out
}

fn t_gpos_script_marks():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_bytes(&out, 'DFLT')
    t_u16(&out, 8)
    t_u16(&out, 4)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 0xffff)
    t_u16(&out, 2)
    t_u16(&out, 0)
    t_u16(&out, 1)
    return out
}

fn t_gpos_feature():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_bytes(&out, 'kern')
    t_u16(&out, 8)
    t_u16(&out, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    return out
}

fn t_gpos_pair1_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 12)
    t_u16(&out, 4)
    t_u16(&out, 0)
    t_u16(&out, 1)
    t_u16(&out, 18)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, 2)
    t_u16(&out, -80)
    t_u16(&out, 3)
    t_u16(&out, -25)
    return out
}

fn t_gpos_pair1_sub_alt():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 12)
    t_u16(&out, 4)
    t_u16(&out, 0)
    t_u16(&out, 1)
    t_u16(&out, 18)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, -40)
    return out
}

fn t_gpos_pair2_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 2)
    t_u16(&out, 28)
    t_u16(&out, 4)
    t_u16(&out, 0)
    t_u16(&out, 34)
    t_u16(&out, 42)
    t_u16(&out, 2)
    t_u16(&out, 3)
    // class1Records start immediately after the 16-byte header.
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, -120)
    t_u16(&out, -30)
    // coverage at 28
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    // classDef1 at 34
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    // classDef2 at 42
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, 2)
    t_u16(&out, 1)
    t_u16(&out, 2)
    return out
}

fn t_gpos_pair_place_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 12)
    t_u16(&out, 7)
    t_u16(&out, 3)
    t_u16(&out, 1)
    t_u16(&out, 18)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, 20)
    t_u16(&out, -10)
    t_u16(&out, -80)
    t_u16(&out, 5)
    t_u16(&out, 6)
    return out
}

fn t_mark_base_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 12)
    t_u16(&out, 20)
    t_u16(&out, 1)
    t_u16(&out, 26)
    t_u16(&out, 48)
    // mark coverage: glyphs 2,3
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, 2)
    t_u16(&out, 3)
    // base coverage: glyph 1
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    // markArray
    t_u16(&out, 2)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 0)
    t_u16(&out, 16)
    t_u16(&out, 1)
    t_u16(&out, 100)
    t_u16(&out, 600)
    t_u16(&out, 1)
    t_u16(&out, 50)
    t_u16(&out, 700)
    // baseArray
    t_u16(&out, 1)
    t_u16(&out, 4)
    t_u16(&out, 1)
    t_u16(&out, 300)
    t_u16(&out, 500)
    return out
}

fn t_mark_mark_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 12)
    t_u16(&out, 18)
    t_u16(&out, 1)
    t_u16(&out, 24)
    t_u16(&out, 36)
    // mark1 coverage: glyph 3
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 3)
    // mark2 coverage: glyph 2
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 2)
    // mark1Array
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 6)
    t_u16(&out, 1)
    t_u16(&out, 80)
    t_u16(&out, 650)
    // mark2Array
    t_u16(&out, 1)
    t_u16(&out, 4)
    t_u16(&out, 1)
    t_u16(&out, 100)
    t_u16(&out, 600)
    return out
}

fn t_gpos_marks():vec<u8> {
    var script = t_gpos_script_marks()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 2)
    t_bytes(&feature, 'mark')
    t_u16(&feature, 14)
    t_bytes(&feature, 'mkmk')
    t_u16(&feature, 20)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 1)
    var mb = t_mark_base_sub()
    var mm = t_mark_mark_sub()
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 2)
    t_u16(&lookup, 6)
    t_u16(&lookup, 72)
    t_u16(&lookup, 4)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var i = 0
    for i < mb.len() {
        lookup.push(mb[i])
        i += 1
    }
    t_u16(&lookup, 6)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    i = 0
    for i < mm.len() {
        lookup.push(mm[i])
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 32)
    t_u16(&out, 58)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gpos_scripts():vec<u8> {
    var script = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&script, 2)
    t_bytes(&script, 'DFLT')
    t_u16(&script, 14)
    t_bytes(&script, 'latn')
    t_u16(&script, 26)
    t_u16(&script, 4)
    t_u16(&script, 0)
    t_u16(&script, 0)
    t_u16(&script, 0xffff)
    t_u16(&script, 1)
    t_u16(&script, 0)
    t_u16(&script, 4)
    t_u16(&script, 0)
    t_u16(&script, 0)
    t_u16(&script, 0xffff)
    t_u16(&script, 1)
    t_u16(&script, 1)
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 2)
    t_bytes(&feature, 'kern')
    t_u16(&feature, 14)
    t_bytes(&feature, 'kern')
    t_u16(&feature, 20)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 1)
    var sub0 = t_gpos_pair1_sub()
    var sub1 = t_gpos_pair1_sub_alt()
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 2)
    t_u16(&lookup, 6)
    t_u16(&lookup, 42)
    t_u16(&lookup, 2)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var i = 0
    for i < sub0.len() {
        lookup.push(sub0[i])
        i += 1
    }
    t_u16(&lookup, 2)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    i = 0
    for i < sub1.len() {
        lookup.push(sub1[i])
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 48)
    t_u16(&out, 74)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gpos(vec<u8> sub):vec<u8> {
    var script = t_gpos_script()
    var feature = t_gpos_feature()
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 4)
    t_u16(&lookup, 2)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var si = 0
    for si < sub.len() {
        lookup.push(sub[si])
        si += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    var i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gsub_feature():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_bytes(&out, 'liga')
    t_u16(&out, 8)
    t_u16(&out, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    return out
}

fn t_gsub_liga_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 8)
    t_u16(&out, 1)
    t_u16(&out, 14)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 4)
    t_u16(&out, 3)
    t_u16(&out, 2)
    t_u16(&out, 2)
    return out
}

fn t_gsub(vec<u8> sub):vec<u8> {
    var script = t_gpos_script()
    var feature = t_gsub_feature()
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 4)
    t_u16(&lookup, 4)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var si = 0
    for si < sub.len() {
        lookup.push(sub[si])
        si += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    var i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gsub_single_sub2(vec<int> glyphs, vec<int> subs):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    var n = glyphs.len()
    t_u16(&out, 2)
    t_u16(&out, 6 + 2 * n)
    t_u16(&out, n)
    var i = 0
    for i < n {
        t_u16(&out, subs[i])
        i += 1
    }
    t_u16(&out, 1)
    t_u16(&out, n)
    i = 0
    for i < n {
        t_u16(&out, glyphs[i])
        i += 1
    }
    return out
}

fn t_gsub_lookup1(ptr<vec<u8>> lookup, vec<u8> sub):void {
    t_u16(lookup, 1)
    t_u16(lookup, 0)
    t_u16(lookup, 1)
    t_u16(lookup, 8)
    var j = 0
    for j < sub.len() {
        (*lookup).push(sub[j])
        j += 1
    }
}

fn t_gsub_arabic():vec<u8> {
    var script = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&script, 1)
    t_bytes(&script, 'arab')
    t_u16(&script, 8)
    t_u16(&script, 4)
    t_u16(&script, 0)
    t_u16(&script, 0)
    t_u16(&script, 0xffff)
    t_u16(&script, 4)
    t_u16(&script, 0)
    t_u16(&script, 1)
    t_u16(&script, 2)
    t_u16(&script, 3)

    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 4)
    t_bytes(&feature, 'isol')
    t_u16(&feature, 26)
    t_bytes(&feature, 'fina')
    t_u16(&feature, 32)
    t_bytes(&feature, 'medi')
    t_u16(&feature, 38)
    t_bytes(&feature, 'init')
    t_u16(&feature, 44)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 2)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 3)

    var cov3 = vec<int>.alloc(&ac.heap, 0, 0)
    cov3.push(1)
    cov3.push(2)
    cov3.push(3)
    var s_isol = vec<int>.alloc(&ac.heap, 0, 0)
    s_isol.push(4)
    s_isol.push(6)
    s_isol.push(10)
    var s_fina = vec<int>.alloc(&ac.heap, 0, 0)
    s_fina.push(5)
    s_fina.push(7)
    s_fina.push(11)
    var cov2 = vec<int>.alloc(&ac.heap, 0, 0)
    cov2.push(2)
    cov2.push(3)
    var s_medi = vec<int>.alloc(&ac.heap, 0, 0)
    s_medi.push(8)
    s_medi.push(12)
    var s_init = vec<int>.alloc(&ac.heap, 0, 0)
    s_init.push(9)
    s_init.push(13)
    var sub_isol = t_gsub_single_sub2(cov3, s_isol)
    var sub_fina = t_gsub_single_sub2(cov3, s_fina)
    var sub_medi = t_gsub_single_sub2(cov2, s_medi)
    var sub_init = t_gsub_single_sub2(cov2, s_init)

    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 4)
    t_u16(&lookup, 10)
    t_u16(&lookup, 40)
    t_u16(&lookup, 70)
    t_u16(&lookup, 96)
    t_gsub_lookup1(&lookup, sub_isol)
    t_gsub_lookup1(&lookup, sub_fina)
    t_gsub_lookup1(&lookup, sub_medi)
    t_gsub_lookup1(&lookup, sub_init)
    var i = 0
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 36)
    t_u16(&out, 86)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gsub_custom(string tag, int ltype, vec<u8> sub):vec<u8> {
    var script = t_gpos_script()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 1)
    t_bytes(&feature, tag)
    t_u16(&feature, 8)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 4)
    t_u16(&lookup, ltype)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var i = 0
    for i < sub.len() {
        lookup.push(sub[i])
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gsub_custom_flags(string tag, int ltype, int flags, int mark_set, vec<u8> sub):vec<u8> {
    var script = t_gpos_script()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 1)
    t_bytes(&feature, tag)
    t_u16(&feature, 8)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 4)
    var has_set = (flags & 0x10) != 0
    t_u16(&lookup, ltype)
    t_u16(&lookup, flags)
    t_u16(&lookup, 1)
    if has_set {
        t_u16(&lookup, 10)
        t_u16(&lookup, mark_set)
    } else {
        t_u16(&lookup, 8)
    }
    var i = 0
    for i < sub.len() {
        lookup.push(sub[i])
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gdef_flag(bool with_sets):vec<u8> {
    var cd = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&cd, 2)
    t_u16(&cd, 3)
    t_u16(&cd, 1)
    t_u16(&cd, 2)
    t_u16(&cd, 1)
    t_u16(&cd, 3)
    t_u16(&cd, 3)
    t_u16(&cd, 2)
    t_u16(&cd, 4)
    t_u16(&cd, 5)
    t_u16(&cd, 3)
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    if with_sets {
        t_u16(&out, 1)
        t_u16(&out, 2)
        t_u16(&out, 14)
        t_u16(&out, 0)
        t_u16(&out, 0)
        t_u16(&out, 0)
        t_u16(&out, 36)
    } else {
        t_u16(&out, 1)
        t_u16(&out, 0)
        t_u16(&out, 12)
        t_u16(&out, 0)
        t_u16(&out, 0)
        t_u16(&out, 0)
    }
    var i = 0
    for i < cd.len() {
        out.push(cd[i])
        i += 1
    }
    if with_sets {
        t_u16(&out, 1)
        t_u16(&out, 1)
        t_u32(&out, 8)
        t_u16(&out, 1)
        t_u16(&out, 1)
        t_u16(&out, 4)
    }
    return out
}

fn t_gdef_kern_flag():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 12)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 2)
    t_u16(&out, 2)
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, 1)
    t_u16(&out, 3)
    t_u16(&out, 3)
    t_u16(&out, 3)
    return out
}

fn t_gpos_custom_flags(string tag, int ltype, int flags, int mark_set, vec<u8> sub):vec<u8> {
    var script = t_gpos_script()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 1)
    t_bytes(&feature, tag)
    t_u16(&feature, 8)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 4)
    var has_set = (flags & 0x10) != 0
    t_u16(&lookup, ltype)
    t_u16(&lookup, flags)
    t_u16(&lookup, 1)
    if has_set {
        t_u16(&lookup, 10)
        t_u16(&lookup, mark_set)
    } else {
        t_u16(&lookup, 8)
    }
    var i = 0
    for i < sub.len() {
        lookup.push(sub[i])
        i += 1
    }
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gpos_single1_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 8)
    t_u16(&out, 4)
    t_u16(&out, -40)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    return out
}

fn t_gpos_single2_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 2)
    t_u16(&out, 12)
    t_u16(&out, 4)
    t_u16(&out, 2)
    t_u16(&out, -40)
    t_u16(&out, -60)
    t_u16(&out, 1)
    t_u16(&out, 2)
    t_u16(&out, 1)
    t_u16(&out, 2)
    return out
}

fn t_gsub_context3():vec<u8> {
    var cov1 = vec<int>.alloc(&ac.heap, 0, 0)
    cov1.push(2)
    var rep1 = vec<int>.alloc(&ac.heap, 0, 0)
    rep1.push(4)
    var single = t_gsub_single_sub2(cov1, rep1)
    var ctx = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&ctx, 3)
    t_u16(&ctx, 2)
    t_u16(&ctx, 1)
    t_u16(&ctx, 14)
    t_u16(&ctx, 20)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 2)
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 2)
    t_u16(&lookup, 6)
    t_u16(&lookup, 40)
    t_u16(&lookup, 5)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var i = 0
    for i < ctx.len() {
        lookup.push(ctx[i])
        i += 1
    }
    t_u16(&lookup, 1)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    i = 0
    for i < single.len() {
        lookup.push(single[i])
        i += 1
    }
    var script = t_gpos_script()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 1)
    t_bytes(&feature, 'calt')
    t_u16(&feature, 8)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gsub_chain3():vec<u8> {
    var cov1 = vec<int>.alloc(&ac.heap, 0, 0)
    cov1.push(2)
    var rep1 = vec<int>.alloc(&ac.heap, 0, 0)
    rep1.push(4)
    var single = t_gsub_single_sub2(cov1, rep1)
    var ctx = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&ctx, 3)
    t_u16(&ctx, 1)
    t_u16(&ctx, 20)
    t_u16(&ctx, 1)
    t_u16(&ctx, 26)
    t_u16(&ctx, 1)
    t_u16(&ctx, 32)
    t_u16(&ctx, 1)
    t_u16(&ctx, 0)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 2)
    t_u16(&ctx, 1)
    t_u16(&ctx, 1)
    t_u16(&ctx, 3)
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 2)
    t_u16(&lookup, 6)
    t_u16(&lookup, 52)
    t_u16(&lookup, 6)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var i = 0
    for i < ctx.len() {
        lookup.push(ctx[i])
        i += 1
    }
    t_u16(&lookup, 1)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    i = 0
    for i < single.len() {
        lookup.push(single[i])
        i += 1
    }
    var script = t_gpos_script()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 1)
    t_bytes(&feature, 'calt')
    t_u16(&feature, 8)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 0)
    t_u16(&out, 10)
    t_u16(&out, 30)
    t_u16(&out, 44)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}

fn t_gsub_context1():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1); t_u16(&out, 22); t_u16(&out, 1); t_u16(&out, 8)
    t_u16(&out, 1); t_u16(&out, 4)
    t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 1)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1)
    return out
}
fn t_gsub_context2():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 2); t_u16(&out, 44); t_u16(&out, 28); t_u16(&out, 3); t_u16(&out, 0); t_u16(&out, 14); t_u16(&out, 0)
    t_u16(&out, 1); t_u16(&out, 4)
    t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 1)
    t_u16(&out, 2); t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 2); t_u16(&out, 2); t_u16(&out, 2)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1)
    return out
}
fn t_gsub_chain1():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1); t_u16(&out, 28); t_u16(&out, 1); t_u16(&out, 8)
    t_u16(&out, 1); t_u16(&out, 4)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 3); t_u16(&out, 1); t_u16(&out, 0); t_u16(&out, 1)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 2)
    return out
}
fn t_gsub_chain2():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 2); t_u16(&out, 66); t_u16(&out, 36); t_u16(&out, 46); t_u16(&out, 56); t_u16(&out, 2); t_u16(&out, 0); t_u16(&out, 16)
    t_u16(&out, 1); t_u16(&out, 4)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 0); t_u16(&out, 1)
    t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1)
    t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 2); t_u16(&out, 2); t_u16(&out, 1)
    t_u16(&out, 2); t_u16(&out, 1); t_u16(&out, 3); t_u16(&out, 3); t_u16(&out, 2)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 2)
    return out
}
fn t_gsub_reverse8():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1); t_u16(&out, 16)
    t_u16(&out, 1); t_u16(&out, 22); t_u16(&out, 1); t_u16(&out, 28)
    t_u16(&out, 1); t_u16(&out, 4)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 2)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 1)
    t_u16(&out, 1); t_u16(&out, 1); t_u16(&out, 3)
    return out
}

fn t_gsub_with_nested(string tag, int ltype, vec<u8> ctx):vec<u8> {
    var cov1 = vec<int>.alloc(&ac.heap, 0, 0)
    cov1.push(2)
    var rep1 = vec<int>.alloc(&ac.heap, 0, 0)
    rep1.push(4)
    var single = t_gsub_single_sub2(cov1, rep1)
    var lookup = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&lookup, 2)
    t_u16(&lookup, 6)
    t_u16(&lookup, 14 + ctx.len())
    t_u16(&lookup, ltype)
    t_u16(&lookup, 0)
    t_u16(&lookup, 1)
    t_u16(&lookup, 8)
    var i = 0
    for i < ctx.len() {
        lookup.push(ctx[i])
        i += 1
    }
    t_u16(&lookup, 1); t_u16(&lookup, 0); t_u16(&lookup, 1); t_u16(&lookup, 8)
    i = 0
    for i < single.len() {
        lookup.push(single[i])
        i += 1
    }
    var script = t_gpos_script()
    var feature = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&feature, 1)
    t_bytes(&feature, tag)
    t_u16(&feature, 8)
    t_u16(&feature, 0)
    t_u16(&feature, 1)
    t_u16(&feature, 0)
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1); t_u16(&out, 0); t_u16(&out, 10); t_u16(&out, 30); t_u16(&out, 44)
    i = 0
    for i < script.len() {
        out.push(script[i])
        i += 1
    }
    i = 0
    for i < feature.len() {
        out.push(feature[i])
        i += 1
    }
    i = 0
    for i < lookup.len() {
        out.push(lookup[i])
        i += 1
    }
    return out
}
fn t_gsub_multiple_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 14)
    t_u16(&out, 1)
    t_u16(&out, 8)
    t_u16(&out, 2)
    t_u16(&out, 2)
    t_u16(&out, 3)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    return out
}

fn t_gsub_alt_sub():vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&out, 1)
    t_u16(&out, 14)
    t_u16(&out, 1)
    t_u16(&out, 8)
    t_u16(&out, 2)
    t_u16(&out, 2)
    t_u16(&out, 3)
    t_u16(&out, 1)
    t_u16(&out, 1)
    t_u16(&out, 1)
    return out
}

fn t_post(bool fixed_pitch):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u32(&out, 0x00030000)
    t_u32(&out, 0)
    t_u16(&out, 0)
    t_u16(&out, 0)
    var fp = 0
    if fixed_pitch { fp = 1 }
    t_u32(&out, fp)
    t_u32(&out, 0)
    t_u32(&out, 0)
    t_u32(&out, 0)
    t_u32(&out, 0)
    return out
}

fn t_build_font(string family, string subfamily, string postscript, int weight, bool italic, vec<test_glyph_t> glyphs, bool cmap12, bool os2_heights, bool fixed_pitch, bool weight_axis, int shaping):vec<u8> {
    var count = glyphs.len() + 1
    var max_advance = 500
    var any_rect = false
    var i = 0
    for i < glyphs.len() {
        if glyphs[i].advance > max_advance { max_advance = glyphs[i].advance }
        if glyphs[i].has_rect || glyphs[i].shape != 0 { any_rect = true }
        i += 1
    }
    var bold = weight >= 600

    var os2 = vec<u8>.alloc(&ac.heap, 0, 0)
    t_os2(&os2, weight, bold, italic, os2_heights)
    var cmap = vec<u8>.alloc(&ac.heap, 0, 0)
    if cmap12 {
        cmap = t_cmap12(glyphs)
    } else {
        cmap = t_cmap4(glyphs)
    }
    var glyf = vec<u8>.alloc(&ac.heap, 0, 0)
    var loca = vec<u8>.alloc(&ac.heap, 0, 0)
    // .notdef is empty: its start and end offsets are both 0.
    t_u16(&loca, 0)
    t_u16(&loca, 0)
    i = 0
    for i < glyphs.len() {
        if glyphs[i].shape == 1 {
            t_glyph_quad(&glyf)
        } else if glyphs[i].shape == 2 {
            t_glyph_composite(&glyf, glyphs[i].comp_gid, glyphs[i].dx, glyphs[i].dy, false)
        } else if glyphs[i].shape == 3 {
            t_glyph_composite(&glyf, glyphs[i].comp_gid, glyphs[i].dx, glyphs[i].dy, true)
        } else if glyphs[i].shape == 4 {
            t_glyph_flags(&glyf)
        } else if glyphs[i].shape == 5 {
            t_glyph_all_off(&glyf)
        } else if glyphs[i].has_rect {
            t_glyph_rect(&glyf, glyphs[i].y1)
        }
        // Short loca stores offsets in two-byte units: glyph data is padded.
        if (glyf.len() % 2) != 0 { glyf.push(0) }
        t_u16(&loca, glyf.len() / 2)
        i += 1
    }
    var head = t_head(bold, italic)
    var hhea = t_hhea(count, max_advance)
    var hmtx = t_hmtx(glyphs)
    var maxp = t_maxp(count, any_rect)
    var name = t_name(family, subfamily, postscript)
    var post = t_post(fixed_pitch)

    var tables = vec<test_table_t>.alloc(&ac.heap, test_table_t{}, 0)
    if shaping == 5 || shaping == 9 || shaping == 10 || shaping == 11 || shaping == 12 || shaping == 13 || shaping == 14 || shaping == 15 || shaping == 17 || shaping == 18 || shaping == 19 || shaping == 20 || shaping == 21 {
        var gsub_tbl = vec<u8>.alloc(&ac.heap, 0, 0)
        if shaping == 9 {
            gsub_tbl = t_gsub_arabic()
        } else if shaping == 10 {
            var msub = t_gsub_multiple_sub()
            gsub_tbl = t_gsub_custom('ccmp', 2, msub)
        } else if shaping == 11 {
            var asub = t_gsub_alt_sub()
            gsub_tbl = t_gsub_custom('ccmp', 3, asub)
        } else if shaping == 12 {
            var flsub = t_gsub_liga_sub()
            gsub_tbl = t_gsub_custom_flags('liga', 4, 0x0008, 0, flsub)
        } else if shaping == 13 {
            var fssub = t_gsub_liga_sub()
            gsub_tbl = t_gsub_custom_flags('liga', 4, 0x0010, 0, fssub)
        } else if shaping == 14 {
            gsub_tbl = t_gsub_context3()
        } else if shaping == 15 {
            gsub_tbl = t_gsub_chain3()
        } else if shaping == 17 {
            gsub_tbl = t_gsub_with_nested('calt', 5, t_gsub_context1())
        } else if shaping == 18 {
            gsub_tbl = t_gsub_with_nested('calt', 5, t_gsub_context2())
        } else if shaping == 19 {
            gsub_tbl = t_gsub_with_nested('calt', 6, t_gsub_chain1())
        } else if shaping == 20 {
            gsub_tbl = t_gsub_with_nested('calt', 6, t_gsub_chain2())
        } else if shaping == 21 {
            gsub_tbl = t_gsub_custom('calt', 8, t_gsub_reverse8())
        } else {
            var glsub = t_gsub_liga_sub()
            gsub_tbl = t_gsub(glsub)
        }
        tables.push(test_table_t{tag: 'GSUB', data: gsub_tbl})
    }
    if shaping == 25 { tables.push(g_layout_table) }
    if shaping == 12 {
        var gd1 = t_gdef_flag(false)
        tables.push(test_table_t{tag: 'GDEF', data: gd1})
    } else if shaping == 13 {
        var gd2 = t_gdef_flag(true)
        tables.push(test_table_t{tag: 'GDEF', data: gd2})
    }
    if shaping == 16 {
        var ksub = t_gpos_pair1_sub()
        var ktbl = t_gpos_custom_flags('kern', 2, 0x0008, 0, ksub)
        tables.push(test_table_t{tag: 'GPOS', data: ktbl})
        var gdk = t_gdef_kern_flag()
        tables.push(test_table_t{tag: 'GDEF', data: gdk})
    }
    if shaping == 22 {
        var sp1sub = t_gpos_single1_sub()
        var sp1tbl = t_gpos_custom_flags('kern', 1, 0, 0, sp1sub)
        tables.push(test_table_t{tag: 'GPOS', data: sp1tbl})
    } else if shaping == 23 {
        var sp2sub = t_gpos_single2_sub()
        var sp2tbl = t_gpos_custom_flags('kern', 1, 0, 0, sp2sub)
        tables.push(test_table_t{tag: 'GPOS', data: sp2tbl})
    }
    if shaping == 2 || shaping == 3 || shaping == 4 || shaping == 6 || shaping == 7 || shaping == 8 {
        if shaping == 3 {
            var gp2 = t_gpos_pair2_sub()
            var gpos2 = t_gpos(gp2)
            tables.push(test_table_t{tag: 'GPOS', data: gpos2})
        } else if shaping == 6 {
            var gpp = t_gpos_pair_place_sub()
            var gposp = t_gpos(gpp)
            tables.push(test_table_t{tag: 'GPOS', data: gposp})
        } else if shaping == 7 {
            var gposm = t_gpos_marks()
            tables.push(test_table_t{tag: 'GPOS', data: gposm})
        } else if shaping == 8 {
            var gposs = t_gpos_scripts()
            tables.push(test_table_t{tag: 'GPOS', data: gposs})
        } else {
            var gp1 = t_gpos_pair1_sub()
            var gpos1 = t_gpos(gp1)
            tables.push(test_table_t{tag: 'GPOS', data: gpos1})
        }
    }
    tables.push(test_table_t{tag: 'OS/2', data: os2})
    tables.push(test_table_t{tag: 'cmap', data: cmap})
    if weight_axis {
        var fvar = vec<u8>.alloc(&ac.heap, 0, 0)
        t_u16(&fvar, 1)
        t_u16(&fvar, 0)
        t_u16(&fvar, 16)
        t_u16(&fvar, 2)
        t_u16(&fvar, 1)
        t_u16(&fvar, 20)
        t_u16(&fvar, 0)
        t_u16(&fvar, 8)
        t_bytes(&fvar, 'wght')
        t_u32(&fvar, 100 << 16)
        t_u32(&fvar, 400 << 16)
        t_u32(&fvar, 900 << 16)
        t_u16(&fvar, 0)
        t_u16(&fvar, 256)
        tables.push(test_table_t{tag: 'fvar', data: fvar})
    }
    tables.push(test_table_t{tag: 'glyf', data: glyf})
    tables.push(test_table_t{tag: 'head', data: head})
    tables.push(test_table_t{tag: 'hhea', data: hhea})
    tables.push(test_table_t{tag: 'hmtx', data: hmtx})
    if shaping == 1 || shaping == 4 {
        var kp = vec<test_kern_t>.alloc(&ac.heap, test_kern_t{}, 0)
        kp.push(test_kern_t{left: 1, right: 2, value: -100})
        kp.push(test_kern_t{left: 1, right: 3, value: -40})
        kp.push(test_kern_t{left: 2, right: 1, value: -50})
        var kern = t_kern(kp)
        tables.push(test_table_t{tag: 'kern', data: kern})
    }
    tables.push(test_table_t{tag: 'loca', data: loca})
    tables.push(test_table_t{tag: 'maxp', data: maxp})
    tables.push(test_table_t{tag: 'name', data: name})
    tables.push(test_table_t{tag: 'post', data: post})

    var out = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u32(&out, 0x00010000)
    t_u16(&out, tables.len())
    var power = 1
    for power * 2 <= tables.len() {
        power = power * 2
    }
    var selector = 0
    var p = power
    for p > 1 {
        p = p / 2
        selector += 1
    }
    t_u16(&out, power * 16)
    t_u16(&out, selector)
    t_u16(&out, tables.len() * 16 - power * 16)
    var offset = 12 + 16 * tables.len()
    var body = vec<u8>.alloc(&ac.heap, 0, 0)
    i = 0
    for i < tables.len() {
        var td = tables[i].data
        var tag = tables[i].tag
        if tag == 'OS/2' {
            t_bytes(&out, 'OS/2')
        } else {
            t_bytes(&out, tag)
        }
        t_u32(&out, t_checksum(td))
        t_u32(&out, offset)
        t_u32(&out, td.len())
        var j = 0
        for j < td.len() {
            body.push(td[j])
            j += 1
        }
        var pad = (4 - (td.len() % 4)) % 4
        t_zeros(&body, pad)
        offset += td.len() + pad
        i += 1
    }
    i = 0
    for i < body.len() {
        out.push(body[i])
        i += 1
    }
    return out
}

fn glyph(int cp, int advance, bool rect, int y1):test_glyph_t {
    return test_glyph_t{cp: cp, advance: advance, has_rect: rect, y1: y1}
}

fn glyph_custom(int cp, int advance, int shape, int comp_gid, int dx, int dy):test_glyph_t {
    return test_glyph_t{cp: cp, advance: advance, has_rect: false, y1: 0, shape: shape, comp_gid: comp_gid, dx: dx, dy: dy}
}

fn test_offscreen_fonts(vec<u8> data) {
    var defaults = core.native_font_resources_load(core.platform_native_backend_name())
    var count = defaults.catalog.entries.len()
    var fonts = font_set_default()
    fonts.ui.push(font_spec_bytes(&data[0] as anyptr, data.len()))
    var stack = font_stack_proportional()
    stack.add(font_spec_name('TestSans'))
    fonts.add(stack)
    var target = core.offscreen_with_fonts(80.0, 40.0, 1.0, fonts)
    var system = target.font_system
    check(system.ok && system.slots[0].sfnt.data != (&data[0] as anyptr), 'offscreen takes an independent copy of embedded bytes')
    var fallback = system.glyph_for(FONT_KIND_UI, 0, false, false, 90)
    check(fallback.found && fallback.slot != 0, 'missing Z falls back to platform fonts')
    var again = core.native_font_resources_load(core.platform_native_backend_name())
    check(again.catalog.entries.len() == count && font_catalog_find_name(again.catalog, 'TestSans') < 0, 'custom registrations do not mutate default catalog')
}

fn t_u24(ptr<vec<u8>> out, int value):void {
    (*out).push((value >> 16) as u8)
    t_u16(out, value)
}

fn check_class_widths():void {
    var bytes = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&bytes, 1); t_u16(&bytes, 32); t_u16(&bytes, 2)
    t_u16(&bytes, 255); t_u16(&bytes, 256)
    var ranges = bytes.len()
    t_u16(&bytes, 2); t_u16(&bytes, 2)
    t_u16(&bytes, 4); t_u16(&bytes, 7); t_u16(&bytes, 3)
    t_u16(&bytes, 9); t_u16(&bytes, 12); t_u16(&bytes, 4)
    var wide = bytes.len()
    t_u16(&bytes, 3); t_u24(&bytes, 65536); t_u24(&bytes, 2)
    t_u24(&bytes, 65537); t_u24(&bytes, 0xffffff)
    var wide_ranges = bytes.len()
    t_u16(&bytes, 4); t_u24(&bytes, 2)
    t_u24(&bytes, 1); t_u24(&bytes, 3); t_u16(&bytes, 8)
    t_u24(&bytes, 65536); t_u24(&bytes, 65539); t_u16(&bytes, 65535)
    var data = &bytes[0] as anyptr
    var limit = bytes.len()
    check(font_sfnt_class_index(data, limit, 0, 32) == 255 && font_sfnt_class_index(data, limit, 0, 33) == 256, 'ClassDef 1 preserves large classes')
    check(font_sfnt_class_index(data, limit, 0, 31) == 0 && font_sfnt_class_index(data, limit, 0, 34) == 0, 'ClassDef 1 implicit class zero')
    check(font_sfnt_class_index(data, limit, ranges, 7) == 3 && font_sfnt_class_index(data, limit, ranges, 8) == 0 && font_sfnt_class_index(data, limit, ranges, 9) == 4, 'ClassDef 2 inclusive ranges and gap')
    check(font_sfnt_class_index(data, limit, wide, 65536) == 65537 && font_sfnt_class_index(data, limit, wide, 65537) == 0xffffff, 'ClassDef 3 wide array')
    check(font_sfnt_class_index(data, limit, wide_ranges, 3) == 8 && font_sfnt_class_index(data, limit, wide_ranges, 65539) == 65535 && font_sfnt_class_index(data, limit, wide_ranges, 65540) == 0, 'ClassDef 4 wide glyphs and narrow classes')
    check(font_sfnt_class_index(data, wide_ranges - 1, wide, 65536) == 0 && font_sfnt_class_index(data, limit - 1, wide_ranges, 65539) == 0, 'reject truncated ClassDef tables')
    bytes.deinit()
}

// The layout table of the font being built, for `shaping` 25.
test_table_t g_layout_table = test_table_t{}

// A font system whose font has the glyphs 1 to `count`, the characters from U+F0001 on, and one layout table.
fn table_fonts(vec<u8> table, bool subst, int count):font_system_t {
    var glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    for i in 0..count { glyphs.push(glyph(0xf0001 + i, 600, false, 0)) }
    g_layout_table = test_table_t{tag: 'GPOS', data: table}
    if subst { g_layout_table.tag = 'GSUB' }
    var bytes = t_build_font('TableSans', 'Regular', 'TableSans-Regular', 400, false, glyphs, true, true, false, false, 25)
    return tk.font_system_of(&bytes[0] as anyptr, bytes.len())
}

fn shape(ptr<font_system_t> system, vec<int> glyphs):font_system_shaping_t {
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    for i in 0..glyphs.len() { infos.push(shaper_glyph_info_t{cluster: i as u32, codepoint: 0xf0000 + glyphs[i]}) }
    return system.shape_infos(shaper_settings_t{ligatures: true, kerning: true}, infos)
}

fn pair(int left, int right):vec<int> {
    var out = vec<int>.alloc(&ac.heap, left, 2)
    out[1] = right
    return out
}

// The first glyph after shaping `first` before `count` glyphs `then` and a last one.
fn shaped_first(ptr<font_system_t> system, int first, int then, int count, int last):int {
    var glyphs = vec<int>.alloc(&ac.heap, then, count + 2)
    glyphs[0] = first
    glyphs[count + 1] = last
    return shape(system, glyphs).infos[0].id as int
}

// By how much the pair of the two glyphs moves the second one, in units of the font.
fn shaped_kern(ptr<font_system_t> system, int left, int right):int {
    var out = shape(system, pair(left, right))
    return (out.positions[0].advance + out.positions[1].advance) as int / 64 - 1200
}

// `text` at 10 px in the font of `bytes`: its glyph numbers, and its line.
fn laid(vec<u8> bytes, string text):(string, r.text_pipeline_layout_t) {
    var layout = r.text_system_layout(tk.font_system_of(&bytes[0] as anyptr, bytes.len()), FONT_KIND_UI, 0, 10.0, text)
    var glyphs = ''
    for i in 0..layout.line.glyphs.len() { glyphs = tk.cat3(glyphs, ' ', tk.itoa(layout.line.glyphs[i].id as int)) }
    return (glyphs, layout)
}

fn check_glyphs(vec<u8> bytes, string text, string glyphs, string name):void {
    var out = laid(bytes, text)
    check(out[0] == glyphs, tk.cat3(name, ':', out[0]))
}

fn check_width(vec<u8> bytes, string text, f32 width, string name):void {
    var out = laid(bytes, text)
    check(near(out[1].width, width), name)
}

// Two lookups named by two features: each is applied once, in the order of the lookups.
fn check_layout_plan(bool subst):void {
    var bytes = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&bytes, 1); t_u16(&bytes, 0); t_u16(&bytes, 10); t_u16(&bytes, 32); t_u16(&bytes, 60)
    var script = t_gpos_script_marks()
    var index = 0
    for index < script.len() {
        bytes.push(script[index])
        index += 1
    }
    t_u16(&bytes, 2)
    t_bytes(&bytes, 'ccmp'); t_u16(&bytes, 14)
    t_bytes(&bytes, 'locl'); t_u16(&bytes, 22)
    t_u16(&bytes, 0); t_u16(&bytes, 2); t_u16(&bytes, 1); t_u16(&bytes, 0)
    t_u16(&bytes, 0); t_u16(&bytes, 1); t_u16(&bytes, 1)
    t_u16(&bytes, 2); t_u16(&bytes, 6)
    if subst { t_u16(&bytes, 26) } else { t_u16(&bytes, 28) }
    index = 0
    for index < 2 {
        t_u16(&bytes, 1); t_u16(&bytes, 0); t_u16(&bytes, 1); t_u16(&bytes, 8)
        t_u16(&bytes, 1)
        if subst {
            t_u16(&bytes, 6); t_u16(&bytes, 1)
            t_u16(&bytes, 1); t_u16(&bytes, 1); t_u16(&bytes, 1 + index)
        } else {
            t_u16(&bytes, 8); t_u16(&bytes, 4); t_u16(&bytes, 10 + index)
            t_u16(&bytes, 1); t_u16(&bytes, 1); t_u16(&bytes, 1)
        }
        index += 1
    }
    var system = table_fonts(bytes, subst, 3)
    var one = vec<int>.alloc(&ac.heap, 1, 1)
    var shaped = shape(&system, one)
    if subst {
        check(shaped.infos[0].id == 3, 'the second lookup sees the glyph the first one put in')
    } else {
        check(shaped.positions[0].advance == (600 + 10 + 11) * 64, 'GPOS adds up distinct lookups exactly once')
    }
    shape(&system, one)
    check(system.shaper[0].plans.len() == 1, 'the same settings share a plan')
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{codepoint: 0xf0001}, 1)
    system.shape_infos(shaper_settings_t{rtl: true, ligatures: true, kerning: true}, infos)
    check(system.shaper[0].plans.len() == 2, 'other settings have a plan of their own')
}

fn check_coverage_widths():void {
    var bytes = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&bytes, 2); t_u16(&bytes, 1)
    t_u16(&bytes, 7); t_u16(&bytes, 9); t_u16(&bytes, 65534)
    var array = bytes.len()
    t_u16(&bytes, 3); t_u24(&bytes, 3)
    t_u24(&bytes, 1); t_u24(&bytes, 65537); t_u24(&bytes, 0xffffff)
    var ranges = bytes.len()
    t_u16(&bytes, 4); t_u24(&bytes, 2)
    t_u24(&bytes, 1); t_u24(&bytes, 4); t_u24(&bytes, 0)
    t_u24(&bytes, 65537); t_u24(&bytes, 65539); t_u24(&bytes, 0xfffffe)
    var data = &bytes[0] as anyptr
    var limit = bytes.len()
    check(font_sfnt_coverage_index(data, limit, 0, 8) == 65535 && font_sfnt_coverage_index(data, limit, 0, 9) == -1, '16-bit coverage index overflow')
    check(font_sfnt_coverage_index(data, limit, 0, 65543) == -1, 'narrow coverage rejects wide glyph')
    check(font_sfnt_coverage_index(data, limit, array, 65537) == 1 && font_sfnt_coverage_index(data, limit, array, 0xffffff) == 2, '24-bit glyph array')
    check(font_sfnt_coverage_index(data, limit, array, 65536) == -1 && font_sfnt_coverage_index(data, limit, array, 0x1000001) == -1, '24-bit array gap and overflow')
    check(font_sfnt_coverage_index(data, limit, ranges, 4) == 3 && font_sfnt_coverage_index(data, limit, ranges, 65538) == 0xffffff, '24-bit coverage range boundaries')
    check(font_sfnt_coverage_index(data, limit, ranges, 65539) == -1, '24-bit coverage index overflow')
    check(font_sfnt_coverage_index(data, ranges - 1, array, 1) == -1 && font_sfnt_coverage_index(data, limit - 1, ranges, 1) == -1, 'truncated wide coverage tables')
    bytes.deinit()
}

fn check_coverage_cache():void {
    var sub = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&sub, 1); t_u16(&sub, 26); t_u16(&sub, 4); t_u16(&sub, 0); t_u16(&sub, 8)
    var index = 0
    for index < 8 {
        t_u16(&sub, 46 + index * 6)
        index += 1
    }
    t_u16(&sub, 1); t_u16(&sub, 8)
    index = 0
    for index < 8 {
        t_u16(&sub, 1 + 256 * index)
        index += 1
    }
    index = 0
    for index < 8 {
        t_u16(&sub, 1); t_u16(&sub, 2); t_u16(&sub, -10 - index)
        index += 1
    }
    var table = t_gsub_custom('kern', 2, sub)
    var system = table_fonts(table, false, 2000)
    check(shaped_kern(&system, 1, 2) == -10, 'pair lookup prepares first coverage')
    var layout = &system.slots[0].layout
    var work = layout.work
    check(shaped_kern(&system, 257, 2) == -11, 'mapping cache checks upper glyph bits')
    check(shaped_kern(&system, 1, 2) == -10 && layout.work == work, 'pair cache reuses lookup after collision')
    check(layout.gpos[0].subtables[0].indices.len() == 256 && layout.gpos[0].subtables[0].indices[1] == 0, 'eight records enable index cache')
    layout.deinit()
    check(layout.gpos.len() == 0 && !layout.initialized, 'font lookup storage released')
}

fn check_chain_cache(int ahead):void {
    var sub = vec<u8>.alloc(&ac.heap, 0, 0)
    var start = 16 + 2 * ahead
    t_u16(&sub, 3); t_u16(&sub, 0); t_u16(&sub, 1); t_u16(&sub, start)
    t_u16(&sub, ahead)
    var index = 0
    for index < ahead {
        t_u16(&sub, start + 12)
        index += 1
    }
    t_u16(&sub, 1); t_u16(&sub, 0); t_u16(&sub, 1)
    t_u16(&sub, 1); t_u16(&sub, 4)
    t_u16(&sub, 1); t_u16(&sub, 2); t_u16(&sub, 258); t_u16(&sub, 16386)
    t_u16(&sub, 2); t_u16(&sub, 1); t_u16(&sub, 63); t_u16(&sub, 65); t_u16(&sub, 0)
    var system = table_fonts(t_gsub_with_nested('calt', 6, sub), true, 16386)
    var cold = shaped_first(&system, 2, 64, ahead - 1, 64)
    var warm = shaped_first(&system, 2, 64, ahead - 1, 64)
    check(cold == 4 && warm == 4, 'chained membership cache preserves nested substitution')
    var prepared = &system.slots[0].layout.gsub[0].subtables[0]
    check(prepared.membership.len() == 256 && prepared.membership[2] == 0 && prepared.indices.len() == 0, 'four records enable binary cache')
    check(shaped_first(&system, 16386, 64, ahead - 1, 64) == 16386 && prepared.membership[2] == 0, '14-bit cache bypasses wide key')
    check(shaped_first(&system, 2, 64, ahead - 1, 66) == 2, 'cached first glyph still checks last lookahead')
}

fn check_gsub_ranges():void {
    var sub = vec<u8>.alloc(&ac.heap, 0, 0)
    t_u16(&sub, 2)
    t_u16(&sub, 16)
    t_u16(&sub, 5)
    var replacement = 10
    for replacement < 15 {
        t_u16(&sub, replacement)
        replacement += 1
    }
    t_u16(&sub, 2)
    t_u16(&sub, 3)
    t_u16(&sub, 1)
    t_u16(&sub, 2)
    t_u16(&sub, 0)
    t_u16(&sub, 40)
    t_u16(&sub, 41)
    t_u16(&sub, 2)
    t_u16(&sub, 63)
    t_u16(&sub, 63)
    t_u16(&sub, 4)
    var system = table_fonts(t_gsub_custom('ccmp', 1, sub), true, 64)
    [int; 7] ids = [1, 2, 3, 39, 40, 41, 63]
    var glyphs = vec<int>.alloc(&ac.heap, 0, 0)
    for i in 0..7 { glyphs.push(ids[i]) }
    var out = shape(&system, glyphs)
    check(out.infos[0].id == 10 && out.infos[1].id == 11, 'the first range starts at index 0')
    check(out.infos[2].id == 3 && out.infos[3].id == 39, 'range coverage rejects gaps')
    check(out.infos[4].id == 12 && out.infos[5].id == 13 && out.infos[6].id == 14, 'range coverage uses start index and inclusive endpoints')
    check(system.slots[0].layout.gsub[0].subtables[0].indices.len() == 0, 'single substitution skips mapping cache')
}

fn main() {
    check_class_widths()
    check_layout_plan(true)
    check_layout_plan(false)
    check_coverage_widths()
    check_coverage_cache()
    check_chain_cache(64)
    check_chain_cache(65)
    check_gsub_ranges()
    // --- Main synthetic font: cmap4, OS/2 v2 heights, real glyf rectangles.
    var main_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    main_glyphs.push(glyph(48, 600, true, 500))
    main_glyphs.push(glyph(65, 700, true, 700))
    main_glyphs.push(glyph(66, 650, true, 700))
    main_glyphs.push(glyph(72, 750, true, 700))
    main_glyphs.push(glyph(87, 900, true, 700))
    main_glyphs.push(glyph(105, 300, true, 500))
    main_glyphs.push(glyph(120, 500, true, 520))
    var main_bytes = t_build_font('TestSans', 'Regular', 'TestSans-Regular', 400, false, main_glyphs, false, true, false, false, 0)
    check(main_bytes.len() > 400, 'synthetic ttf built')
    var main_len = main_bytes.len()
    test_offscreen_fonts(main_bytes)
    var sf = font_sfnt_open(&main_bytes[0] as anyptr, main_len, 0)
    check(sf.ok && sf.units_per_em == 1000 && sf.num_glyphs == 8 && sf.num_hmetrics == 8, 'sfnt open head/maxp/hhea counts')
    check(sf.ascender == 800 && sf.descender == -200 && sf.weight_class == 400 && sf.width_class == 5 && !sf.italic && !sf.bold, 'sfnt hhea and os2 attributes')
    check(sf.has_x_height && sf.x_height == 500 && sf.has_cap_height && sf.cap_height == 700, 'sfnt os2 x/cap heights')
    check(sf.cmap_format == 4 && sf.has_outlines, 'sfnt cmap format and outlines')
    check(font_sfnt_glyph(sf, 65) == 2 && font_sfnt_glyph(sf, 48) == 1 && font_sfnt_glyph(sf, 120) == 7, 'cmap4 glyph ids')
    check(font_sfnt_advance(sf, 2) == 700 && font_sfnt_advance(sf, 1) == 600 && font_sfnt_advance(sf, 0) == 500 && font_sfnt_advance(sf, 8) == 0, 'hmtx advances')
    var fm = font_sfnt_face_metrics(sf)
    check(near(fm.units_per_em, 1000.0) && near(fm.ascender, 800.0) && near(fm.descender, -200.0) && near(fm.zero_advance, 600.0) && fm.has_x_height && near(fm.x_height, 500.0) && fm.has_cap_height && near(fm.cap_height, 700.0), 'sfnt face metrics data')
    var met = font_sfnt_metrics(sf, 10.0)
    check(near(met.ascent, 8.0) && near(met.descent, 2.0) && near(met.cell, 6.0) && near(met.x_height, 5.0) && near(met.cap_height, 7.0), 'sfnt metrics scaled')
    var met14 = font_sfnt_metrics(sf, 14.0)
    check(near(met14.ascent, 11.2) && near(met14.cell, 8.4), 'sfnt metrics other size')

    // --- TrueType glyf outline of the stacked rectangle glyph 'A' (gid 2).
    var ro = font_sfnt_outline(sf, 2, 0.0)
    check(ro.ok && ro.value.outline.len() == 5 && near(ro.value.advance, 0.7), 'outline rectangle command count/advance')
    check(ro.value.outline[0].kind == OUTLINE_CMD_MOVE && near(ro.value.outline[0].x0, 0.0) && near(ro.value.outline[0].y0, 0.0), 'outline move start')
    check(ro.value.outline[1].kind == OUTLINE_CMD_LINE && near(ro.value.outline[1].x0, 0.0) && near(ro.value.outline[1].y0, -0.7), 'outline line up')
    check(ro.value.outline[2].kind == OUTLINE_CMD_LINE && near(ro.value.outline[2].x0, 0.45) && near(ro.value.outline[2].y0, -0.7), 'outline line top right')
    check(ro.value.outline[3].kind == OUTLINE_CMD_LINE && near(ro.value.outline[3].x0, 0.45) && near(ro.value.outline[3].y0, 0.0) && ro.value.outline[4].kind == OUTLINE_CMD_CLOSE, 'outline line down and close')
    var ro_skew = font_sfnt_outline(sf, 2, 0.25)
    check(ro_skew.ok && near(ro_skew.value.outline[1].x0, 0.175) && near(ro_skew.value.outline[1].y0, -0.7) && near(ro_skew.value.outline[2].x0, 0.625), 'outline skew maps all contour points')
    var ro_empty = font_sfnt_outline(sf, 0, 0.0)
    check(ro_empty.ok && ro_empty.value.outline.len() == 0 && near(ro_empty.value.advance, 0.5), 'empty glyph outline ok')
    var om = font_sfnt_outline_metrics(sf)
    check(near(om.ascent, 0.8) && near(om.descent, 0.2) && near(om.x_height, 0.5), 'outline metrics from hhea/os2')
    var rast = r.outline_rasterize(ro.value, r.outline_raster_params_default(10.0))
    check(rast.status == r.OUTLINE_RASTER_OK && rast.sprite.width == 5 && rast.sprite.height == 7 && rast.sprite.top == 7, 'real outline rasterizes through existing pipeline')

    // --- Quadratic simple glyph, composite offset and composite F2Dot14 scale.
    var outline_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    outline_glyphs.push(glyph_custom(65, 600, 1, 0, 0, 0))
    outline_glyphs.push(glyph_custom(66, 700, 2, 1, 100, 50))
    outline_glyphs.push(glyph_custom(67, 500, 3, 1, 0, 0))
    outline_glyphs.push(glyph_custom(68, 500, 4, 0, 0, 0))
    outline_glyphs.push(glyph_custom(69, 500, 5, 0, 0, 0))
    var outline_bytes = t_build_font('OutlineSans', 'Regular', 'OutlineSans-Regular', 400, false, outline_glyphs, false, true, false, false, 0)
    var outline_len = outline_bytes.len()
    var ofont = font_sfnt_open(&outline_bytes[0] as anyptr, outline_len, 0)
    check(ofont.ok && font_sfnt_glyph(ofont, 65) == 1 && font_sfnt_glyph(ofont, 66) == 2 && font_sfnt_glyph(ofont, 67) == 3 && font_sfnt_glyph(ofont, 68) == 4 && font_sfnt_glyph(ofont, 69) == 5, 'outline glyph cmap ids')
    var units = font_sfnt_glyph_commands(ofont, 1)
    check(units.ok && units.commands.len() == 4 && units.commands[0].kind == OUTLINE_CMD_MOVE && units.commands[1].kind == OUTLINE_CMD_QUAD && units.commands[2].kind == OUTLINE_CMD_QUAD && units.commands[3].kind == OUTLINE_CMD_CLOSE, 'quadratic contour commands units')
    check(near(units.commands[1].x0, 100.0) && near(units.commands[1].y0, 500.0) && near(units.commands[1].x1, 250.0) && near(units.commands[1].y1, 500.0), 'quadratic implied midpoint between off-curve points')
    check(near(units.commands[2].x0, 400.0) && near(units.commands[2].y0, 500.0) && near(units.commands[2].x1, 500.0) && near(units.commands[2].y1, 0.0), 'quadratic closing control and endpoint')
    var qo = font_sfnt_outline(ofont, 1, 0.0)
    check(qo.ok && qo.value.outline.len() == 4 && near(qo.value.advance, 0.6), 'quadratic outline em conversion')
    check(near(qo.value.outline[1].x0, 0.1) && near(qo.value.outline[1].y0, -0.5) && near(qo.value.outline[1].x1, 0.25) && near(qo.value.outline[1].y1, -0.5), 'quadratic outline control/end scaled to em')
    check(near(qo.value.outline[2].x0, 0.4) && near(qo.value.outline[2].y0, -0.5) && near(qo.value.outline[2].x1, 0.5) && near(qo.value.outline[2].y1, 0.0), 'quadratic outline second curve')
    var bo = font_sfnt_outline(ofont, 2, 0.0)
    check(bo.ok && bo.value.outline.len() == 4 && near(bo.value.advance, 0.7), 'composite offset glyph outline')
    check(near(bo.value.outline[0].x0, 0.1) && near(bo.value.outline[0].y0, -0.05) && near(bo.value.outline[1].x0, 0.2) && near(bo.value.outline[1].y0, -0.55) && near(bo.value.outline[1].x1, 0.35) && near(bo.value.outline[1].y1, -0.55), 'composite offset translation applied')
    check(near(bo.value.outline[2].x0, 0.5) && near(bo.value.outline[2].x1, 0.6) && near(bo.value.outline[2].y1, -0.05), 'composite offset second curve translated')
    var co = font_sfnt_outline(ofont, 3, 0.0)
    check(co.ok && co.value.outline.len() == 4 && near(co.value.advance, 0.5), 'composite scaled glyph outline')
    check(near(co.value.outline[0].x0, 0.0) && near(co.value.outline[1].x0, 0.05) && near(co.value.outline[1].y0, -0.25) && near(co.value.outline[1].x1, 0.125) && near(co.value.outline[1].y1, -0.25), 'composite F2Dot14 scale applied')
    check(near(co.value.outline[2].x0, 0.2) && near(co.value.outline[2].x1, 0.25) && near(co.value.outline[2].y1, 0.0), 'composite scale second curve')
    var fl = font_sfnt_glyph_commands(ofont, 4)
    check(fl.ok && fl.commands.len() == 6 && fl.commands[0].kind == OUTLINE_CMD_MOVE, 'short/repeat flags glyph commands')
    check(near(fl.commands[1].x0, 100.0) && near(fl.commands[1].y0, 0.0) && near(fl.commands[2].x0, 200.0) && near(fl.commands[2].y0, 0.0), 'short positive x and same y deltas')
    check(near(fl.commands[3].x0, 200.0) && near(fl.commands[3].y0, 200.0) && near(fl.commands[4].x0, 0.0) && near(fl.commands[4].y0, 200.0), 'short positive y and negative x deltas')
    var eo = font_sfnt_glyph_commands(ofont, 5)
    check(eo.ok && eo.commands.len() == 5 && eo.commands[0].kind == OUTLINE_CMD_MOVE && near(eo.commands[0].x0, 0.0) && near(eo.commands[0].y0, 200.0), 'all-off-curve synthetic midpoint start')
    check(eo.commands[1].kind == OUTLINE_CMD_QUAD && near(eo.commands[1].x0, 0.0) && near(eo.commands[1].y0, 0.0) && near(eo.commands[1].x1, 100.0) && near(eo.commands[1].y1, 100.0), 'all-off-curve first implied midpoint')
    check(near(eo.commands[2].x0, 200.0) && near(eo.commands[2].y0, 200.0) && near(eo.commands[2].x1, 100.0) && near(eo.commands[2].y1, 300.0), 'all-off-curve second implied midpoint')
    check(near(eo.commands[3].x0, 0.0) && near(eo.commands[3].y0, 400.0) && near(eo.commands[3].x1, 0.0) && near(eo.commands[3].y1, 200.0) && eo.commands[4].kind == OUTLINE_CMD_CLOSE, 'all-off-curve closing quad to start')
    var om2 = font_sfnt_outline_metrics(ofont)
    check(near(om2.ascent, 0.8) && near(om2.descent, 0.2) && near(om2.x_height, 0.5), 'outline metrics outline font')

    // --- OS/2 v1: x/cap fall back to glyf ink top of x/H.
    var ink_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    ink_glyphs.push(glyph(72, 700, true, 720))
    ink_glyphs.push(glyph(120, 500, true, 520))
    var ink_bytes = t_build_font('InkSans', 'Regular', 'InkSans-Regular', 400, false, ink_glyphs, false, false, false, false, 0)
    var ink_len = ink_bytes.len()
    var ink = font_sfnt_open(&ink_bytes[0] as anyptr, ink_len, 0)
    check(ink.ok && !ink.has_x_height && !ink.has_cap_height, 'os2 v1 no stated heights')
    var im = font_sfnt_face_metrics(ink)
    check(!im.has_x_height && im.has_x_ink && near(im.x_ink_top, 520.0) && !im.has_cap_height && im.has_cap_ink && near(im.cap_ink_top, 720.0), 'ink top fallback data')
    var imet = font_sfnt_metrics(ink, 10.0)
    check(near(imet.ascent, 8.0) && near(imet.descent, 2.0) && near(imet.cell, 5.0) && near(imet.x_height, 5.2) && near(imet.cap_height, 7.2), 'ink top metrics')
    check(font_sfnt_glyph(ink, 72) == 1 && font_sfnt_glyph(ink, 120) == 2, 'ink font cmap')

    // --- Format 12 cmap with a non-BMP codepoint.
    var wide_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    wide_glyphs.push(glyph(65, 650, true, 700))
    wide_glyphs.push(glyph(128512, 1000, true, 800))
    var wide_bytes = t_build_font('WideSans', 'Regular', 'WideSans-Regular', 400, false, wide_glyphs, true, true, false, false, 0)
    var wide_len = wide_bytes.len()
    var wide = font_sfnt_open(&wide_bytes[0] as anyptr, wide_len, 0)
    check(wide.ok && wide.cmap_format == 12, 'format 12 cmap selected')
    check(font_sfnt_glyph(wide, 65) == 1 && font_sfnt_glyph(wide, 128512) == 2 && font_sfnt_advance(wide, 2) == 1000, 'format 12 non-bmp lookup')

    // --- Monospace detection (post isFixedPitch and equal i/W advances).
    var mono_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    mono_glyphs.push(glyph(87, 500, true, 700))
    mono_glyphs.push(glyph(105, 500, true, 500))
    var mono_bytes = t_build_font('MonoTest', 'Regular', 'MonoTest-Regular', 400, false, mono_glyphs, false, true, true, false, 0)

    // --- Styled faces.
    var bold_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    bold_glyphs.push(glyph(65, 740, true, 700))
    var bold_bytes = t_build_font('TestSans', 'Bold', 'TestSans-Bold', 700, false, bold_glyphs, false, true, false, false, 0)
    var italic_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    italic_glyphs.push(glyph(65, 700, true, 700))
    var italic_bytes = t_build_font('TestSans', 'Italic', 'TestSans-Italic', 400, true, italic_glyphs, false, true, false, false, 0)
    var italic_len = italic_bytes.len()
    var italicf = font_sfnt_open(&italic_bytes[0] as anyptr, italic_len, 0)
    check(italicf.ok && italicf.italic && !italicf.bold && italicf.weight_class == 400, 'italic face attributes')

    // --- Legacy kern and GPOS PairAdjustment format 1/2.
    var k_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    k_glyphs.push(glyph(65, 600, true, 700))
    k_glyphs.push(glyph(86, 600, true, 700))
    k_glyphs.push(glyph(87, 600, true, 700))
    var kern_bytes = t_build_font('KernSans', 'Regular', 'KernSans-Regular', 400, false, k_glyphs, false, true, false, false, 1)
    var kern_len = kern_bytes.len()
    var kernf = font_sfnt_open(&kern_bytes[0] as anyptr, kern_len, 0)
    var gpos1_bytes = t_build_font('Gpos1Sans', 'Regular', 'Gpos1Sans-Regular', 400, false, k_glyphs, false, true, false, false, 2)
    var gpos1_len = gpos1_bytes.len()
    var gpos1f = font_sfnt_open(&gpos1_bytes[0] as anyptr, gpos1_len, 0)
    var gpos2_bytes = t_build_font('Gpos2Sans', 'Regular', 'Gpos2Sans-Regular', 400, false, k_glyphs, false, true, false, false, 3)
    var gpos2_len = gpos2_bytes.len()
    var gpos2f = font_sfnt_open(&gpos2_bytes[0] as anyptr, gpos2_len, 0)
    var both_bytes = t_build_font('BothSans', 'Regular', 'BothSans-Regular', 400, false, k_glyphs, false, true, false, false, 4)
    var lig_bytes = t_build_font('LigSans', 'Regular', 'LigSans-Regular', 400, false, k_glyphs, false, true, false, false, 5)
    check(kernf.ok && kernf.kern_off > 0 && kernf.gpos_off == 0, 'legacy kern table directory')
    check_width(kern_bytes, 'AV', 11.0, 'legacy kern A V')
    check_width(kern_bytes, 'VA', 11.5, 'legacy kern V A')
    check_width(kern_bytes, 'AW', 11.6, 'legacy kern A W')
    check_width(kern_bytes, 'VV', 12.0, 'legacy kern has no pair V V')
    check(gpos1f.ok && gpos1f.gpos_off > 0 && gpos1f.kern_off == 0, 'GPOS format 1 table parsed')
    check_width(gpos1_bytes, 'AV', 11.2, 'GPOS format 1 A V')
    check_width(gpos1_bytes, 'AW', 11.75, 'GPOS format 1 A W')
    check_width(gpos1_bytes, 'VA', 12.0, 'GPOS format 1 has no pair V A')
    check(gpos2f.ok && gpos2f.gpos_off > 0, 'GPOS format 2 table parsed')
    check_width(gpos2_bytes, 'AV', 10.8, 'GPOS format 2 A V')
    check_width(gpos2_bytes, 'AW', 11.7, 'GPOS format 2 A W')
    check_width(gpos2_bytes, 'AA', 12.0, 'GPOS format 2 class of A')
    check_width(gpos2_bytes, 'VA', 12.0, 'GPOS format 2 coverage')
    check_width(both_bytes, 'AV', 11.2, 'GPOS takes precedence over legacy kern')
    check_width(both_bytes, 'AW', 11.75, 'GPOS takes precedence over legacy kern (A W)')

    // --- GPOS pair placement offsets and full value records.
    var place_bytes = t_build_font('PlaceSans', 'Regular', 'PlaceSans-Regular', 400, false, k_glyphs, false, true, false, false, 6)
    var place = laid(place_bytes, 'AV')[1]
    check(near(place.width, 11.2) && near(place.line.glyphs[0].x, 0.2) && near(place.line.glyphs[0].y, -0.1), 'pair adjustment moves the first glyph')
    check(near(place.line.glyphs[1].x, 5.25) && near(place.line.glyphs[1].y, 0.06), 'pair adjustment moves the second glyph')

    // --- GPOS mark-to-base and mark-to-mark anchors.
    var mark_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    mark_glyphs.push(glyph(65, 600, true, 700))
    mark_glyphs.push(glyph(769, 0, false, 0))
    mark_glyphs.push(glyph(776, 0, false, 0))
    var mark_bytes = t_build_font('MarkSans', 'Regular', 'MarkSans-Regular', 400, false, mark_glyphs, false, true, false, false, 7)
    var mark_len = mark_bytes.len()
    var markf = font_sfnt_open(&mark_bytes[0] as anyptr, mark_len, 0)
    check(markf.ok && markf.gpos_off > 0 && font_sfnt_glyph(markf, 65) == 1 && font_sfnt_glyph(markf, 769) == 2 && font_sfnt_glyph(markf, 776) == 3, 'mark font cmap/GPOS')
    // --- ScriptList features.
    var script_bytes = t_build_font('ScriptSans', 'Regular', 'ScriptSans-Regular', 400, false, k_glyphs, false, true, false, false, 8)

    // --- Arabic joining types, single substitution and contextual forms.
    var arab_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    arab_glyphs.push(glyph(0x627, 600, false, 0))
    arab_glyphs.push(glyph(0x628, 600, false, 0))
    arab_glyphs.push(glyph(0x645, 600, false, 0))
    var ecp = 0xe000
    for ecp < 0xe00a {
        arab_glyphs.push(glyph(ecp, 600, false, 0))
        ecp += 1
    }
    var arab_bytes = t_build_font('ArabicSans', 'Regular', 'ArabicSans-Regular', 400, false, arab_glyphs, false, true, false, false, 9)
    check_glyphs(arab_bytes, 'با', ' 5 9', 'beh and the alef after it join')
    check_glyphs(arab_bytes, 'اب', ' 6 4', 'alef does not join the beh after it')

    // --- GSUB MultipleSubst / AlternateSubst and feature lookup traversal.
    var multi_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    multi_glyphs.push(glyph(65, 600, true, 700))
    multi_glyphs.push(glyph(66, 600, true, 700))
    multi_glyphs.push(glyph(0xe000, 300, false, 0))
    multi_glyphs.push(glyph(0xe001, 300, false, 0))
    var multi_bytes = t_build_font('MultiSans', 'Regular', 'MultiSans-Regular', 400, false, multi_glyphs, false, true, false, false, 10)
    var alt_bytes = t_build_font('AltSans', 'Regular', 'AltSans-Regular', 400, false, multi_glyphs, false, true, false, false, 11)

    // --- GDEF glyph classes + lookup flags (IgnoreMarks / mark filtering set).
    var flag_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    flag_glyphs.push(glyph(65, 600, true, 700))
    flag_glyphs.push(glyph(86, 600, true, 700))
    flag_glyphs.push(glyph(87, 600, true, 700))
    flag_glyphs.push(glyph(769, 0, false, 0))
    flag_glyphs.push(glyph(776, 0, false, 0))
    var flag_bytes = t_build_font('FlagSans', 'Regular', 'FlagSans-Regular', 400, false, flag_glyphs, false, true, false, false, 12)
    var flag_len = flag_bytes.len()
    var flagf = font_sfnt_open(&flag_bytes[0] as anyptr, flag_len, 0)
    var fset_bytes = t_build_font('FilterSetSans', 'Regular', 'FilterSetSans-Regular', 400, false, flag_glyphs, false, true, false, false, 13)
    check(flagf.ok && flagf.gdef_off > 0 && font_sfnt_gdef_glyph_class(flagf, 1) == 1 && font_sfnt_gdef_glyph_class(flagf, 3) == 2 && font_sfnt_gdef_glyph_class(flagf, 4) == 3, 'GDEF glyph classes parsed (base/ligature/mark)')
    check(font_sfnt_glyph_props(flagf, 1) == 0x02 && font_sfnt_glyph_props(flagf, 3) == 0x04 && font_sfnt_glyph_props(flagf, 4) == 0x08, 'GDEF glyph props base/ligature/mark')

    check_glyphs(flag_bytes, 'ÁV', ' 3 4', 'a ligature skips the mark it ignores and keeps it')
    check_glyphs(fset_bytes, 'ÄV', ' 3 5', 'a ligature skips a mark outside its filtering set')
    check_glyphs(fset_bytes, 'ÁV', ' 1 4 2', 'a mark of the filtering set stands in the way of a ligature')

    // --- GSUB ContextSubst / ChainContextSubst format 3 with nested lookup.
    var ctx_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    ctx_glyphs.push(glyph(65, 600, true, 700))
    ctx_glyphs.push(glyph(66, 600, true, 700))
    ctx_glyphs.push(glyph(67, 600, true, 700))
    ctx_glyphs.push(glyph(68, 600, true, 700))
    var ctx_bytes = t_build_font('ContextSans', 'Regular', 'ContextSans-Regular', 400, false, ctx_glyphs, false, true, false, false, 14)
    var chain_bytes = t_build_font('ChainSans', 'Regular', 'ChainSans-Regular', 400, false, ctx_glyphs, false, true, false, false, 15)

    check_glyphs(ctx_bytes, 'AB', ' 1 4', 'ContextSubst format 3')
    check_glyphs(ctx_bytes, 'B', ' 2', 'ContextSubst needs its context')
    check_glyphs(chain_bytes, 'ABC', ' 1 4 3', 'ChainContextSubst format 3')
    check_glyphs(chain_bytes, 'AB', ' 1 2', 'ChainContextSubst needs its lookahead')
    check_glyphs(chain_bytes, 'BC', ' 2 3', 'ChainContextSubst needs its backtrack')

    // --- GPOS pair lookup flags skip marks using the same GDEF predicate.
    var fk_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    fk_glyphs.push(glyph(65, 600, true, 700))
    fk_glyphs.push(glyph(86, 600, true, 700))
    fk_glyphs.push(glyph(769, 0, false, 0))
    var fk_bytes = t_build_font('FlagKernSans', 'Regular', 'FlagKernSans-Regular', 400, false, fk_glyphs, false, true, false, false, 16)
    check_width(fk_bytes, 'ÁV', 11.2, 'kerning skips the mark its lookup ignores')
    // --- GPOS SinglePos formats 1 and 2.
    var sp1_bytes = t_build_font('SinglePos1Sans', 'Regular', 'SinglePos1Sans-Regular', 400, false, ctx_glyphs, false, true, false, false, 22)
    var sp2_bytes = t_build_font('SinglePos2Sans', 'Regular', 'SinglePos2Sans-Regular', 400, false, ctx_glyphs, false, true, false, false, 23)
    check_width(sp1_bytes, 'AB', 11.6, 'SinglePos format 1')
    check_width(sp2_bytes, 'AB', 11.0, 'SinglePos format 2')
    // --- Context/Chain format 1/2 and ReverseChainSingleSubst format 1.
    [string; 5] names = ['ContextSubst format 1', 'ContextSubst format 2', 'ChainContextSubst format 1', 'ChainContextSubst format 2', 'ReverseChainSingleSubst']
    for i in 0..5 {
        var bytes = t_build_font('CtxSans', 'Regular', 'CtxSans-Regular', 400, false, ctx_glyphs, false, true, false, false, 17 + i)
        if i < 2 { check_glyphs(bytes, 'AB', ' 1 4', names[i]) } else { check_glyphs(bytes, 'ABC', ' 1 4 3', names[i]) }
        check_glyphs(bytes, 'B', ' 2', tk.cat(names[i], ' alone'))
    }

    // --- Catalog and FontSystem real-data integration.
    var cat = font_catalog_new()
    var at_main = cat.add_vec('/fonts/TestSans.ttf', main_bytes, 0)
    var at_bold = cat.add_vec('/fonts/TestSans-Bold.ttf', bold_bytes, 0)
    var at_italic = cat.add_vec('/fonts/TestSans-Italic.ttf', italic_bytes, 0)
    var at_ink = cat.add_vec('/fonts/InkSans.ttf', ink_bytes, 0)
    var at_mono = cat.add_vec('/fonts/MonoTest.ttf', mono_bytes, 0)
    var at_wide = cat.add_vec('/fonts/WideSans.ttf', wide_bytes, 0)
    var helv_glyphs = vec<test_glyph_t>.alloc(&ac.heap, test_glyph_t{}, 0)
    helv_glyphs.push(glyph(65, 667, true, 718))
    var helv_bytes = t_build_font('Helvetica', 'Regular', 'Helvetica', 400, false, helv_glyphs, false, true, false, false, 0)
    var at_helv = cat.add_vec('/fonts/Helvetica.ttf', helv_bytes, 0)
    var at_outline = cat.add_vec('/fonts/OutlineSans.ttf', outline_bytes, 0)
    var at_kern = cat.add_vec('/fonts/KernSans.ttf', kern_bytes, 0)
    var at_gpos1 = cat.add_vec('/fonts/Gpos1Sans.ttf', gpos1_bytes, 0)
    var at_gpos2 = cat.add_vec('/fonts/Gpos2Sans.ttf', gpos2_bytes, 0)
    var at_both = cat.add_vec('/fonts/BothSans.ttf', both_bytes, 0)
    var at_lig = cat.add_vec('/fonts/LigSans.ttf', lig_bytes, 0)
    var at_place = cat.add_vec('/fonts/PlaceSans.ttf', place_bytes, 0)
    var at_mark = cat.add_vec('/fonts/MarkSans.ttf', mark_bytes, 0)
    var at_script = cat.add_vec('/fonts/ScriptSans.ttf', script_bytes, 0)
    var at_arab = cat.add_vec('/fonts/ArabicSans.ttf', arab_bytes, 0)
    var at_multi = cat.add_vec('/fonts/MultiSans.ttf', multi_bytes, 0)
    var at_alt = cat.add_vec('/fonts/AltSans.ttf', alt_bytes, 0)
    var at_flag = cat.add_vec('/fonts/FlagSans.ttf', flag_bytes, 0)
    var at_fset = cat.add_vec('/fonts/FilterSetSans.ttf', fset_bytes, 0)
    var at_ctx = cat.add_vec('/fonts/ContextSans.ttf', ctx_bytes, 0)
    var at_chain = cat.add_vec('/fonts/ChainSans.ttf', chain_bytes, 0)
    var at_fk = cat.add_vec('/fonts/FlagKernSans.ttf', fk_bytes, 0)
    var at_sp1 = cat.add_vec('/fonts/SinglePos1Sans.ttf', sp1_bytes, 0)
    var at_sp2 = cat.add_vec('/fonts/SinglePos2Sans.ttf', sp2_bytes, 0)
    check(at_main == 0 && at_bold == 1 && at_italic == 2 && at_ink == 3 && at_mono == 4 && at_wide == 5 && at_helv == 6 && at_outline == 7 && at_kern == 8 && at_gpos1 == 9 && at_gpos2 == 10 && at_both == 11 && at_lig == 12 && at_place == 13 && at_mark == 14 && at_script == 15 && at_arab == 16 && at_multi == 17 && at_alt == 18 && at_flag == 19 && at_fset == 20 && at_ctx == 21 && at_chain == 22 && at_fk == 23 && at_sp1 == 24 && at_sp2 == 25 && font_catalog_count(cat) == 26, 'catalog add faces')
    check(font_catalog_find_path(cat, '/fonts/TestSans.ttf') == 0 && font_catalog_find_path(cat, '/none.ttf') == -1, 'catalog find path')
    check(font_catalog_find_name(cat, 'test sans') == 0 && font_catalog_find_name(cat, 'TestSans-Regular') == 0 && font_catalog_find_name(cat, 'NoSuchFont') == -1, 'catalog find name')
    var fs_path = font_catalog_resolve_spec(cat, font_spec_path('/fonts/TestSans.ttf'), FONT_PLATFORM_WEB)
    check(fs_path.path == '/fonts/TestSans.ttf', 'catalog resolve path')
    var fs_name = font_catalog_resolve_spec(cat, font_spec_name('InkSans'), FONT_PLATFORM_WEB)
    check(fs_name.path == '/fonts/InkSans.ttf' && fs_name.has_postscript && fs_name.postscript == 'InkSans-Regular', 'catalog resolve name')
    var fs_bytes = font_catalog_resolve_spec(cat, font_spec_bytes(&main_bytes[0] as anyptr, main_len), FONT_PLATFORM_WEB)
    check(fs_bytes.path == '/fonts/TestSans.ttf' && fs_bytes.postscript == 'TestSans-Regular', 'catalog resolve raw bytes')
    var fs_generic = font_catalog_resolve_spec(cat, font_spec_generic(GENERIC_SANS_SERIF), FONT_PLATFORM_APPLE)
    check(fs_generic.path == '/fonts/Helvetica.ttf', 'catalog resolve platform generic')
    check(font_catalog_find_styled(cat, 'Test Sans', false, false) == at_main && font_catalog_find_styled(cat, 'Test Sans', true, false) == at_bold, 'catalog styled regular/bold')
    check(font_catalog_find_styled(cat, 'Test Sans', false, true) == at_italic && font_catalog_find_styled(cat, 'Test Sans', true, true) == at_bold, 'catalog styled italic/fallback bold')

    var fset = font_set_default()
    fset.ui.push(font_spec_name('TestSans'))
    fset.mono.push(font_spec_name('MonoTest'))
    var custom = font_stack_proportional()
    custom.add(font_spec_name('InkSans'))
    fset.add(custom)
    var sys = font_system_load_catalog(fset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    check(sys.ok && sys.families.len() == 4 && sys.slots[0].has_loaded && sys.slots[0].sfnt.ok, 'font system catalog load')
    check(sys.slots[0].sfnt.units_per_em == 1000 && sys.families[1].primary == 0, 'loaded ui primary face')
    var gu = sys.glyph_for(FONT_KIND_UI, 0, false, false, 65)
    check(gu.found && gu.glyph == 2 && gu.slot == 0, 'real cmap glyph_for ui')
    var gmiss = sys.glyph_for(FONT_KIND_UI, 0, false, false, 90)
    check(!gmiss.found && gmiss.glyph == 0, 'real cmap glyph_for missing')
    var gc = sys.glyph_for(FONT_KIND_CUSTOM, 0, false, false, 72)
    check(gc.found && gc.glyph == 1 && gc.slot == sys.families[3].primary, 'custom stack real glyph')
    // 'A' is absent from InkSans, so the stack continues to UI TestSans.
    var gfall = sys.glyph_for(FONT_KIND_CUSTOM, 0, false, false, 65)
    check(gfall.found && gfall.glyph == 2 && gfall.slot == 0, 'stack falls through to ui cmap')

    // WideSans format 12 through the catalog and FontSystem.
    var wset = font_set_default()
    wset.ui.push(font_spec_name('WideSans'))
    var wsys = font_system_load_catalog(wset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    check(wsys.ok, 'wide font system load')

    // OutlineSans through FontSystem: cmap -> glyf -> OutlineGlyph + OutlineMetrics.
    var oset = font_set_default()
    oset.ui.push(font_spec_name('OutlineSans'))
    var osys = font_system_load_catalog(oset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    check(osys.ok, 'outline font system load')
    var so_glyph = osys.outline_for_glyph(0, 1, 0.0)
    check(so_glyph.ok && so_glyph.value.outline.len() == 4 && near(so_glyph.value.outline[1].x1, 0.25), 'font system outline_for_glyph')

    // FontSystem kerning through real kern/GPOS tables.
    var kset = font_set_default()
    kset.ui.push(font_spec_name('KernSans'))
    var ksys = font_system_load_catalog(kset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var lset = font_set_default()
    lset.ui.push(font_spec_name('LigSans'))
    var lsys = font_system_load_catalog(lset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var li_infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    li_infos.push(shaper_glyph_info_t{cluster: 0, codepoint: 65})
    li_infos.push(shaper_glyph_info_t{cluster: 1, codepoint: 86})
    var kern_rtl = ksys.shape_infos(shaper_settings_t{rtl: true, kerning: true}, li_infos)
    check(kern_rtl.infos[0].id == 2 && kern_rtl.positions[0].advance == 36800 && kern_rtl.positions[1].advance == 36800 && kern_rtl.positions[1].x_offset == -1600, 'legacy kerning uses reversed pair in RTL')

    // Mark-to-base and mark-to-mark offsets.
    var mset = font_set_default()
    mset.ui.push(font_spec_name('MarkSans'))
    var msys = font_system_load_catalog(mset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var sset = font_set_default()
    sset.ui.push(font_spec_name('ScriptSans'))
    var ssystem = font_system_load_catalog(sset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var arset = font_set_default()
    arset.ui.push(font_spec_name('ArabicSans'))
    var arsys = font_system_load_catalog(arset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var ar_beh = font_str_concat(font_str_char(216), font_str_char(168))
    var ar_meem = font_str_concat(font_str_char(217), font_str_char(133))
    var ar_alef = font_str_concat(font_str_char(216), font_str_char(167))
    var ar_text = font_str_concat(ar_beh, font_str_concat(ar_meem, ar_alef))
    var ar_lay = r.text_system_layout(arsys, FONT_KIND_UI, 0, 10.0, ar_text)
    check(ar_lay.status == 1 && ar_lay.line.glyphs.len() == 3 && ar_lay.line.clusters.len() == 3 && near(ar_lay.width, 18.0), 'text_system_layout Arabic joining layout')
    check(ar_lay.line.glyphs[0].id == 5 && ar_lay.line.glyphs[1].id == 12 && ar_lay.line.glyphs[2].id == 9, 'text_system_layout Arabic forms in visual order')
    var ar_single = r.text_system_layout(arsys, FONT_KIND_UI, 0, 10.0, ar_beh)
    check(ar_single.status == 1 && ar_single.line.glyphs.len() == 1 && ar_single.line.glyphs[0].id == 6 && near(ar_single.width, 6.0), 'text_system_layout Arabic isolated form')
    var ar_two = font_str_concat(ar_beh, ar_beh)
    var ar_two_lay = r.text_system_layout(arsys, FONT_KIND_UI, 0, 10.0, ar_two)
    check(ar_two_lay.status == 1 && ar_two_lay.line.glyphs.len() == 2 && ar_two_lay.line.glyphs[0].id == 7 && ar_two_lay.line.glyphs[1].id == 9, 'text_system_layout Arabic two-letter join')
    var multiset = font_set_default()
    multiset.ui.push(font_spec_name('MultiSans'))
    var multisys = font_system_load_catalog(multiset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var multi_lay = r.text_system_layout(multisys, FONT_KIND_UI, 0, 10.0, 'AB')
    check(multi_lay.status == 1 && multi_lay.line.glyphs.len() == 3 && multi_lay.line.glyphs[0].id == 2 && multi_lay.line.glyphs[1].id == 3 && multi_lay.line.glyphs[2].id == 2, 'text_system_layout MultipleSubst glyph expansion')
    check(multi_lay.line.clusters.len() == 2 && multi_lay.line.clusters[0].start == 0 && multi_lay.line.clusters[0].end == 1 && near(multi_lay.line.clusters[0].w, 9.0) && near(multi_lay.line.clusters[1].w, 6.0), 'text_system_layout groups expanded glyphs in source cluster')
    check(multi_lay.line.glyphs[0].base == 65 && multi_lay.line.glyphs[1].base == 65 && multi_lay.line.glyphs[2].base == 66 && near(multi_lay.width, 15.0), 'text_system_layout MultipleSubst clusters/base chars/width')
    var altset = font_set_default()
    altset.ui.push(font_spec_name('AltSans'))
    var altsys = font_system_load_catalog(altset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var alt_lay = r.text_system_layout(altsys, FONT_KIND_UI, 0, 10.0, 'AB')
    check(alt_lay.status == 1 && alt_lay.line.glyphs.len() == 2 && alt_lay.line.glyphs[0].id == 2 && alt_lay.line.glyphs[1].id == 2 && near(alt_lay.width, 12.0), 'text_system_layout AlternateSubst uses first alternate')
    var chainset = font_set_default()
    chainset.ui.push(font_spec_name('ChainSans'))
    var chainsys = font_system_load_catalog(chainset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    var chain_lay = r.text_system_layout(chainsys, FONT_KIND_UI, 0, 10.0, 'ABC')
    check(chain_lay.status == 1 && chain_lay.line.glyphs.len() == 3 && chain_lay.line.glyphs[0].id == 1 && chain_lay.line.glyphs[1].id == 4 && chain_lay.line.glyphs[2].id == 3 && near(chain_lay.width, 18.0), 'text_system_layout ChainContextSubst calt chain')

    // text_system_layout integration: GSUB ligature, GPOS marks and script selection.
    var tl_lig = r.text_system_layout(lsys, FONT_KIND_UI, 0, 10.0, 'AV')
    check(tl_lig.status == 1 && tl_lig.line.glyphs.len() == 1 && tl_lig.line.glyphs[0].id == 3 && tl_lig.line.clusters.len() == 1, 'text_system_layout applies GSUB ligature')
    check(tl_lig.line.clusters[0].start == 0 && tl_lig.line.clusters[0].end == 2 && near(tl_lig.width, 6.0), 'text_system_layout ligature keeps merged cluster span')
    var acute_bytes = font_str_concat(font_str_char(204), font_str_char(129))
    var dia_bytes = font_str_concat(font_str_char(204), font_str_char(136))
    var tl_mark_text = font_str_concat('A', font_str_concat(acute_bytes, dia_bytes))
    var tl_mark = r.text_system_layout(msys, FONT_KIND_UI, 0, 10.0, tl_mark_text)
    check(tl_mark.status == 1 && tl_mark.line.glyphs.len() == 3 && tl_mark.line.clusters.len() == 1, 'text_system_layout keeps mark cluster with base')
    check(tl_mark.line.glyphs[0].id == 1 && tl_mark.line.glyphs[1].id == 2 && tl_mark.line.glyphs[2].id == 3 && tl_mark.line.glyphs[1].base == 65 && tl_mark.line.glyphs[2].base == 65, 'text_system_layout mark glyphs inherit base char')
    check(near(tl_mark.line.clusters[0].start as f32, 0.0) && tl_mark.line.clusters[0].end == 5 && near(tl_mark.width, 6.0), 'text_system_layout mark cluster span covers UTF-8 bytes')
    check(near(tl_mark.line.glyphs[1].x, 2.0) && near(tl_mark.line.glyphs[1].y, -1.0), 'text_system_layout applies mark-to-base offset')
    check(near(tl_mark.line.glyphs[2].x, 2.2) && near(tl_mark.line.glyphs[2].y, -1.5), 'text_system_layout applies mark-to-mark offset')
    var tl_script = r.text_system_layout(ssystem, FONT_KIND_UI, 0, 10.0, 'AV')
    check(tl_script.status == 1 && tl_script.line.clusters.len() == 2 && near(tl_script.line.clusters[0].w, 5.6) && near(tl_script.width, 11.6), 'text_system_layout uses script-selected GPOS features')

    println('font_sfnt tests:', g_pass, 'passed,', g_fail, 'failed')
}
