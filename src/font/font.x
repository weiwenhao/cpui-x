mod font

import libc
import reflect.{vec_t}

// Port of cpui-render/src/text.rs public value types: Metrics, FontWeight and
// Font (FontKind is in text/font.rs; FontKind::Custom(u8) is a tag + index).
// Nax forbids a field and method sharing a name, so CPUI's builder methods
// `.weight()`, `.italic()`, `.tabular_nums()` and `.letter_spacing()` are named
// `with_weight`, `italic_text`, `with_tabular_nums`, `with_letter_spacing`.

pub const FONT_KIND_UI = 0
pub const FONT_KIND_MONO = 1
pub const FONT_KIND_MATH = 2
pub const FONT_KIND_CUSTOM = 3

pub type font_weight_t = u16
pub fn font_weight_thin():u16 { return 100 }
pub fn font_weight_light():u16 { return 300 }
pub fn font_weight_normal():u16 { return 400 }
pub fn font_weight_medium():u16 { return 500 }
pub fn font_weight_semibold():u16 { return 600 }
pub fn font_weight_bold():u16 { return 700 }
pub fn font_weight_black():u16 { return 900 }

pub fn font_weight_step(u16 weight):int {
    var w = weight
    if w < 100 { w = 100 }
    if w > 900 { w = 900 }
    return (((w as int) + 50) / 100) - 4
}

pub type text_metrics_t = struct {
    f32 ascent
    f32 descent
    f32 cell
    f32 x_height
    f32 cap_height
}

pub fn text_metrics_on_pixel_grid(text_metrics_t m, f32 scale):text_metrics_t {
    if scale != scale || scale <= 0.0 { return m }
    var cell = libc.roundf(m.cell * scale)
    if cell < 1.0 { cell = 1.0 }
    return text_metrics_t{ascent: m.ascent, descent: m.descent, cell: cell / scale, x_height: m.x_height, cap_height: m.cap_height}
}

pub type font_t = struct {
    int kind
    int custom_index
    f32 size
    u16 weight
    bool italic
    bool tabular_nums
    f32 letter_spacing
}

pub fn font_new(int kind, f32 size):font_t {
    return font_t{kind: kind, size: size, weight: font_weight_normal()}
}
pub fn font_ui(f32 size):font_t { return font_new(FONT_KIND_UI, size) }
pub fn font_mono(f32 size):font_t { return font_new(FONT_KIND_MONO, size) }
pub fn font_math(f32 size):font_t { return font_new(FONT_KIND_MATH, size) }
pub fn font_custom(int index, f32 size):font_t {
    var f = font_new(FONT_KIND_CUSTOM, size)
    f.custom_index = index
    return f
}

pub fn finite_spacing(f32 spacing):f32 {
    if spacing != spacing { return 0.0 }
    f32 biggest = 3.4028235e38 as f32
    if spacing > biggest || spacing < -biggest { return 0.0 }
    if spacing == 0.0 { return 0.0 }
    return spacing
}

pub fn font_t.with_weight(self, u16 weight):font_t {
    var f = self
    f.weight = weight
    return f
}
pub fn font_t.bold(self):font_t { return self.with_weight(font_weight_bold()) }
pub fn font_t.italic_text(self):font_t { var f = self; f.italic = true; return f }
pub fn font_t.with_tabular_nums(self):font_t { var f = self; f.tabular_nums = true; return f }
pub fn font_t.with_letter_spacing(self, f32 spacing):font_t {
    var f = self
    f.letter_spacing = finite_spacing(spacing)
    return f
}

pub fn text_oblique_degrees():f32 { return 10.0 }
pub fn text_bold_ratio():f32 { return 0.041666668 }

// FontStyle (CPUI stores spacing as f32 bits for cache keys; f32 here).
pub type font_style_t = struct {
    int step
    bool italic
    bool tabular
    f32 spacing
}
pub type font_parts_t = struct {
    int kind
    int custom_index
    int step
    bool italic
    bool tabular
    f32 spacing
    f32 size
}

pub fn font_t.parts(self):font_parts_t {
    return font_parts_t{
        kind: self.kind,
        custom_index: self.custom_index,
        step: font_weight_step(self.weight),
        italic: self.italic,
        tabular: self.tabular_nums,
        spacing: finite_spacing(self.letter_spacing),
        size: self.size,
    }
}

// Rounds a font size to quarter pixels; returns the cache key and rounded size.
pub fn font_quantize(f32 size):(u32, f32) {
    var quarters = libc.roundf(size * 4.0)
    if quarters < 0.0 { quarters = 0.0 }
    var q = quarters as u32
    return (q, (q as f32) / 4.0)
}

// FontWeights (text/font.rs): ui/mono weights, 400 regular.
pub type font_weights_t = struct {
    u16 ui
    u16 mono
}
pub fn font_weights_uniform(u16 weight):font_weights_t {
    return font_weights_t{ui: weight, mono: weight}
}
pub fn font_weights_default():font_weights_t {
    return font_weights_uniform(font_weight_normal())
}

// Direction of a paragraph (text/line.rs). unicode-bidi is not ported; this
// scans UTF-8 and applies the first-strong rule over common RTL script ranges.
// Marked partial until full Unicode bidi tables land.
pub const TEXT_DIRECTION_LTR = 0
pub const TEXT_DIRECTION_RTL = 1

pub fn text_direction_is_rtl(int dir):bool { return dir == TEXT_DIRECTION_RTL }

pub fn text_utf8_at(string text, int i):(int, int) {
    var b = text[i] as int
    if b < 128 { return (b, i + 1) }
    if (b & 224) == 192 && i + 1 < text.len() { return (((b & 31) << 6) | (text[i + 1] as int & 63), i + 2) }
    if (b & 240) == 224 && i + 2 < text.len() { return (((b & 15) << 12) | ((text[i + 1] as int & 63) << 6) | (text[i + 2] as int & 63), i + 3) }
    if (b & 248) == 240 && i + 3 < text.len() { return (((b & 7) << 18) | ((text[i + 1] as int & 63) << 12) | ((text[i + 2] as int & 63) << 6) | (text[i + 3] as int & 63), i + 4) }
    return (b, i + 1)
}

// line.rs Direction::of: unicode_bidi::get_base_direction, Mixed taken as
// LTR (the first L, R or AL character outside isolates, up to the first
// paragraph separator).
pub fn text_direction_of(string text):int {
    return text_bidi_base_direction(text)
}

// `len` bytes at `data` as a string that does not own them, as Rust borrows a `&str`: the header is
// the caller's, deinit leaves the bytes alone (no allocator), and the bytes are not NUL-terminated.
// Valid while the header and the bytes are.
pub fn text_view(ptr<vec_t> header, anyptr data, int len):string {
    *header = vec_t{data: data, length: len, capacity: len, element_size: 1, hash: @reflect_hash(string), allocator: 0 as anyptr}
    return header as anyptr as string
}
