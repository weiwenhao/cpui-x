mod core

import cpui.render as render

// Port of crates/cpui/src/style.rs Style struct/builders (first main batch).
// Nax has no Option/Into<Sizing>/Length traits: options are has_* flags, and
// builders take f32 lengths or sizing_t. Methods named like fields are suffixed
// with `with_` where Nax would reject the collision (documented in ledger).

// Fields are grouped and ordered by alignment, as rustc lays Style out: what paints the box,
// then what lays it out, so a layout pass reads fewer cache lines of each node.
pub type style_t = struct {
    style_gradient_t gradient
    render.color_t background
    render.corners_t radius
    render.color_t border_color
    render.color_t ring_color
    shadow_t shadow
    f32 border_width
    f32 shadow_offset_x
    f32 shadow_spread
    f32 ring_width
    f32 opacity
    bool has_background
    bool has_gradient
    bool has_border
    bool has_shadow
    bool has_ring
    bool clip
    u8 border_style
    u8 direction
    u8 main
    u8 cross
    u8 align_self
    u8 justify_self
    sizing_t width
    sizing_t height
    edges_t padding
    edges_t margin
    inset_t inset
    f32 min_width
    f32 max_width
    f32 min_height
    f32 max_height
    f32 gap
    f32 column_min
    f32 aspect_ratio
    f32 gap_x
    f32 gap_y
    f32 layout_priority
    u32 columns
    u32 col_span
    f32 offset_x
    f32 offset_y
    bool wrap
    bool has_align_self
    bool has_justify_self
    bool has_aspect_ratio
    bool has_gap_x
    bool has_gap_y
    bool absolute
    // Fills the last word, so that no byte of a style is left to chance.
    bool spare
}

pub fn style_default():style_t {
    var s = style_t{}
    style_defaults_on_zero(&s)
    return s
}

fn style_defaults_on_zero(ptr<style_t> s):void {
    s.direction = DIRECTION_COLUMN
    s.width.kind = SIZING_FIT
    s.height.kind = SIZING_FIT
    s.max_width = 3.4028235e38
    s.max_height = 3.4028235e38
    s.main = ALIGN_START
    s.cross = ALIGN_START
    s.opacity = 1.0
    s.col_span = 1
}
pub fn style_row():style_t { var s = style_default(); s.direction = DIRECTION_ROW; s.cross = ALIGN_CENTER; return s }
pub fn style_stack():style_t { var s = style_default(); s.direction = DIRECTION_STACK; return s }
pub fn style_column():style_t { return style_default() }
pub fn style_grid_cols(u32 columns):style_t {
    var s = style_default()
    s.direction = DIRECTION_ROW
    s.width = sizing_fill()
    s.wrap = true
    if columns < 1 { s.columns = 1 } else { s.columns = columns }
    return s
}
pub fn style_grid(f32 column_min):style_t {
    var s = style_default()
    s.direction = DIRECTION_ROW
    s.width = sizing_fill()
    s.wrap = true
    var m = column_min
    if m < 1.0 { m = 1.0 }
    s.column_min = m
    return s
}

pub fn style_t.w(self, sizing_t width):style_t { var s = self; s.width = width; return s }
pub fn style_t.w_px(self, f32 width):style_t { return self.w(sizing_fixed(width)) }
pub fn style_t.h(self, sizing_t height):style_t { var s = self; s.height = height; return s }
pub fn style_t.h_px(self, f32 height):style_t { return self.h(sizing_fixed(height)) }
pub fn style_t.size(self, sizing_t width, sizing_t height):style_t { var s = self; s.width = width; s.height = height; return s }
pub fn style_t.w_fill(self):style_t { return self.w(sizing_fill()) }
pub fn style_t.h_fill(self):style_t { return self.h(sizing_fill()) }
pub fn style_t.fill(self):style_t { return self.w_fill().h_fill() }
pub fn style_t.min_w(self, f32 v):style_t { var s = self; s.min_width = v; return s }
pub fn style_t.max_w(self, f32 v):style_t { var s = self; s.max_width = v; return s }
pub fn style_t.min_h(self, f32 v):style_t { var s = self; s.min_height = v; return s }
pub fn style_t.max_h(self, f32 v):style_t { var s = self; s.max_height = v; return s }

