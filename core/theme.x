mod core

import libc
import cpui.render as render

// Generated 1:1 port of crates/cpui/src/theme.rs Theme fields and light/dark/sizes.
// Cross-platform font sizes: pass is_macos (true on macOS: TYPE_SCALE 13/11/17/22,
// false elsewhere: 14/12/18/24) because Nax compiles one source for both.

pub type theme_t = struct {
    render.color_t background
    render.color_t foreground
    render.color_t surface
    render.color_t muted
    render.color_t muted_foreground
    render.color_t border
    render.color_t border_strong
    render.color_t accent
    render.color_t accent_hover
    render.color_t accent_active
    render.color_t accent_foreground
    render.color_t switch_thumb_off
    render.color_t secondary
    render.color_t secondary_foreground
    render.color_t danger
    render.color_t danger_hover
    render.color_t danger_active
    render.color_t danger_foreground
    render.color_t success
    render.color_t success_foreground
    render.color_t warning
    render.color_t warning_foreground
    render.color_t ring
    render.color_t shadow
    render.color_t scrim
    render.color_t tooltip
    render.color_t tooltip_foreground
    render.color_t selection
    f32 font_size
    f32 font_size_sm
    f32 font_size_heading
    f32 font_size_title
    f32 text_scale
    f32 radius_sm
    f32 radius
    f32 radius_lg
    f32 control_height_sm
    f32 control_height
    f32 control_height_lg
    f32 row_height
    f32 spacing
    f32 motion
    motion_effects_t motion_effects
    f32 disabled_opacity
}

pub fn theme_sizes(bool is_macos):theme_t {
    var t = theme_t{}
    t.background = render.color_hex(0)
    t.foreground = render.color_hex(0)
    t.surface = render.color_hex(0)
    t.muted = render.color_hex(0)
    t.muted_foreground = render.color_hex(0)
    t.border = render.color_hex(0)
    t.border_strong = render.color_hex(0)
    t.accent = render.color_hex(0)
    t.accent_hover = render.color_hex(0)
    t.accent_active = render.color_hex(0)
    t.accent_foreground = render.color_hex(0)
    t.switch_thumb_off = render.color_hex(0xffffff)
    t.secondary = render.color_hex(0)
    t.secondary_foreground = render.color_hex(0)
    t.danger = render.color_hex(0)
    t.danger_hover = render.color_hex(0)
    t.danger_active = render.color_hex(0)
    t.danger_foreground = render.color_hex(0)
    t.success = render.color_hex(0)
    t.success_foreground = render.color_hex(0)
    t.warning = render.color_hex(0)
    t.warning_foreground = render.color_hex(0)
    t.ring = render.color_hex(0)
    t.shadow = render.color_hex(0)
    t.scrim = render.color_hex(0)
    t.tooltip = render.color_hex(0)
    t.tooltip_foreground = render.color_hex(0)
    t.selection = render.color_hex(0)
    t.text_scale = 1.0
    t.radius_sm = 4.0
    t.radius = 6.0
    t.radius_lg = 10.0
    t.control_height_sm = 24.0
    t.control_height = 32.0
    t.control_height_lg = 40.0
    t.row_height = 28.0
    t.spacing = 8.0
    t.motion = 0.12
    t.motion_effects = motion_effects_all()
    t.disabled_opacity = 0.5
    t.font_size = 13.0
    t.font_size_sm = 11.0
    t.font_size_heading = 17.0
    t.font_size_title = 22.0
    if !is_macos {
        t.font_size = 14.0
        t.font_size_sm = 12.0
        t.font_size_heading = 18.0
        t.font_size_title = 24.0
    }
    return t
}

