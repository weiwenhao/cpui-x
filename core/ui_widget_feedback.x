mod core

import cpui.render as render
import cpui.icons as icons

// Port of crates/cpui/src/ui/feedback.rs and (badge/alert tone helpers):
// Tone colors, Badge/Alert style resolution, badge close tint and size,
// spinner head/alpha/segments and kbd cap metrics.

pub const TONE_NEUTRAL = 0
pub const TONE_ACCENT = 1
pub const TONE_SUCCESS = 2
pub const TONE_WARNING = 3
pub const TONE_DANGER = 4

// The color of a tone but the neutral one.
fn ui_tone_color(int tone, ptr<theme_t> t):render.color_t {
    if tone == TONE_SUCCESS { return t.success }
    if tone == TONE_WARNING { return t.warning }
    if tone == TONE_DANGER { return t.danger }
    return t.accent
}

fn ui_tone_strength(int tone):f32 {
    if tone == TONE_WARNING { return 0.16 }
    return 0.14
}

// Tone::colors: (tinted background, readable text).
pub fn ui_tone_colors(int tone, theme_t t):(render.color_t, render.color_t) {
    if tone == TONE_NEUTRAL { return (t.muted, t.foreground) }
    var color = ui_tone_color(tone, &t)
    var strength = ui_tone_strength(tone)
    var tint = t.background.mix(color.alpha(1.0), strength).alpha(1.0)
    var text = theme_readable(color, tint, t.foreground)
    return (color.alpha(strength), text)
}

// The text of a tone that was worked out last, and what for.
type ui_tone_seen_t = struct {
    render.color_t color
    render.color_t background
    render.color_t foreground
    render.color_t text
}

// ui_tone_colors in the theme of the moment. Which text is readable takes a few hundred operations to find, and the
// next badge mostly asks the same.
fn ui_core_t.tone_colors(*self, int tone):(render.color_t, render.color_t) {
    var t = &self.theme
    if tone == TONE_NEUTRAL { return (t.muted, t.foreground) }
    var color = ui_tone_color(tone, t)
    var seen = &self.tones[tone]
    if !color_same_bits(&seen.color, &color) || !color_same_bits(&seen.background, &t.background) || !color_same_bits(&seen.foreground, &t.foreground) {
        *seen = ui_tone_seen_t{color: color, background: t.background, foreground: t.foreground, text: ui_tone_colors(tone, *t)[1]}
    }
    return (color.alpha(ui_tone_strength(tone)), seen.text)
}

// Tone::icon: the icon of the tone, an icons.ICON_* IconName.
pub fn ui_tone_icon(int tone):int {
    if tone == TONE_SUCCESS { return icons.ICON_SUCCESS }
    if tone == TONE_WARNING { return icons.ICON_WARNING }
    if tone == TONE_DANGER { return icons.ICON_ERROR }
    return icons.ICON_INFO
}

fn ui_badge_box(render.color_t bg, bool closable):style_t {
    var s = style_row().px(8.0).py(2.0).with_gap(4.0).bg(bg).rounded(9999.0)
    // The close button's circle is as far from the end as from the top and bottom.
    if closable { s = s.pr(2.0) }
    return s
}

pub fn ui_badge_close_tint(bool pressed, f32 hover):f32 {
    if pressed { return 0.2 as f32 }
    return 0.12 * hover
}

pub fn ui_badge_close_style(theme_t t, f32 size, render.color_t color, f32 tint, bool disabled, f32 ring):style_t {
    return style_row().size(sizing_fixed(size), sizing_fixed(size)).center().rounded(size / 2.0).bg(color.alpha(tint)).dimmed(t, disabled).focus_ring(t, ring)
}

fn ui_alert_box(render.color_t bg, f32 radius):style_t {
    return style_row().w_fill().items_start().px(12.0).py(10.0).with_gap(10.0).bg(bg).rounded(radius)
}

// The closable alert's close slot sits on the first line, taking no more
// height than it and its icon against the padding.
pub fn ui_alert_close_style(theme_t t, f32 line):style_t {
    var overhang = (t.control_height_sm - line) / 2.0
    return style_row().my(-overhang).mr(-t.spacing / 2.0)
}

pub fn ui_spinner_head(f64 elapsed):int {
    var n = (elapsed * 8.0) as i64
    var h = n % 8
    if h < 0 { h += 8 }
    return h as int
}

// Opacity of spoke i when head is the leading spoke: 1 at head, fading by
// 0.85 around the eight spokes.
pub fn ui_spinner_alpha(int head, int i):f32 {
    var age = (head + 8 - i) % 8
    if age < 0 { age += 8 }
    return 1.0 - (age as f32) / (8.0 as f32) * 0.85
}

pub type spinner_segment_t = struct {
    f32 x0
    f32 y0
    f32 x1
    f32 y1
    f32 width
}

pub fn ui_spinner_segment(f32 size, int i):spinner_segment_t {
    var angle = (i as f32) / (8.0 as f32) * (6.2831855 as f32)
    var sc = render.sin_cos(angle)
    var sn = sc[0]
    var cs = sc[1]
    var c = size / 2.0
    var r0 = size * 0.22
    var r1 = size * 0.45
    return spinner_segment_t{x0: c + r0 * cs, y0: c + r0 * sn, x1: c + r1 * cs, y1: c + r1 * sn, width: size * 0.1}
}

pub fn ui_kbd_cap_size(theme_t t):f32 { return t.font_size_sm + 8.0 }

pub fn ui_kbd_style(theme_t t):style_t {
    var cap = ui_kbd_cap_size(t)
    return style_row().h_px(cap).min_w(cap).px(5.0).center().bg(t.muted).rounded(t.radius_sm)
}
