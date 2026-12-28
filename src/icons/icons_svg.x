mod icons

import allocator as ac
import libc

// Port of crates/cpui-icons/src/svg.rs: IconName::to_svg output, built into a
// byte buffer (Nax strings are immutable) and formatted with the same
// at-most-three-decimal, no-trailing-zero, no-negative-zero number rule.

fn icon_svg_push_text(ptr<vec<u8>> out, string s):void {
    var i = 0
    for i < s.len() {
        out.push(s[i])
        i += 1
    }
}

fn icon_svg_push_uint(ptr<vec<u8>> out, int n):void {
    if n == 0 {
        out.push(48 as u8)
        return
    }
    [u8; 16] digits = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var len = 0
    var v = n
    for v > 0 {
        digits[len] = (48 + v % 10) as u8
        len += 1
        v = v / 10
    }
    var i = len - 1
    for i >= 0 {
        out.push(digits[i])
        i -= 1
    }
}

fn icon_svg_num(ptr<vec<u8>> out, f32 v):void {
    var scaled = libc.roundf(v * 1000.0 as f32) as int
    if scaled == 0 {
        out.push(48 as u8)
        return
    }
    if scaled < 0 {
        out.push(45 as u8)
        scaled = -scaled
    }
    var whole = scaled / 1000
    var frac = scaled % 1000
    icon_svg_push_uint(out, whole)
    if frac != 0 {
        out.push(46 as u8)
        var d0 = frac / 100
        var rest = frac % 100
        var d1 = rest / 10
        var d2 = rest % 10
        out.push((48 + d0) as u8)
        if d1 != 0 || d2 != 0 { out.push((48 + d1) as u8) }
        if d2 != 0 { out.push((48 + d2) as u8) }
    }
}

pub fn icon_svg_into(int id, ptr<vec<u8>> out):bool {
    var shapes = vec<icon_shape_t>.alloc(&ac.heap, icon_shape_t{}, 0)
    var count = icon_shapes_into(id, &shapes)
    if count < 0 {
        shapes.deinit()
        return false
    }
    icon_svg_push_text(out, '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">')
    var i = 0
    for i < shapes.len() {
        var s = shapes[i]
        if s.kind == ICON_SHAPE_LINE {
            icon_svg_push_text(out, '<line x1="')
            icon_svg_num(out, s.ax)
            icon_svg_push_text(out, '" y1="')
            icon_svg_num(out, s.ay)
            icon_svg_push_text(out, '" x2="')
            icon_svg_num(out, s.bx)
            icon_svg_push_text(out, '" y2="')
            icon_svg_num(out, s.by)
            icon_svg_push_text(out, '"/>')
        } else {
            if s.kind == ICON_SHAPE_CIRCLE {
                icon_svg_push_text(out, '<circle cx="')
                icon_svg_num(out, s.ax)
                icon_svg_push_text(out, '" cy="')
                icon_svg_num(out, s.ay)
                icon_svg_push_text(out, '" r="')
                icon_svg_num(out, s.radius)
                icon_svg_push_text(out, '"/>')
            } else {
                var rad_scale = 3.141592653589793 as f32 / 180.0 as f32
                var a_rad = s.start * rad_scale
                var b_rad = s.end * rad_scale
                var ax = s.ax + s.radius * libc.cosf(a_rad)
                var ay = s.ay + s.radius * libc.sinf(a_rad)
                var bx = s.ax + s.radius * libc.cosf(b_rad)
                var by = s.ay + s.radius * libc.sinf(b_rad)
                icon_svg_push_text(out, '<path d="M')
                icon_svg_num(out, ax)
                out.push(32 as u8)
                icon_svg_num(out, ay)
                icon_svg_push_text(out, 'A')
                icon_svg_num(out, s.radius)
                out.push(32 as u8)
                icon_svg_num(out, s.radius)
                icon_svg_push_text(out, ' 0 ')
                if s.end - s.start > 180.0 as f32 { out.push(49 as u8) } else { out.push(48 as u8) }
                icon_svg_push_text(out, ' 1 ')
                icon_svg_num(out, bx)
                out.push(32 as u8)
                icon_svg_num(out, by)
                icon_svg_push_text(out, '"/>')
            }
        }
        i += 1
    }
    icon_svg_push_text(out, '</svg>')
    shapes.deinit()
    return true
}

fn icon_svg_bytes_string(vec<u8> buf):string {
    if buf.len() == 0 {
        [u8; 1] zero = [0]
        return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    }
    return string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
}

pub fn icon_svg(int id):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    icon_svg_into(id, &out)
    var text = icon_svg_bytes_string(out)
    out.deinit()
    return text
}
