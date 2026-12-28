mod core

import cpui.render as render

// Port of cpui/src/paint.rs Ink (theme colors painting reads) + of(theme).
pub type paint_ink_t = struct {
    render.color_t foreground
    render.color_t muted_foreground
    render.color_t surface
    render.color_t border_strong
    render.color_t accent
    render.color_t accent_hover
    render.color_t accent_foreground
    render.color_t ring
    render.color_t selection
    f32 radius_sm
}
pub fn paint_ink_of(theme_t theme):paint_ink_t {
    return paint_ink_t{foreground: theme.foreground, muted_foreground: theme.muted_foreground, surface: theme.surface, border_strong: theme.border_strong, accent: theme.accent, accent_hover: theme.accent_hover, accent_foreground: theme.accent_foreground, ring: theme.ring, selection: theme.selection, radius_sm: theme.radius_sm}
}