pub fn theme_light(bool is_macos):theme_t {
    var t = theme_sizes(is_macos)
    t.background = render.color_hex(0xffffff)
    t.foreground = render.color_hex(0x18181b)
    t.surface = render.color_hex(0xffffff)
    t.muted = render.color_hex(0xf4f4f5)
    t.muted_foreground = render.color_hex(0x6d6d76)
    t.border = render.color_hex(0xe4e4e7)
    t.border_strong = render.color_hex(0xc4c4cc)
    t.accent = render.color_hex(0x2563eb)
    t.accent_hover = render.color_hex(0x1d4ed8)
    t.accent_active = render.color_hex(0x1e40af)
    t.accent_foreground = render.color_hex(0xffffff)
    t.secondary = render.color_hex(0xe9e9eb)
    t.secondary_foreground = render.color_hex(0x18181b)
    t.danger = render.color_hex(0xdc2626)
    t.danger_hover = render.color_hex(0xb91c1c)
    t.danger_active = render.color_hex(0x991b1b)
    t.danger_foreground = render.color_hex(0xffffff)
    t.success = render.color_hex(0x16a34a)
    t.success_foreground = render.color_hex(0x052e16)
    t.warning = render.color_hex(0xd97706)
    t.warning_foreground = render.color_hex(0x451a03)
    t.ring = render.color_hex(0x2563eb).alpha(0.28)
    t.shadow = render.color_hex(0x000000).alpha(0.07)
    t.scrim = render.color_hex(0x000000).alpha(0.32)
    t.tooltip = render.color_hex(0x18181b)
    t.tooltip_foreground = render.color_hex(0xfafafa)
    t.selection = render.color_hex(0x2563eb).alpha(0.22)
    return t
}

pub fn theme_dark(bool is_macos):theme_t {
    var t = theme_sizes(is_macos)
    t.background = render.color_hex(0x18181b)
    t.foreground = render.color_hex(0xf4f4f5)
    t.surface = render.color_hex(0x1f1f23)
    t.muted = render.color_hex(0x27272a)
    t.muted_foreground = render.color_hex(0xa1a1aa)
    t.border = render.color_hex(0x2e2e33)
    t.border_strong = render.color_hex(0x46464e)
    t.accent = render.color_hex(0x3b82f6)
    t.accent_hover = render.color_hex(0x5b95f7)
    t.accent_active = render.color_hex(0x2563eb)
    t.accent_foreground = render.color_hex(0x000000)
    t.secondary = render.color_hex(0x333337)
    t.secondary_foreground = render.color_hex(0xf4f4f5)
    t.danger = render.color_hex(0xef4444)
    t.danger_hover = render.color_hex(0xf26363)
    t.danger_active = render.color_hex(0xdc2626)
    t.danger_foreground = render.color_hex(0x000000)
    t.success = render.color_hex(0x22c55e)
    t.success_foreground = render.color_hex(0x052e16)
    t.warning = render.color_hex(0xf59e0b)
    t.warning_foreground = render.color_hex(0x451a03)
    t.ring = render.color_hex(0x3b82f6).alpha(0.4)
    t.shadow = render.color_hex(0x000000).alpha(0.35)
    t.scrim = render.color_hex(0x000000).alpha(0.6)
    t.tooltip = render.color_hex(0xf4f4f5)
    t.tooltip_foreground = render.color_hex(0x18181b)
    t.selection = render.color_hex(0x3b82f6).alpha(0.38)
    return t
}

// Theme == Theme: every color, size and motion setting the same.
pub fn theme_t.eq(self, theme_t other):bool {
    var a = self
    var b = other
    return libc.memcmp(&a as anyptr, &b as anyptr, @sizeof(theme_t)) == 0
}

fn theme_luminance(render.color_t c):f32 { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }
pub fn theme_t.is_dark(self):bool { return theme_luminance(self.background) < 0.5 }
pub fn theme_contrast(render.color_t a, render.color_t b):f32 {
    var ar = a.r
    if ar > 0.04045 { ar = libc.powf((ar + 0.055) / 1.055, 2.4) } else { ar = ar / 12.92 }
    var ag = a.g
    if ag > 0.04045 { ag = libc.powf((ag + 0.055) / 1.055, 2.4) } else { ag = ag / 12.92 }
    var ab = a.b
    if ab > 0.04045 { ab = libc.powf((ab + 0.055) / 1.055, 2.4) } else { ab = ab / 12.92 }
    var br = b.r
    if br > 0.04045 { br = libc.powf((br + 0.055) / 1.055, 2.4) } else { br = br / 12.92 }
    var bg = b.g
    if bg > 0.04045 { bg = libc.powf((bg + 0.055) / 1.055, 2.4) } else { bg = bg / 12.92 }
    var bb = b.b
    if bb > 0.04045 { bb = libc.powf((bb + 0.055) / 1.055, 2.4) } else { bb = bb / 12.92 }
    f32 la = 0.2126 * ar + 0.7152 * ag + 0.0722 * ab
    f32 lb = 0.2126 * br + 0.7152 * bg + 0.0722 * bb
    if la > lb { return (la + 0.05) / (lb + 0.05) }
    return (lb + 0.05) / (la + 0.05)
}

