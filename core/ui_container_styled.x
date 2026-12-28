mod core

import cpui.render as render

// ui/container.rs: the Container methods of the styled! and themed_corners! lists, and the
// others that ui_core.x does not define. Each sets the container's style as Style's method of
// the same name does. Scale and translate are in ui_transform.x.

// styled!
pub fn ui_core_container_t.size(self, sizing_t width, sizing_t height):ui_core_container_t { var c = self; c.style_value = c.style_value.size(width, height); return c }
#where L:numeric
pub fn ui_core_container_t.min_w<L>(self, L size):ui_core_container_t { var c = self; c.style_value = c.style_value.min_w(size as f32); return c }
#where L:numeric
pub fn ui_core_container_t.max_w<L>(self, L size):ui_core_container_t { var c = self; c.style_value = c.style_value.max_w(size as f32); return c }
#where L:numeric
pub fn ui_core_container_t.min_h<L>(self, L size):ui_core_container_t { var c = self; c.style_value = c.style_value.min_h(size as f32); return c }
#where L:numeric
pub fn ui_core_container_t.max_h<L>(self, L size):ui_core_container_t { var c = self; c.style_value = c.style_value.max_h(size as f32); return c }
pub fn ui_core_container_t.padding(self, edges_t padding):ui_core_container_t { var c = self; c.style_value = c.style_value.with_padding_edges(padding); return c }
pub fn ui_core_container_t.justify_start(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_start(); return c }
pub fn ui_core_container_t.justify_end(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_end(); return c }
pub fn ui_core_container_t.justify_around(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_around(); return c }
pub fn ui_core_container_t.justify_evenly(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_evenly(); return c }
pub fn ui_core_container_t.items_baseline(self):ui_core_container_t { var c = self; c.style_value = c.style_value.items_baseline(); return c }
pub fn ui_core_container_t.items_end(self):ui_core_container_t { var c = self; c.style_value = c.style_value.items_end(); return c }
pub fn ui_core_container_t.items_stretch(self):ui_core_container_t { var c = self; c.style_value = c.style_value.items_stretch(); return c }
pub fn ui_core_container_t.center(self):ui_core_container_t { var c = self; c.style_value = c.style_value.center(); return c }
pub fn ui_core_container_t.self_start(self):ui_core_container_t { var c = self; c.style_value = c.style_value.self_start(); return c }
pub fn ui_core_container_t.self_center(self):ui_core_container_t { var c = self; c.style_value = c.style_value.self_center(); return c }
pub fn ui_core_container_t.self_end(self):ui_core_container_t { var c = self; c.style_value = c.style_value.self_end(); return c }
pub fn ui_core_container_t.self_stretch(self):ui_core_container_t { var c = self; c.style_value = c.style_value.self_stretch(); return c }
pub fn ui_core_container_t.justify_self_start(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_self_start(); return c }
pub fn ui_core_container_t.justify_self_center(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_self_center(); return c }
pub fn ui_core_container_t.justify_self_end(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_self_end(); return c }
pub fn ui_core_container_t.aspect_ratio(self, f32 ratio):ui_core_container_t { var c = self; c.style_value = c.style_value.with_aspect_ratio(ratio); return c }
#where L:numeric
pub fn ui_core_container_t.gap_x<L>(self, L gap):ui_core_container_t { var c = self; c.style_value = c.style_value.with_gap_x(gap as f32); return c }
#where L:numeric
pub fn ui_core_container_t.gap_y<L>(self, L gap):ui_core_container_t { var c = self; c.style_value = c.style_value.with_gap_y(gap as f32); return c }
pub fn ui_core_container_t.layout_priority(self, f32 priority):ui_core_container_t { var c = self; c.style_value = c.style_value.with_layout_priority(priority); return c }
// Style::col_span: at least one column.
pub fn ui_core_container_t.col_span(self, u32 columns):ui_core_container_t {
    var c = self
    var n = columns
    if n < 1 { n = 1 }
    c.style_value = c.style_value.with_col_span(n)
    return c
}
#where X:numeric,Y:numeric
pub fn ui_core_container_t.offset<X,Y>(self, X x, Y y):ui_core_container_t { var c = self; c.style_value = c.style_value.offset(x as f32, y as f32); return c }
#where L:numeric
pub fn ui_core_container_t.m<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.m(margin as f32); return c }
#where L:numeric
pub fn ui_core_container_t.mx<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.mx(margin as f32); return c }
#where L:numeric
pub fn ui_core_container_t.my<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.my(margin as f32); return c }
#where L:numeric
pub fn ui_core_container_t.mt<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.mt(margin as f32); return c }
#where L:numeric
pub fn ui_core_container_t.mr<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.mr(margin as f32); return c }
#where L:numeric
pub fn ui_core_container_t.mb<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.mb(margin as f32); return c }
#where L:numeric
pub fn ui_core_container_t.ml<L>(self, L margin):ui_core_container_t { var c = self; c.style_value = c.style_value.ml(margin as f32); return c }
pub fn ui_core_container_t.margin(self, edges_t margin):ui_core_container_t { var c = self; c.style_value = c.style_value.with_margin_edges(margin); return c }
pub fn ui_core_container_t.absolute(self):ui_core_container_t { var c = self; c.style_value = c.style_value.set_absolute(); return c }
#where L:numeric
pub fn ui_core_container_t.top<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.top(distance as f32); return c }
#where L:numeric
pub fn ui_core_container_t.right<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.right(distance as f32); return c }
#where L:numeric
pub fn ui_core_container_t.bottom<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.bottom(distance as f32); return c }
#where L:numeric
pub fn ui_core_container_t.left<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.left(distance as f32); return c }
#where L:numeric
pub fn ui_core_container_t.inset<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.with_inset(distance as f32); return c }
#where L:numeric
pub fn ui_core_container_t.inset_x<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.inset_x(distance as f32); return c }
#where L:numeric
pub fn ui_core_container_t.inset_y<L>(self, L distance):ui_core_container_t { var c = self; c.style_value = c.style_value.inset_y(distance as f32); return c }
pub fn ui_core_container_t.bg_gradient(self, style_gradient_t gradient):ui_core_container_t { var c = self; c.style_value = c.style_value.bg_gradient(gradient); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_t<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_t(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_r<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_r(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_b<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_b(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_l<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_l(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_tl<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_tl(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_tr<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_tr(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_br<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_br(radius as f32); return c }
#where L:numeric
pub fn ui_core_container_t.rounded_bl<L>(self, L radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded_bl(radius as f32); return c }
pub fn ui_core_container_t.border_dashed(self):ui_core_container_t { var c = self; c.style_value = c.style_value.border_dashed(); return c }
pub fn ui_core_container_t.border_dotted(self):ui_core_container_t { var c = self; c.style_value = c.style_value.border_dotted(); return c }
pub fn ui_core_container_t.border_solid(self):ui_core_container_t { var c = self; c.style_value = c.style_value.border_solid(); return c }
pub fn ui_core_container_t.overflow_hidden(self):ui_core_container_t { var c = self; c.style_value = c.style_value.overflow_hidden(); return c }
pub fn ui_core_container_t.box_shadow(self, box_shadow_t shadow):ui_core_container_t { var c = self; c.style_value = c.style_value.box_shadow(shadow); return c }
#where L:numeric
pub fn ui_core_container_t.ring<L>(self, L width, render.color_t color):ui_core_container_t { var c = self; c.style_value = c.style_value.ring(width as f32, color); return c }
pub fn ui_core_container_t.opacity(self, f32 opacity):ui_core_container_t { var c = self; c.style_value = c.style_value.with_opacity(opacity); return c }

// Rounds every corner with the theme's radius_sm, control radius or radius_lg, or fully.
pub fn ui_core_container_t.rounded_sm(self):ui_core_container_t { return self.rounded(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_md(self):ui_core_container_t { return self.rounded(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_lg(self):ui_core_container_t { return self.rounded(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_full(self):ui_core_container_t { return self.rounded(9999.0) }

// themed_corners!: rounds the named corners with the theme's radius_sm, radius or radius_lg, or
// fully.
pub fn ui_core_container_t.rounded_t_sm(self):ui_core_container_t { return self.rounded_t(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_t_md(self):ui_core_container_t { return self.rounded_t(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_t_lg(self):ui_core_container_t { return self.rounded_t(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_t_full(self):ui_core_container_t { return self.rounded_t(9999.0) }
pub fn ui_core_container_t.rounded_r_sm(self):ui_core_container_t { return self.rounded_r(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_r_md(self):ui_core_container_t { return self.rounded_r(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_r_lg(self):ui_core_container_t { return self.rounded_r(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_r_full(self):ui_core_container_t { return self.rounded_r(9999.0) }
pub fn ui_core_container_t.rounded_b_sm(self):ui_core_container_t { return self.rounded_b(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_b_md(self):ui_core_container_t { return self.rounded_b(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_b_lg(self):ui_core_container_t { return self.rounded_b(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_b_full(self):ui_core_container_t { return self.rounded_b(9999.0) }
pub fn ui_core_container_t.rounded_l_sm(self):ui_core_container_t { return self.rounded_l(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_l_md(self):ui_core_container_t { return self.rounded_l(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_l_lg(self):ui_core_container_t { return self.rounded_l(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_l_full(self):ui_core_container_t { return self.rounded_l(9999.0) }
pub fn ui_core_container_t.rounded_tl_sm(self):ui_core_container_t { return self.rounded_tl(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_tl_md(self):ui_core_container_t { return self.rounded_tl(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_tl_lg(self):ui_core_container_t { return self.rounded_tl(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_tl_full(self):ui_core_container_t { return self.rounded_tl(9999.0) }
pub fn ui_core_container_t.rounded_tr_sm(self):ui_core_container_t { return self.rounded_tr(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_tr_md(self):ui_core_container_t { return self.rounded_tr(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_tr_lg(self):ui_core_container_t { return self.rounded_tr(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_tr_full(self):ui_core_container_t { return self.rounded_tr(9999.0) }
pub fn ui_core_container_t.rounded_br_sm(self):ui_core_container_t { return self.rounded_br(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_br_md(self):ui_core_container_t { return self.rounded_br(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_br_lg(self):ui_core_container_t { return self.rounded_br(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_br_full(self):ui_core_container_t { return self.rounded_br(9999.0) }
pub fn ui_core_container_t.rounded_bl_sm(self):ui_core_container_t { return self.rounded_bl(self.ui.theme.radius_sm) }
pub fn ui_core_container_t.rounded_bl_md(self):ui_core_container_t { return self.rounded_bl(self.ui.theme.radius) }
pub fn ui_core_container_t.rounded_bl_lg(self):ui_core_container_t { return self.rounded_bl(self.ui.theme.radius_lg) }
pub fn ui_core_container_t.rounded_bl_full(self):ui_core_container_t { return self.rounded_bl(9999.0) }

// A 1px border in the theme's border color.
pub fn ui_core_container_t.bordered(self):ui_core_container_t { return self.border(1.0, self.ui.theme.border) }
// The theme's muted and surface backgrounds.
pub fn ui_core_container_t.bg_muted(self):ui_core_container_t { return self.bg(self.ui.theme.muted) }
pub fn ui_core_container_t.bg_surface(self):ui_core_container_t { return self.bg(self.ui.theme.surface) }
// Shadows in the theme's shadow color: blur 4, 12 and 16, offset 1, 2 and 4.
pub fn ui_core_container_t.shadow_sm(self):ui_core_container_t { return self.shadow(4.0, 1.0, self.ui.theme.shadow) }
pub fn ui_core_container_t.shadow_md(self):ui_core_container_t { return self.shadow(12.0, 2.0, self.ui.theme.shadow) }
pub fn ui_core_container_t.shadow_lg(self):ui_core_container_t { return self.shadow(16.0, 4.0, self.ui.theme.shadow) }

// Text inside in the theme's muted foreground, and at its small size.
pub fn ui_core_container_t.muted(self):ui_core_container_t { return self.text_color(self.ui.theme.muted_foreground) }
pub fn ui_core_container_t.text_sm(self):ui_core_container_t {
    var c = self
    c.has_text_size = true
    c.text_size_value = c.ui.theme.font_size_sm
    return c
}

// FontWeight::THIN ... BLACK for the text inside.
pub fn ui_core_container_t.font_thin(self):ui_core_container_t { return self.font_weight(100) }
pub fn ui_core_container_t.font_extralight(self):ui_core_container_t { return self.font_weight(200) }
pub fn ui_core_container_t.font_light(self):ui_core_container_t { return self.font_weight(300) }
pub fn ui_core_container_t.font_normal(self):ui_core_container_t { return self.font_weight(400) }
pub fn ui_core_container_t.font_medium(self):ui_core_container_t { return self.font_weight(500) }
pub fn ui_core_container_t.font_semibold(self):ui_core_container_t { return self.font_weight(600) }
pub fn ui_core_container_t.font_extrabold(self):ui_core_container_t { return self.font_weight(800) }
pub fn ui_core_container_t.font_black(self):ui_core_container_t { return self.font_weight(900) }
// The text inside in italics, or not.
pub fn ui_core_container_t.italic(self):ui_core_container_t { return self.font_italic(true) }
pub fn ui_core_container_t.not_italic(self):ui_core_container_t { return self.font_italic(false) }
// The text inside in a render.FONT_KIND_*.
pub fn ui_core_container_t.font(self, int kind):ui_core_container_t { return self.font_kind(kind) }

// Grid column and row weights: a grid's extra width goes to its columns, and a grid of fixed
// height to its rows, in these proportions; a column or row without one has weight 1. Only on a
// grid.
pub fn ui_core_container_t.col_weights(self, vec<f32> weights):ui_core_container_t {
    var c = self
    if c.style_value.columns > 0 || c.style_value.column_min > 0.0 {
        var r = c.ui.tree.push_grid_weights(weights)
        c.col_weights_start = r[0]
        c.col_weights_len = r[1]
    }
    return c
}
pub fn ui_core_container_t.row_weights(self, vec<f32> weights):ui_core_container_t {
    var c = self
    if c.style_value.columns > 0 || c.style_value.column_min > 0.0 {
        var r = c.ui.tree.push_grid_weights(weights)
        c.row_weights_start = r[0]
        c.row_weights_len = r[1]
    }
    return c
}

// Applies `f` when `condition` is true.
pub fn ui_core_container_t.when(self, bool condition, fn(ui_core_container_t):ui_core_container_t f):ui_core_container_t {
    if condition { return f(self) }
    return self
}
// Applies `f` to the value when there is one (Option<T> as has + value).
pub fn ui_core_container_t.when_some<V>(self, bool has, V value, fn(ui_core_container_t, V):ui_core_container_t f):ui_core_container_t {
    if has { return f(self, value) }
    return self
}