pub fn style_t.p(self, f32 v):style_t { var s = self; s.padding = edges_all(v); return s }
pub fn style_t.px(self, f32 v):style_t { var s = self; s.padding.left = v; s.padding.right = v; return s }
pub fn style_t.py(self, f32 v):style_t { var s = self; s.padding.top = v; s.padding.bottom = v; return s }
pub fn style_t.pt(self, f32 v):style_t { var s = self; s.padding.top = v; return s }
pub fn style_t.pr(self, f32 v):style_t { var s = self; s.padding.right = v; return s }
pub fn style_t.pb(self, f32 v):style_t { var s = self; s.padding.bottom = v; return s }
pub fn style_t.pl(self, f32 v):style_t { var s = self; s.padding.left = v; return s }
pub fn style_t.with_padding_edges(self, edges_t e):style_t { var s = self; s.padding = e; return s }
pub fn style_t.with_margin_edges(self, edges_t e):style_t { var s = self; s.margin = e; return s }
pub fn style_t.m(self, f32 v):style_t { var s = self; s.margin = edges_all(v); return s }
pub fn style_t.mx(self, f32 v):style_t { var s = self; s.margin.left = v; s.margin.right = v; return s }
pub fn style_t.my(self, f32 v):style_t { var s = self; s.margin.top = v; s.margin.bottom = v; return s }
pub fn style_t.mt(self, f32 v):style_t { var s = self; s.margin.top = v; return s }
pub fn style_t.mr(self, f32 v):style_t { var s = self; s.margin.right = v; return s }
pub fn style_t.mb(self, f32 v):style_t { var s = self; s.margin.bottom = v; return s }
pub fn style_t.ml(self, f32 v):style_t { var s = self; s.margin.left = v; return s }

pub fn style_t.with_gap(self, f32 v):style_t { var s = self; s.gap = v; return s }
pub fn style_t.with_gap_x(self, f32 v):style_t { var s = self; s.has_gap_x = true; s.gap_x = v; return s }
pub fn style_t.with_gap_y(self, f32 v):style_t { var s = self; s.has_gap_y = true; s.gap_y = v; return s }
pub fn style_t.gaps_x(*self):f32 { if self.has_gap_x { return self.gap_x }; return self.gap }
pub fn style_t.gaps_y(*self):f32 { if self.has_gap_y { return self.gap_y }; return self.gap }

pub fn style_t.justify_start(self):style_t { var s = self; s.main = ALIGN_START; return s }
pub fn style_t.justify_center(self):style_t { var s = self; s.main = ALIGN_CENTER; return s }
pub fn style_t.justify_end(self):style_t { var s = self; s.main = ALIGN_END; return s }
pub fn style_t.justify_between(self):style_t { var s = self; s.main = ALIGN_BETWEEN; return s }
pub fn style_t.justify_around(self):style_t { var s = self; s.main = ALIGN_AROUND; return s }
pub fn style_t.justify_evenly(self):style_t { var s = self; s.main = ALIGN_EVENLY; return s }
pub fn style_t.items_start(self):style_t { var s = self; s.cross = ALIGN_START; return s }
pub fn style_t.items_center(self):style_t { var s = self; s.cross = ALIGN_CENTER; return s }
pub fn style_t.items_end(self):style_t { var s = self; s.cross = ALIGN_END; return s }
pub fn style_t.items_stretch(self):style_t { var s = self; s.cross = ALIGN_STRETCH; return s }
pub fn style_t.items_baseline(self):style_t { var s = self; s.cross = ALIGN_BASELINE; return s }
pub fn style_t.self_start(self):style_t { var s = self; s.has_align_self = true; s.align_self = ALIGN_START; return s }
pub fn style_t.self_center(self):style_t { var s = self; s.has_align_self = true; s.align_self = ALIGN_CENTER; return s }
pub fn style_t.self_end(self):style_t { var s = self; s.has_align_self = true; s.align_self = ALIGN_END; return s }
pub fn style_t.self_stretch(self):style_t { var s = self; s.has_align_self = true; s.align_self = ALIGN_STRETCH; return s }
pub fn style_t.center(self):style_t { return self.items_center().justify_center() }
pub fn style_t.flex_row(self):style_t { var s = self; s.direction = DIRECTION_ROW; return s }
pub fn style_t.flex_col(self):style_t { var s = self; s.direction = DIRECTION_COLUMN; return s }
pub fn style_t.flex_wrap(self):style_t { var s = self; s.wrap = true; return s }
pub fn style_t.with_wrap(self):style_t { var s = self; s.wrap = true; return s }