pub fn theme_t.with_accent(self, render.color_t accent):theme_t {
    var white = render.color_hex(0xffffff)
    var black = render.color_hex(0x000000)
    var hover = accent.mix(black, 0.14)
    var active = accent.mix(black, 0.28)
    if self.is_dark() {
        hover = accent.mix(white, 0.16)
        active = accent.mix(black, 0.16)
    }
    var fg = black
    if theme_contrast(accent, white) >= theme_contrast(accent, black) { fg = white }
    var t = self
    t.accent = accent
    t.accent_hover = hover
    t.accent_active = active
    t.accent_foreground = fg
    t.ring = accent.alpha(self.ring.a)
    t.selection = accent.alpha(self.selection.a)
    return t
}


// BaseColor: Tailwind gray families (theme.rs).
pub const BASE_NEUTRAL = 0
pub const BASE_STONE = 1
pub const BASE_ZINC = 2
pub const BASE_GRAY = 3
pub const BASE_SLATE = 4
fn theme_base_light(int base, int idx):u32 {
    if base == 0 {
        if idx == 0 { return 0x171717 }
        if idx == 1 { return 0xf5f5f5 }
        if idx == 2 { return 0x737373 }
        if idx == 3 { return 0xe5e5e5 }
        if idx == 4 { return 0xc5c5c5 }
        if idx == 5 { return 0xeaeaea }
        if idx == 6 { return 0xfafafa }
    }
    if base == 1 {
        if idx == 0 { return 0x1c1917 }
        if idx == 1 { return 0xf5f5f4 }
        if idx == 2 { return 0x78716c }
        if idx == 3 { return 0xe7e5e4 }
        if idx == 4 { return 0xc8c4c2 }
        if idx == 5 { return 0xebeae9 }
        if idx == 6 { return 0xfafaf9 }
    }
    if base == 2 {
        if idx == 0 { return 0x18181b }
        if idx == 1 { return 0xf4f4f5 }
        if idx == 2 { return 0x71717a }
        if idx == 3 { return 0xe4e4e7 }
        if idx == 4 { return 0xc4c4cc }
        if idx == 5 { return 0xe9e9eb }
        if idx == 6 { return 0xfafafa }
    }
    if base == 3 {
        if idx == 0 { return 0x111827 }
        if idx == 1 { return 0xf3f4f6 }
        if idx == 2 { return 0x6b7280 }
        if idx == 3 { return 0xe5e7eb }
        if idx == 4 { return 0xc1c6ce }
        if idx == 5 { return 0xe9ebee }
        if idx == 6 { return 0xf9fafb }
    }
    if base == 4 {
        if idx == 0 { return 0x0f172a }
        if idx == 1 { return 0xf1f5f9 }
        if idx == 2 { return 0x64748b }
        if idx == 3 { return 0xe2e8f0 }
        if idx == 4 { return 0xbbc6d5 }
        if idx == 5 { return 0xe7ecf3 }
        if idx == 6 { return 0xf8fafc }
    }
    return 0
}

fn theme_base_dark(int base, int idx):u32 {
    if base == 0 {
        if idx == 0 { return 0x171717 }
        if idx == 1 { return 0xf5f5f5 }
        if idx == 2 { return 0x1e1e1e }
        if idx == 3 { return 0x262626 }
        if idx == 4 { return 0xa3a3a3 }
        if idx == 5 { return 0x2e2e2e }
        if idx == 6 { return 0x474747 }
        if idx == 7 { return 0x333333 }
    }
    if base == 1 {
        if idx == 0 { return 0x1c1917 }
        if idx == 1 { return 0xf5f5f4 }
        if idx == 2 { return 0x221f1d }
        if idx == 3 { return 0x292524 }
        if idx == 4 { return 0xa8a29e }
        if idx == 5 { return 0x312d2b }
        if idx == 6 { return 0x4b4743 }
        if idx == 7 { return 0x363230 }
    }
    if base == 2 {
        if idx == 0 { return 0x18181b }
        if idx == 1 { return 0xf4f4f5 }
        if idx == 2 { return 0x1f1f23 }
        if idx == 3 { return 0x27272a }
        if idx == 4 { return 0xa1a1aa }
        if idx == 5 { return 0x2e2e33 }
        if idx == 6 { return 0x46464e }
        if idx == 7 { return 0x333337 }
    }
    if base == 3 {
        if idx == 0 { return 0x111827 }
        if idx == 1 { return 0xf3f4f6 }
        if idx == 2 { return 0x18202f }
        if idx == 3 { return 0x1f2937 }
        if idx == 4 { return 0x9ca3af }
        if idx == 5 { return 0x26303f }
        if idx == 6 { return 0x3e4858 }
        if idx == 7 { return 0x2b3544 }
    }
    if base == 4 {
        if idx == 0 { return 0x0f172a }
        if idx == 1 { return 0xf1f5f9 }
        if idx == 2 { return 0x162032 }
        if idx == 3 { return 0x1e293b }
        if idx == 4 { return 0x94a3b8 }
        if idx == 5 { return 0x243043 }
        if idx == 6 { return 0x3a485c }
        if idx == 7 { return 0x283548 }
    }
    return 0
}

