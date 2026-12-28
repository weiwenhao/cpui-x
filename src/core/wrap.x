mod core

import libc
import cpui.src.font.{text_metrics_t}

// Port of crates/cpui/src/wrap.rs first part: line_advance, LineBox,
// align_offset. Paragraph direction/line breaking/unicode wrap follows.

pub fn line_advance(f32 line, f32 size):f32 {
    var v = size * 1.5
    if v < line { v = line }
    return libc.roundf(v)
}

pub type line_box_t = struct {
    f32 line
    f32 advance
    f32 glyphs
}

pub fn line_box_new(text_metrics_t m, f32 size, bool has_line_height, f32 line_height):line_box_t {
    var glyphs = libc.ceilf(m.ascent + m.descent)
    var line = glyphs
    var advance = line_advance(glyphs, size)
    if has_line_height {
        line = line_height
        if line < 0.0 { line = 0.0 }
        advance = line
    }
    return line_box_t{line: line, advance: advance, glyphs: glyphs}
}
pub fn line_box_t.height(self, int lines):f32 {
    var n = lines
    if n < 1 { n = 1 }
    return self.line + self.advance * ((n - 1) as f32)
}
pub fn line_box_t.glyph_top(self):f32 { return (self.line - self.glyphs) / 2.0 }
pub fn line_box_t.overflow(self):f32 {
    var g = -self.glyph_top()
    if g < 0.0 { g = 0.0 }
    return g
}

// CPUI align_offset: right-to-left lines start on the right.
pub fn wrap_align_offset(int align, f32 free, bool rtl):f32 {
    if align == ALIGN_CENTER { return free / 2.0 }
    if align == ALIGN_END { if rtl { return 0.0 }; return free }
    if rtl { return free }
    return 0.0
}
