import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.001 }
fn same(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }
fn hexeq(r.color_t a, u32 hex):bool { return near(a.r, ((hex >> 16) & 255) as f32 / 255.0) && near(a.g, ((hex >> 8) & 255) as f32 / 255.0) && near(a.b, (hex & 255) as f32 / 255.0) }

fn main() {
    var l = core.theme_light(true)
    check(hexeq(l.background, 0xffffff) && hexeq(l.foreground, 0x18181b), 'light colors')
    check(!l.is_dark(), 'light is_dark')
    check(l.font_size == 13.0 && l.font_size_heading == 17.0, 'macOS type scale')
    var d = core.theme_dark(false)
    check(hexeq(d.background, 0x18181b) && d.is_dark(), 'dark colors/is_dark')
    check(d.font_size == 14.0 && d.font_size_heading == 18.0, 'other type scale')
    check(l.radius == 6.0 && l.row_height == 28.0 && l.spacing == 8.0 && l.motion == 0.12, 'sizes')
    check(l.ring.a > 0.2 && l.ring.a < 0.4 && l.selection.a > 0.1, 'alpha colors')
    var g = l.with_accent(r.color_hex(0x16a34a))
    check(hexeq(g.accent, 0x16a34a) && hexeq(g.accent_foreground, 0x000000), 'with_accent contrast picks black')
    check(g.accent_hover.r < g.accent.r && g.accent_active.r < g.accent_hover.r, 'with_accent hover/active')
    check(g.ring.a == l.ring.a && g.selection.a == l.selection.a, 'with_accent keeps alpha')
    var slate = l.with_base_color(core.BASE_SLATE)
    check(hexeq(slate.foreground, 0x0f172a), 'with_base_color slate foreground')
    var dz = d.with_base_color(core.BASE_ZINC)
    check(same(dz.background, d.background) && same(dz.secondary_foreground, d.secondary_foreground), 'with_base_color zinc dark equals dark')
    check(!same(d.with_base_color(core.BASE_NEUTRAL).background, d.background), 'with_base_color neutral differs')
    var big = l.with_font_size(14.0).with_text_scale(1.5)
    check(big.font_size == 21.0 && big.font_size_heading == 25.0 && big.control_height == 40.0, 'text scale values')
    check(big.spacing == l.spacing && big.with_text_scale(1.0).font_size == 14.0, 'text scale replaces / spacing')
    check(big.text_size(12.0) == 18.0 && big.text_size(20.0) == 27.0, 'text_size')
    var small = l.with_font_size(13.0)
    check(small.font_size_sm == 11.0 && small.font_size_heading == 17.0 && small.font_size_title == 22.0 && small.control_height == 32.0, 'with_font_size 13')
    var rad = l.with_radius(9.0)
    check(rad.radius_sm == 6.0 && rad.radius == 9.0 && rad.radius_lg == 15.0, 'with_radius')
    var dense = l.compact()
    check(dense.control_height == 28.0 && dense.spacing == 6.0 && dense.row_height == 24.0 && dense.font_size == l.font_size, 'compact')
    var mixed = l.blend(d, 0.5)
    check(mixed.background.r > 0.45 && mixed.background.r < 0.55, 'theme blend background')
    check(mixed.font_size == d.font_size && mixed.radius == d.radius, 'theme blend takes target sizes')
    var tt = l.on_tooltip()
    check(same(tt.background, l.tooltip) && same(tt.foreground, l.tooltip_foreground), 'on_tooltip colors')
    check(l.taller(10.0) == 10.0 && big.taller(28.0) == 36.0, 'taller')
    check(big.wider(100.0) == 150.0, 'wider')
    var readable = core.theme_readable(r.color_hex(0xaaaaaa), r.color_hex(0xffffff), r.color_hex(0x000000))
    check(core.theme_contrast(readable, r.color_hex(0xffffff)) >= 4.5, 'readable reaches 4.5')
    check(readable.r < 0.667, 'readable darkens')
    check(core.context_zoom_within(0.1) == 0.5 && core.context_zoom_within(9.0) == 3.0 && core.context_zoom_within(1.25) == 1.25, 'zoom_within clamps 0.5..3')
    check(core.context_zoom_within(0.0 / 0.0) == 1.0, 'zoom_within NaN -> 1')
    println('core_theme tests:', g_pass, 'passed,', g_fail, 'failed')
}