pub fn theme_t.with_base_color(self, int base):theme_t {
    var t = self
    if self.is_dark() {
        var background = render.color_hex(theme_base_dark(base, 0))
        var foreground = render.color_hex(theme_base_dark(base, 1))
        var surface = render.color_hex(theme_base_dark(base, 2))
        var muted = render.color_hex(theme_base_dark(base, 3))
        var muted_foreground = render.color_hex(theme_base_dark(base, 4))
        var border = render.color_hex(theme_base_dark(base, 5))
        var strong = render.color_hex(theme_base_dark(base, 6))
        var secondary = render.color_hex(theme_base_dark(base, 7))
        t.background = background
        t.foreground = foreground
        t.surface = surface
        t.muted = muted
        t.muted_foreground = muted_foreground
        t.border = border
        t.border_strong = strong
        t.secondary = secondary
        t.secondary_foreground = foreground
        t.tooltip = foreground
        t.tooltip_foreground = background
    } else {
        var foreground = render.color_hex(theme_base_light(base, 0))
        var muted = render.color_hex(theme_base_light(base, 1))
        var muted_foreground = render.color_hex(theme_base_light(base, 2))
        var border = render.color_hex(theme_base_light(base, 3))
        var strong = render.color_hex(theme_base_light(base, 4))
        var secondary = render.color_hex(theme_base_light(base, 5))
        var lightest = render.color_hex(theme_base_light(base, 6))
        t.background = render.color_hex(0xffffff)
        t.foreground = foreground
        t.surface = render.color_hex(0xffffff)
        t.muted = muted
        t.muted_foreground = muted_foreground
        t.border = border
        t.border_strong = strong
        t.secondary = secondary
        t.secondary_foreground = foreground
        t.tooltip = foreground
        t.tooltip_foreground = lightest
    }
    return t
}


fn theme_snap(f32 v, f32 steps):f32 { return libc.roundf(v * steps) / steps }
fn theme_even(f32 v):f32 { return libc.roundf(v / 2.0) * 2.0 }
fn theme_taller_by(f32 base, f32 body):f32 {
    var b = body
    if b < 14.0 { b = 14.0 }
    var a = base
    if a < 14.0 { a = 14.0 }
    var d = b - a
    if d < 0.0 { d = 0.0 }
    return d
}
fn theme_scale_size(f32 size, f32 body0, f32 body1, f32 scale):f32 {
    if size <= body0 { return theme_snap(size * scale, 1024.0) }
    return theme_snap(size + (body1 - body0), 1024.0)
}

pub fn theme_t.base_font_size(self):f32 {
    return theme_snap(self.font_size / self.text_scale, 64.0)
}

pub fn theme_t.text_size(self, f32 size):f32 {
    if self.text_scale == 1.0 { return size }
    return theme_scale_size(size, self.base_font_size(), self.font_size, self.text_scale)
}

pub fn theme_t.with_radius(self, f32 radius):theme_t {
    var r = radius
    if r < 0.0 { r = 0.0 }
    var t = self
    t.radius_sm = libc.roundf(r * 2.0 / 3.0)
    t.radius = r
    t.radius_lg = libc.roundf(r * 5.0 / 3.0)
    return t
}

