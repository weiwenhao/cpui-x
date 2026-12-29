mod font

// A component of a composite glyph, as the loaders of outlines read it.
type glyf_component_t = struct {
    int flags
    int glyph
    // An offset (flag 2), or two points to lay on each other.
    int arg1
    int arg2
    // Its transform in 16.16, when it has one, and the lengths FreeType takes for its axes.
    bool has_xform
    int xx
    int xy
    int yx
    int yy
    int hx
    int hy
}

type glyf_component_list_t = struct {
    // -1 when the list does not end before the glyph does.
    int count
    // Where the list ends, and whether instructions follow.
    int end
    bool has_instructions
}

// The components listed from `pos`.
fn glyf_components(font_sfnt_t f, int pos, int limit):glyf_component_list_t {
    var l = glyf_component_list_t{}
    for true {
        if pos + 4 > limit { return glyf_component_list_t{count: -1} }
        var flags = fv_u16(f, pos)
        pos += 4
        if (flags & 1) != 0 { pos += 4 } else { pos += 2 }
        if (flags & 8) != 0 { pos += 2 } else if (flags & 0x40) != 0 { pos += 4 } else if (flags & 0x80) != 0 { pos += 8 }
        if (flags & 0x100) != 0 { l.has_instructions = true }
        l.count += 1
        if (flags & 0x20) == 0 { break }
    }
    l.end = pos
    return l
}

// The component at `at`, which moves to the next.
fn glyf_component(font_sfnt_t f, ptr<int> at):glyf_component_t {
    var pos = *at
    var flags = fv_u16(f, pos)
    var c = glyf_component_t{flags: flags, glyph: fv_u16(f, pos + 2), xx: 65536, yy: 65536, hx: 65536, hy: 65536}
    pos += 4
    if (flags & 1) != 0 {
        if (flags & 2) != 0 {
            c.arg1 = fv_i16(f, pos)
            c.arg2 = fv_i16(f, pos + 2)
        } else {
            c.arg1 = fv_u16(f, pos)
            c.arg2 = fv_u16(f, pos + 2)
        }
        pos += 4
    } else {
        if (flags & 2) != 0 {
            c.arg1 = fv_i8(f, pos)
            c.arg2 = fv_i8(f, pos + 1)
        } else {
            c.arg1 = font_sfnt_u8(f.data, f.len, pos)
            c.arg2 = font_sfnt_u8(f.data, f.len, pos + 1)
        }
        pos += 2
    }
    c.has_xform = (flags & 0xC8) != 0
    // F2Dot14 widened to 16.16.
    if (flags & 8) != 0 {
        c.xx = fv_i16(f, pos) * 4
        c.yy = c.xx
        c.hx = cff_abs(c.xx)
        c.hy = c.hx
        pos += 2
    } else if (flags & 0x40) != 0 {
        c.xx = fv_i16(f, pos) * 4
        c.yy = fv_i16(f, pos + 2) * 4
        c.hx = cff_abs(c.xx)
        c.hy = cff_abs(c.yy)
        pos += 4
    } else if (flags & 0x80) != 0 {
        c.xx = fv_i16(f, pos) * 4
        c.yx = fv_i16(f, pos + 2) * 4
        c.xy = fv_i16(f, pos + 4) * 4
        c.yy = fv_i16(f, pos + 6) * 4
        c.hx = fv26_hypot(c.xx, c.xy)
        c.hy = fv26_hypot(c.yy, c.yx)
        pos += 8
    }
    *at = pos
    return c
}

// FreeType's estimate of a basis vector's length (hypot_fixed), in 16.16.
fn fv26_hypot(int a, int b):int {
    if a < 0 { a = -a }
    if b < 0 { b = -b }
    if a > b { return a + ((3 * b) >> 3) }
    return b + ((3 * a) >> 3)
}

// 16.16 as a float: exact, for what was F2Dot14.
fn fv_from_fixed(int v):f32 { return ((v as f64) / 65536.0) as f32 }