pub fn style_t.bg(self, render.color_t color):style_t { var s = self; s.has_background = true; s.background = color; return s }
pub fn style_t.corners(self, render.corners_t radius):style_t { var s = self; s.radius = radius; return s }
pub fn style_t.rounded(self, f32 radius):style_t { var s = self; s.radius = render.corners_all(radius); return s }
pub fn style_t.rounded_md(self):style_t { return self.rounded(6.0) }
pub fn style_t.border(self, f32 width, render.color_t color):style_t { var s = self; s.has_border = true; s.border_width = width; s.border_color = color; return s }
pub fn style_t.border_dashed(self):style_t { var s = self; s.border_style = BORDER_DASHED; return s }
pub fn style_t.border_dotted(self):style_t { var s = self; s.border_style = BORDER_DOTTED; return s }
pub fn style_t.border_solid(self):style_t { var s = self; s.border_style = BORDER_SOLID; return s }
pub fn style_t.overflow_hidden(self):style_t { var s = self; s.clip = true; s.wrap = s.wrap; return s }
pub fn style_t.with_opacity(self, f32 opacity):style_t { var o = opacity; if o < 0.0 { o = 0.0 }; if o > 1.0 { o = 1.0 }; var s = self; s.opacity = o; return s }
// Style::shadow: box_shadow with a vertical offset only, so it replaces any shadow set before.
pub fn style_t.with_shadow(self, f32 blur, f32 offset, render.color_t color):style_t {
    return self.box_shadow(box_shadow_new(blur, color).with_offset(0.0, offset))
}
pub fn style_t.ring(self, f32 width, render.color_t color):style_t { var s = self; s.has_ring = true; s.ring_width = width; s.ring_color = color; return s }
pub fn style_t.with_layout_priority(self, f32 p):style_t { var s = self; s.layout_priority = p; return s }
pub fn style_t.with_col_span(self, u32 columns):style_t { var s = self; s.col_span = columns; return s }
pub fn style_t.with_aspect_ratio(self, f32 ratio):style_t { var s = self; s.has_aspect_ratio = true; s.aspect_ratio = ratio; return s }
pub fn style_t.offset(self, f32 x, f32 y):style_t { var s = self; s.offset_x = x; s.offset_y = y; return s }
pub fn style_t.set_absolute(self):style_t { var s = self; s.absolute = true; return s }
pub fn style_t.top(self, f32 v):style_t { var s = self; s.inset.has_top = true; s.inset.top = v; return s }
pub fn style_t.right(self, f32 v):style_t { var s = self; s.inset.has_right = true; s.inset.right = v; return s }
pub fn style_t.bottom(self, f32 v):style_t { var s = self; s.inset.has_bottom = true; s.inset.bottom = v; return s }
pub fn style_t.left(self, f32 v):style_t { var s = self; s.inset.has_left = true; s.inset.left = v; return s }
pub fn style_t.with_inset(self, f32 v):style_t {
    var s = self
    s.inset.has_left = true; s.inset.left = v
    s.inset.has_right = true; s.inset.right = v
    s.inset.has_top = true; s.inset.top = v
    s.inset.has_bottom = true; s.inset.bottom = v
    return s
}

pub fn style_t.justify_self_start(self):style_t { var s = self; s.has_justify_self = true; s.justify_self = ALIGN_START; return s }
pub fn style_t.justify_self_center(self):style_t { var s = self; s.has_justify_self = true; s.justify_self = ALIGN_CENTER; return s }
pub fn style_t.justify_self_end(self):style_t { var s = self; s.has_justify_self = true; s.justify_self = ALIGN_END; return s }

pub fn style_t.rounded_t(self, f32 radius):style_t {
    var s = self
    s.radius.top_left = radius; s.radius.top_right = radius
    return s
}
pub fn style_t.rounded_r(self, f32 radius):style_t {
    var s = self
    s.radius.top_right = radius; s.radius.bottom_right = radius
    return s
}
pub fn style_t.rounded_b(self, f32 radius):style_t {
    var s = self
    s.radius.bottom_right = radius; s.radius.bottom_left = radius
    return s
}
pub fn style_t.rounded_l(self, f32 radius):style_t {
    var s = self
    s.radius.top_left = radius; s.radius.bottom_left = radius
    return s
}
pub fn style_t.rounded_tl(self, f32 radius):style_t { var s = self; s.radius.top_left = radius; return s }
pub fn style_t.rounded_tr(self, f32 radius):style_t { var s = self; s.radius.top_right = radius; return s }
pub fn style_t.rounded_br(self, f32 radius):style_t { var s = self; s.radius.bottom_right = radius; return s }
pub fn style_t.rounded_bl(self, f32 radius):style_t { var s = self; s.radius.bottom_left = radius; return s }

pub fn style_t.inset_x(self, f32 distance):style_t {
    var s = self
    s.inset.has_left = true; s.inset.left = distance
    s.inset.has_right = true; s.inset.right = distance
    return s
}
pub fn style_t.inset_y(self, f32 distance):style_t {
    var s = self
    s.inset.has_top = true; s.inset.top = distance
    s.inset.has_bottom = true; s.inset.bottom = distance
    return s
}
pub fn style_t.box_shadow(self, box_shadow_t sh):style_t {
    var s = self
    s.has_shadow = true
    s.shadow = shadow_t{blur: sh.blur, offset: sh.offset_y, color: sh.color}
    s.shadow_offset_x = sh.offset_x
    s.shadow_spread = sh.spread
    return s
}