fn theme_t.scaled(self, f32 scale):theme_t {
    if scale == 1.0 { return self }
    var base = self.font_size
    var body = theme_snap(self.font_size * scale, 1024.0)
    var more = theme_taller_by(base, body)
    var t = self
    t.font_size = body
    t.font_size_sm = theme_scale_size(self.font_size_sm, base, body, scale)
    t.font_size_heading = theme_scale_size(self.font_size_heading, base, body, scale)
    t.font_size_title = theme_scale_size(self.font_size_title, base, body, scale)
    t.text_scale = scale
    if more != 0.0 {
        t.control_height_sm = theme_even(self.control_height_sm + more)
        t.control_height = theme_even(self.control_height + more)
        t.control_height_lg = theme_even(self.control_height_lg + more)
        t.row_height = theme_even(self.row_height + more)
    }
    return t
}

fn theme_t.base_height(self, f32 height):f32 {
    var base = self.base_font_size()
    var more = theme_taller_by(base, self.font_size)
    if more == 0.0 { return height }
    var below = libc.floorf((height - more) / 2.0) * 2.0
    if theme_even(below + more) == height { return below }
    if theme_even(below + 2.0 + more) == height { return below + 2.0 }
    return theme_snap(height - more, 64.0)
}

fn theme_t.unscaled(self):theme_t {
    var scale = self.text_scale
    if scale == 1.0 { return self }
    var body = self.font_size
    var base = self.base_font_size()
    var size_sm = self.font_size_sm
    if size_sm <= body { size_sm = theme_snap(size_sm / scale, 64.0) } else { size_sm = theme_snap(size_sm - (body - base), 64.0) }
    var size_h = self.font_size_heading
    if size_h <= body { size_h = theme_snap(size_h / scale, 64.0) } else { size_h = theme_snap(size_h - (body - base), 64.0) }
    var size_t = self.font_size_title
    if size_t <= body { size_t = theme_snap(size_t / scale, 64.0) } else { size_t = theme_snap(size_t - (body - base), 64.0) }
    var t = self
    t.font_size = base
    t.font_size_sm = size_sm
    t.font_size_heading = size_h
    t.font_size_title = size_t
    t.text_scale = 1.0
    t.control_height_sm = self.base_height(self.control_height_sm)
    t.control_height = self.base_height(self.control_height)
    t.control_height_lg = self.base_height(self.control_height_lg)
    t.row_height = self.base_height(self.row_height)
    return t
}

pub fn theme_t.with_text_scale(self, f32 scale):theme_t {
    var s = scale
    if !float_finite(s) { s = 1.0 }
    if s < 0.5 { s = 0.5 }
    if s > 3.0 { s = 3.0 }
    if s == self.text_scale { return self }
    return self.unscaled().scaled(s)
}

pub fn theme_t.with_font_size(self, f32 size):theme_t {
    var base = self.with_text_scale(1.0)
    var ratio = size / base.font_size
    var gs = size
    if gs < 14.0 { gs = 14.0 }
    var gb = base.font_size
    if gb < 14.0 { gb = 14.0 }
    var grow = gs / gb
    var t = base
    t.font_size = size
    t.font_size_sm = libc.roundf(base.font_size_sm * ratio)
    t.font_size_heading = libc.roundf(base.font_size_heading * ratio)
    t.font_size_title = libc.roundf(base.font_size_title * ratio)
    t.control_height_sm = theme_even(base.control_height_sm * grow)
    t.control_height = theme_even(base.control_height * grow)
    t.control_height_lg = theme_even(base.control_height_lg * grow)
    t.row_height = theme_even(base.row_height * grow)
    return t.with_text_scale(self.text_scale)
}

// Theme::motion_enabled: whether the built-in motion `effect` plays: false when motion is 0 or
// the effect is turned off. Custom controls can follow it to match the built-in ones.
pub fn theme_t.motion_enabled(self, int effect):bool {
    return self.motion > 0.0 && self.motion_effects.enabled(effect)
}

// Theme::with_motion_effect: turns the built-in motion `effect` on or off, keeping the others.
// The theme's motion duration still turns all of them off when it is 0.
pub fn theme_t.with_motion_effect(self, int effect, bool on):theme_t {
    var t = self
    if effect == MOTION_EFFECT_SCROLL {
        t.motion_effects.scroll = on
    } else if effect == MOTION_EFFECT_REORDER {
        t.motion_effects.reorder = on
    } else if effect == MOTION_EFFECT_POPUP {
        t.motion_effects.popup = on
    } else {
        t.motion_effects.feedback = on
    }
    return t
}

// Theme::with_motion_effects: sets which built-in motion effects play.
pub fn theme_t.with_motion_effects(self, motion_effects_t effects):theme_t {
    var t = self
    t.motion_effects = effects
    return t
}

