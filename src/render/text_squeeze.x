mod render

// Port of cpui-render/src/text/squeeze.rs pure rules (Blank, Trim, candidate,
// blank_of, and the glyph-driven trim decision). The GlyphCache lookup/trim_at
// ink measurement remains with the glyph cache.

pub const SQUEEZE_BLANK_LEFT = 0
pub const SQUEEZE_BLANK_RIGHT = 1
pub const SQUEEZE_BLANK_NEITHER = 2

pub type squeeze_trim_t = struct {
    f32 width
    bool first
}
pub type squeeze_trim_option_t = struct {
    bool ok
    squeeze_trim_t value
}

pub fn squeeze_candidate(int c):bool {
    return (c >= 0x2018 && c <= 0x201f) || (c >= 0x3001 && c <= 0x303f) || (c >= 0xff01 && c <= 0xff0f) || (c >= 0xff1a && c <= 0xff1f) || (c >= 0xff3b && c <= 0xff3d) || (c >= 0xff5b && c <= 0xff65)
}

pub fn squeeze_blank_of(f32 ink0, f32 ink1, f32 advance):int {
    var mid = advance / 2.0
    var slack = advance * 0.06
    if ink1 <= mid + slack { return SQUEEZE_BLANK_RIGHT }
    if ink0 >= mid - slack { return SQUEEZE_BLANK_LEFT }
    return SQUEEZE_BLANK_NEITHER
}

pub fn squeeze_trim(f32 size, f32 a_width, f32 b_width, int a_blank, int b_blank):squeeze_trim_option_t {
    var none = squeeze_trim_option_t{}
    if a_width < size * 0.9 || b_width < size * 0.9 { return none }
    var half = size / 2.0
    if a_blank == SQUEEZE_BLANK_RIGHT && (b_blank == SQUEEZE_BLANK_LEFT || b_blank == SQUEEZE_BLANK_RIGHT) {
        return squeeze_trim_option_t{ok: true, value: squeeze_trim_t{width: half, first: true}}
    }
    if a_blank == SQUEEZE_BLANK_LEFT && b_blank == SQUEEZE_BLANK_LEFT {
        return squeeze_trim_option_t{ok: true, value: squeeze_trim_t{width: half, first: false}}
    }
    return none
}