pub fn style_t.bg_gradient(self, style_gradient_t gradient):style_t {
    var s = self
    s.has_gradient = true
    s.gradient = gradient
    return s
}

pub fn style_t.focus_ring(self, theme_t theme, f32 t):style_t {
    if t <= 0.0 { return self }
    return self.ring(3.0, theme.ring.alpha(theme.ring.a * t))
}

pub fn style_t.field_frame(self, theme_t theme, f32 hover, f32 focus, f32 ring, bool invalid):style_t {
    if !invalid {
        var border = theme.border.mix(theme.border_strong, hover).mix(theme.accent, focus)
        return self.border(1.0, border).focus_ring(theme, ring)
    }
    var s = self.border(1.0, theme.danger)
    if ring > 0.0 { return s.ring(3.0, theme.danger.alpha(theme.ring.a * ring)) }
    return s
}

pub fn style_item(theme_t theme, f32 lit):style_t {
    var s = style_row()
    style_item_into(&s, &theme, lit)
    return s
}

// Style::item written into `s`, a style_row(): filled, at least a row tall, with the item's gap,
// padding, corners and background. Each step of a builder chain copies the whole style.
pub fn style_item_into(ptr<style_t> s, ptr<theme_t> theme, f32 lit):void {
    s.width = sizing_fill()
    s.min_height = theme.row_height
    s.gap = 8.0
    s.padding.left = 8.0
    s.padding.right = 8.0
    s.radius = render.corners_all(theme.radius_sm)
    s.has_background = true
    s.background = theme.muted.alpha(lit)
}

pub fn style_t.dimmed(self, theme_t theme, bool disabled):style_t {
    if disabled { return self.with_opacity(theme.disabled_opacity) }
    return self
}

pub fn style_t.main_gap(*self):f32 {
    if self.direction == DIRECTION_ROW { return self.gaps_x() }
    if self.direction == DIRECTION_COLUMN { return self.gaps_y() }
    return 0.0
}

pub type style_shadow_option_t = struct {
    bool ok
    box_shadow_t value
}
fn style_float_finite(f32 v):bool { return float_finite(v) }

// CPUI Style::outer_shadow: shadow only when blur >= 0 and all offsets/spread finite.
pub fn style_t.outer_shadow(*self):style_shadow_option_t {
    var none = style_shadow_option_t{}
    if !self.has_shadow { return none }
    var s = self.shadow
    if s.blur < 0.0 || !style_float_finite(s.blur) || !style_float_finite(self.shadow_offset_x) || !style_float_finite(s.offset) || !style_float_finite(self.shadow_spread) { return none }
    return style_shadow_option_t{ok: true, value: box_shadow_t{blur: s.blur, offset_x: self.shadow_offset_x, offset_y: s.offset, spread: self.shadow_spread, color: s.color}}
}
pub fn style_t.visible_shadow(*self):style_shadow_option_t {
    var o = self.outer_shadow()
    if !o.ok { return o }
    var s = o.value
    if s.color.a > (0.0 as f32) && (s.blur > (0.0 as f32) || s.offset_x != (0.0 as f32) || s.offset_y != (0.0 as f32) || s.spread > (0.0 as f32)) { return o }
    return style_shadow_option_t{}
}
// Style::visible_shadow().is_some(), without building the shadow: outer_shadow's blur >= 0 and finite blur, offsets and
// spread, then visible_shadow's alpha and a blur, an offset or a spread.
pub fn style_t.shadow_visible(*self):bool {
    if !self.has_shadow { return false }
    var blur = self.shadow.blur
    var ox = self.shadow_offset_x
    var oy = self.shadow.offset
    var spread = self.shadow_spread
    if blur < 0.0 || !style_float_finite(blur) || !style_float_finite(ox) || !style_float_finite(oy) || !style_float_finite(spread) { return false }
    return self.shadow.color.a > (0.0 as f32) && (blur > (0.0 as f32) || ox != (0.0 as f32) || oy != (0.0 as f32) || spread > (0.0 as f32))
}
pub fn style_t.has_outset(*self):bool {
    if self.has_ring && self.ring_width > (0.0 as f32) { return true }
    return self.shadow_visible()
}

// CPUI Style::when / when_some: Nax has no capturing closures; these take a
// function pointer (no captured state). Nax x parses fn types but call sites
// vary, so the helper is exercised by core_style_test.x.
pub type style_map_fn_t = fn(style_t):style_t
pub fn style_t.when_do(self, bool condition, style_map_fn_t f):style_t {
    if condition { return f(self) }
    return self
}

pub type style_f32_fn_t = fn(style_t, f32):style_t
// CPUI when_some<T> with an optional f32 (has flag replaces Option).
pub fn style_t.when_some_f32(self, bool has, f32 value, style_f32_fn_t f):style_t {
    if has { return f(self, value) }
    return self
}