pub fn theme_t.compact(self):theme_t {
    var base = self.with_text_scale(1.0)
    var dense = base
    dense.spacing = libc.roundf(self.spacing * 0.75)
    dense.control_height_sm = theme_even(base.control_height_sm * 0.875)
    dense.control_height = theme_even(base.control_height * 0.875)
    dense.control_height_lg = theme_even(base.control_height_lg * 0.875)
    dense.row_height = theme_even(base.row_height * 0.875)
    return dense.with_text_scale(self.text_scale)
}
pub fn theme_t.blend(self, theme_t to, f32 t):theme_t {
    var out = to
    out.background = self.background.mix(to.background, t)
    out.foreground = self.foreground.mix(to.foreground, t)
    out.surface = self.surface.mix(to.surface, t)
    out.muted = self.muted.mix(to.muted, t)
    out.muted_foreground = self.muted_foreground.mix(to.muted_foreground, t)
    out.border = self.border.mix(to.border, t)
    out.border_strong = self.border_strong.mix(to.border_strong, t)
    out.accent = self.accent.mix(to.accent, t)
    out.accent_hover = self.accent_hover.mix(to.accent_hover, t)
    out.accent_active = self.accent_active.mix(to.accent_active, t)
    out.accent_foreground = self.accent_foreground.mix(to.accent_foreground, t)
    out.switch_thumb_off = self.switch_thumb_off.mix(to.switch_thumb_off, t)
    out.secondary = self.secondary.mix(to.secondary, t)
    out.secondary_foreground = self.secondary_foreground.mix(to.secondary_foreground, t)
    out.danger = self.danger.mix(to.danger, t)
    out.danger_hover = self.danger_hover.mix(to.danger_hover, t)
    out.danger_active = self.danger_active.mix(to.danger_active, t)
    out.danger_foreground = self.danger_foreground.mix(to.danger_foreground, t)
    out.success = self.success.mix(to.success, t)
    out.success_foreground = self.success_foreground.mix(to.success_foreground, t)
    out.warning = self.warning.mix(to.warning, t)
    out.warning_foreground = self.warning_foreground.mix(to.warning_foreground, t)
    out.ring = self.ring.mix(to.ring, t)
    out.shadow = self.shadow.mix(to.shadow, t)
    out.scrim = self.scrim.mix(to.scrim, t)
    out.tooltip = self.tooltip.mix(to.tooltip, t)
    out.tooltip_foreground = self.tooltip_foreground.mix(to.tooltip_foreground, t)
    out.selection = self.selection.mix(to.selection, t)
    return out
}

pub fn theme_t.taller(self, f32 height):f32 {
    if self.text_scale == 1.0 { return height }
    return theme_even(height + theme_taller_by(self.base_font_size(), self.font_size))
}
pub fn theme_t.taller_rows(self, f32 height):f32 {
    if self.text_scale == 1.0 { return height }
    return theme_even(height * self.row_height / self.base_height(self.row_height))
}
pub fn theme_t.wider(self, f32 width):f32 {
    if self.text_scale == 1.0 { return width }
    return theme_even(width * self.font_size / self.base_font_size())
}
pub fn theme_t.on_tooltip(self):theme_t {
    var out = self
    var surface = self.tooltip
    var text = self.tooltip_foreground
    out.background = surface
    out.foreground = text
    out.muted = surface.mix(text, 0.1)
    out.muted_foreground = surface.mix(text, 0.6)
    out.border = surface.mix(text, 0.15)
    return out
}
pub fn theme_readable(render.color_t text, render.color_t background, render.color_t foreground):render.color_t {
    var step = 0
    for step <= 10 {
        var c = text.mix(foreground, (step as f32) / 10.0)
        if theme_contrast(c, background) >= 4.5 { return c }
        step += 1
    }
    return foreground
}


pub fn theme_text_scales_min():f32 { return 0.5 as f32 }
pub fn theme_text_scales_max():f32 { return 3.0 as f32 }

// context/settings.rs zoom_within: clamp to TEXT_SCALES, non-finite -> 1.
pub fn context_zoom_within(f32 zoom):f32 {
    if !float_finite(zoom) { return 1.0 as f32 }
    var z = zoom
    if z < theme_text_scales_min() { z = theme_text_scales_min() }
    if z > theme_text_scales_max() { z = theme_text_scales_max() }
    return z
}
