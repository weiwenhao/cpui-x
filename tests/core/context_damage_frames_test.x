import allocator as ac
import cpui.src.core
import cpui.src.font.{font_ui}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn hash_pixels(vec<u32> px):u64 {
    var h = 1469598103934665603 as u64
    var i = 0
    for i < px.len() {
        h = (h ^ (px[i] as u64)) * (1099511628211 as u64)
        i += 1
    }
    return h
}
fn same_pixels(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

pub type damage_box_state_t = struct {
    int style
}
fn damage_box_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<damage_box_state_t>
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    var c1 = r.color_hex(0x2244aa)
    if (*s).style == 1 { c1 = r.color_hex(0xff9900) }
    if (*s).style == 2 { c1 = r.color_hex(0xff9900) }
    (*ui).leaf(core.style_default().w_px(40.0 as f32).h_px(20.0 as f32).bg(c1), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    var c2 = r.color_hex(0x22aa44)
    if (*s).style == 2 { c2 = r.color_hex(0xaa22cc) }
    (*ui).leaf(core.style_default().w_px(40.0 as f32).h_px(20.0 as f32).bg(c2), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    (*ui).container_end()
}

pub type damage_scroll_state_t = struct {
    int hot
    // rows narrower than the area, so its own background shows beside them
    bool narrow
    // the area's own background, none when 0
    int area_bg
    // an overlay outside the area
    bool overlay
    // the root clips to rounded bottom corners
    bool rounded
}
fn damage_scroll_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<damage_scroll_state_t>
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    if (*s).rounded {
        root.style_value.clip = true
        root.style_value.radius = r.corners_from(0.0 as f32, 0.0 as f32, 8.0 as f32, 8.0 as f32)
    }
    (*ui).container_begin(root)
    var area_style = core.style_column().w(core.sizing_fixed(60.0 as f32)).h(core.sizing_fixed(50.0 as f32))
    if (*s).area_bg != 0 { area_style = area_style.bg(r.color_hex((*s).area_bg as u32)) }
    var sc = (*ui).scroll().style(area_style).scrollbar(core.SCROLLBAR_NEVER)
    (*ui).container_begin(sc)
    var row_w = 60.0 as f32
    if (*s).narrow { row_w = 40.0 as f32 }
    var i = 0
    for i < 6 {
        var col = r.color_hex(0x336699)
        if (i % 2) == 0 { col = r.color_hex(0x224466) }
        if i == (*s).hot { col = r.color_hex(0xffaa00) }
        var row = core.style_default().w_px(row_w).h_px(20.0 as f32).bg(col)
        row = row.with_shadow(12.0 as f32, 0.0 as f32, r.color_hex(0x000000).alpha(0.8 as f32))
        (*ui).leaf(row, 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
        i += 1
    }
    (*ui).container_end()
    if (*s).overlay {
        ui.overlay(core.place_at(80.0 as f32, 62.0 as f32)).style(core.style_default().w_px(10.0 as f32).h_px(10.0 as f32).bg(r.color_hex(0xcc3333))).show()
    }
    (*ui).container_end()
}

// A scroll frame of `state` from offset 0 to 7, painted in part and in full, with pixels moved or not as `moves` says.
fn damage_scroll_moves(ptr<damage_scroll_state_t> state, int new_bg, bool moves, string moved_or_not, string same_as_full) {
    var app = core.app_runner_app_new(state as anyptr, damage_scroll_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 100.0 as f32, 80.0 as f32)
    runner.start()
    var part = r.renderer_software_new(100.0 as f32, 80.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var full = r.renderer_software_new(100.0 as f32, 80.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    runner.run_frame(0.0)
    var area_id = runner.ui.scroll_areas[0].id
    core.paint_runner_to_software(&part, &runner)
    runner.run_frame(0.01)
    core.paint_runner_to_software(&part, &runner)
    if new_bg != 0 { (*state).area_bg = new_bg }
    runner.ui.scroll_to(area_id, 7.0 as f32)
    runner.run_frame(0.02)
    core.paint_ui_to_software(&full, &runner.ui)
    core.paint_runner_to_software(&part, &runner)
    check(part.last_partial && part.last_had_move == moves, moved_or_not)
    check(same_pixels(part.pixels, full.pixels), same_as_full)
}

pub type damage_props_state_t = struct {
    int variant
}
fn damage_props_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<damage_props_state_t>
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    var style = core.style_default().w_px(50.0 as f32).h_px(24.0 as f32).bg(r.color_hex(0x3366cc))
    if (*s).variant == 1 { style = style.border(2.0 as f32, r.color_hex(0xcc2222)) }
    if (*s).variant == 2 { style = style.rounded(8.0 as f32) }
    if (*s).variant == 3 { style = style.with_shadow(6.0 as f32, 2.0 as f32, r.color_hex(0x000000).alpha(0.6 as f32)) }
    if (*s).variant == 4 { style = style.ring(3.0 as f32, r.color_hex(0x22cc55)) }
    if (*s).variant == 5 { style = style.with_opacity(0.5 as f32) }
    if (*s).variant == 6 { style = style.bg_gradient(core.style_gradient_linear(45.0 as f32, r.color_hex(0xcc2222), r.color_hex(0x2266cc))) }
    if (*s).variant == 11 { style = style.w_px(70.0 as f32) }
    if (*s).variant == 12 { style = style.h_px(40.0 as f32) }
    // a shadow that stays while its color, then its blur changes, without and then with a border
    if (*s).variant == 13 { style = style.with_shadow(6.0 as f32, 2.0 as f32, r.color_hex(0x000000).alpha(0.6 as f32)) }
    if (*s).variant == 14 { style = style.with_shadow(6.0 as f32, 2.0 as f32, r.color_hex(0xcc2222).alpha(0.6 as f32)) }
    if (*s).variant == 15 { style = style.with_shadow(9.0 as f32, 2.0 as f32, r.color_hex(0xcc2222).alpha(0.6 as f32)) }
    if (*s).variant == 16 { style = style.border(2.0 as f32, r.color_hex(0xcc2222)).with_shadow(9.0 as f32, 2.0 as f32, r.color_hex(0xcc2222).alpha(0.6 as f32)) }
    if (*s).variant == 17 { style = style.border(2.0 as f32, r.color_hex(0xcc2222)).with_shadow(9.0 as f32, 2.0 as f32, r.color_hex(0x2266cc).alpha(0.6 as f32)) }
    (*ui).leaf(style, 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    var label = 'one'
    var size = 16.0 as f32
    var tc = r.color_hex(0x111111)
    var bold = false
    if (*s).variant == 7 { label = 'two' }
    if (*s).variant == 8 { size = 22.0 as f32 }
    if (*s).variant == 9 { tc = r.color_hex(0xcc2222) }
    if (*s).variant == 10 { bold = true }
    var t = (*ui).text(label).text_px(size).text_color(tc)
    if bold { t = t.font_bold() }
    (*ui).text_place(t)
    (*ui).container_end()
}

fn test_property_changes() {
    var s = damage_props_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, damage_props_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 120.0 as f32, 90.0 as f32)
    runner.start()
    var rr = r.renderer_software_new(120.0 as f32, 90.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var rr_full = r.renderer_software_new(120.0 as f32, 90.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    runner.run_frame(0.0)
    core.paint_runner_to_software(&rr, &runner)
    core.paint_ui_to_software(&rr_full, &runner.ui)
    check(same_pixels(rr.pixels, rr_full.pixels) && hash_pixels(rr.pixels) == hash_pixels(rr_full.pixels), 'property baseline matches full redraw')
    var v = 1
    for v < 18 {
        s.variant = v
        runner.run_frame((v as f64) * 0.01)
        core.paint_ui_to_software(&rr_full, &runner.ui)
        core.paint_runner_to_software(&rr, &runner)
        check(!rr.last_skipped, 'property change is detected by paint hash')
        check(same_pixels(rr.pixels, rr_full.pixels) && hash_pixels(rr.pixels) == hash_pixels(rr_full.pixels), 'property change damage matches full redraw')
        v += 1
    }
}

pub type damage_text_state_t = struct {
    string label
    // a second text under the label, when not empty
    string after
}
fn damage_text_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<damage_text_state_t>
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    (*ui).text_place((*ui).text((*s).label).text_px(16.0 as f32).text_color(r.color_hex(0x111111)))
    if (*s).after.len() > 0 { (*ui).text_place((*ui).text((*s).after).text_px(16.0 as f32).text_color(r.color_hex(0x111111))) }
    (*ui).container_end()
}

// damage.rs hashes a text's bytes, not where they lie in Context::strings: a longer text before it leaves it alone.
fn test_text_after_longer_text() {
    var s = damage_text_state_t{label: '9', after: 'unchanged'}
    var app = core.app_runner_app_new(&s as anyptr, damage_text_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 160.0 as f32, 60.0 as f32)
    runner.start()
    var rr = r.renderer_software_new(160.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
    var rr_full = r.renderer_software_new(160.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
    runner.run_frame(0.0)
    core.paint_runner_to_software(&rr, &runner)
    runner.run_frame(0.01)
    core.paint_runner_to_software(&rr, &runner)
    var damage = runner.ui.ctx.damage_state()
    var last = damage.painted.len() - 1
    var kept = damage.painted[last].hash
    s.label = '10'
    runner.run_frame(0.02)
    core.paint_ui_to_software(&rr_full, &runner.ui)
    core.paint_runner_to_software(&rr, &runner)
    check(damage.painted[last].hash == kept, 'text after a longer text keeps its paint hash')
    check(!rr.last_skipped && same_pixels(rr.pixels, rr_full.pixels), 'longer text before another matches full redraw')
}

type damage_color_state_t = struct {
    f32 red
    int custom
}

fn damage_color_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<damage_color_state_t>
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    var c = r.color_hex(0x111111)
    c.r = (*s).red
    (*ui).text_place((*ui).text('color').text_px(16.0 as f32).text_color(c))
    var custom = (*s).custom
    (*ui).canvas(core.sizing_fixed(40.0 as f32), core.sizing_fixed(20.0 as f32)).paint(fn(ptr<core.painter_t> p) {
        var f = font_ui(12.0 as f32)
        f.custom_index = custom
        p.text(f, 0.0 as f32, 14.0 as f32, 'ab', r.color_hex(0x111111))
    })
    (*ui).container_end()
}

fn damage_painted_hashes(ptr<core.context_damage_state_t> d):vec<u64> {
    var out = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
    var i = 0
    for i < d.painted.len() {
        out.push(d.painted[i].hash)
        i += 1
    }
    return out
}

fn damage_hashes_changed(ptr<core.context_damage_state_t> d, vec<u64> before):int {
    var n = 0
    var i = 0
    for i < d.painted.len() && i < before.len() {
        if d.painted[i].hash != before[i] { n += 1 }
        i += 1
    }
    return n
}

// damage.rs hash_color and hash_font: a color by the bits of its parts, not rounded to 8 bits, and a canvas font
// with its custom index.
fn test_color_bits_and_canvas_font() {
    var s = damage_color_state_t{red: 0.2}
    var app = core.app_runner_app_new(&s as anyptr, damage_color_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 120.0 as f32, 60.0 as f32)
    runner.start()
    var rr = r.renderer_software_new(120.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
    runner.run_frame(0.0)
    core.paint_runner_to_software(&rr, &runner)
    runner.run_frame(0.01)
    core.paint_runner_to_software(&rr, &runner)
    var damage = runner.ui.ctx.damage_state()
    var before = damage_painted_hashes(damage)
    // a change below 1/255
    s.red = 0.2 + 0.001
    runner.run_frame(0.02)
    core.paint_runner_to_software(&rr, &runner)
    check(damage_hashes_changed(damage, before) == 1, 'text color hashed by its bits')
    before.deinit()
    before = damage_painted_hashes(damage)
    s.custom = 1
    runner.run_frame(0.03)
    core.paint_runner_to_software(&rr, &runner)
    check(damage_hashes_changed(damage, before) == 1, 'canvas text font hashed with its custom index')
    before.deinit()
}

// Text bytes hash as 8 byte words and then one by one: a change of one byte of the same length is damage in a
// whole word, in the bytes after the words, and in a text shorter than a word.
fn test_text_bytes() {
    [string; 6] before = ['abc', 'abd', 'abcdefgh', 'abcdefgX', 'abcdefghij', 'abcdefghiX']
    var pair = 0
    for pair < 3 {
        var s = damage_text_state_t{label: before[pair * 2]}
        var app = core.app_runner_app_new(&s as anyptr, damage_text_ui as core.app_runner_ui_fn_t)
        var runner = core.app_runner_new(app, 160.0 as f32, 40.0 as f32)
        runner.start()
        var rr = r.renderer_software_new(160.0 as f32, 40.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
        var rr_full = r.renderer_software_new(160.0 as f32, 40.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
        runner.run_frame(0.0)
        core.paint_runner_to_software(&rr, &runner)
        runner.run_frame(0.01)
        core.paint_runner_to_software(&rr, &runner)
        check(rr.last_skipped, 'unchanged text skips painting')
        s.label = before[pair * 2 + 1]
        runner.run_frame(0.02)
        core.paint_ui_to_software(&rr_full, &runner.ui)
        core.paint_runner_to_software(&rr, &runner)
        check(!rr.last_skipped && same_pixels(rr.pixels, rr_full.pixels), 'one changed text byte is damage')
        pair += 1
    }
}

fn test_frame_damage() {
    var state = damage_props_state_t{}
    var app = core.app_runner_app_new(&state as anyptr, damage_props_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 120.0, 90.0)
    runner.start()
    var target = r.renderer_software_new(120.0, 90.0, 1.0, r.color_hex(0x101010))
    runner.run_frame(0.0)
    core.paint_runner_to_software(&target, &runner)
    var damage = runner.ui.ctx.damage_state()
    var label = damage.painted.len() - 1
    var initial = damage.painted[label].hash
    check(damage.has_painted && damage.painted.len() == runner.ui.tree.nodes.len(), 'first frame records each node')
    runner.run_frame(0.01)
    core.paint_runner_to_software(&target, &runner)
    check(target.last_skipped && damage.painted[label].hash == initial, 'identical inputs produce matching paint hashes')
    state.variant = 7
    runner.run_frame(0.02)
    core.paint_runner_to_software(&target, &runner)
    check(damage.painted[label].hash != initial && !target.last_skipped, 'same-length replacement changes paint even when layout matches')
    runner.run_frame(0.03)
    target.state.damage_next_frame(r.rect_new(2.0, 4.0, 8.0, 8.0))
    core.paint_runner_to_software(&target, &runner)
    check(target.last_partial && !target.last_skipped, 'explicit damage survives identical inputs')
    runner.run_frame(0.04)
    target.state.invalidate()
    core.paint_runner_to_software(&target, &runner)
    check(!target.last_partial && !target.last_skipped, 'invalidation repaints the full surface')
    runner.ui.ctx.settings.theme.accent_hover = r.color_hex(0x778899)
    runner.run_frame(0.05)
    core.paint_runner_to_software(&target, &runner)
    check(!target.last_skipped && !target.last_partial, 'theme changes invalidate unchanged elements')
    runner.run_frame(0.06)
    var stationary = damage.painted[label].hash
    runner.ui.before_nodes_move()
    runner.ui.tree.nodes[label].rect.x += 4.0
    core.paint_runner_to_software(&target, &runner)
    check(!target.last_skipped && damage.painted[label].hash != stationary, 'post-layout movement changes paint')
    runner.scale = 2.0
    target.resize_surface(240, 180, 2.0)
    runner.run_frame(0.07)
    core.paint_runner_to_software(&target, &runner)
    check(runner.ui.layout_scale == 2.0 && damage.painted_scale == 2.0 && !target.last_skipped, 'scale change recomputes layout and paint')
    runner.run_frame(0.08)
    core.paint_runner_to_software(&target, &runner)
    check(target.last_skipped, 'uncached damage comparison agrees on a settled frame')
}

fn test_cover_hint() {
    var s = damage_box_state_t{}
    var app = core.app_runner_app_new(&s as anyptr, damage_box_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 80.0 as f32, 60.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    var rr = r.renderer_software_new(80.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    runner.ui.ctx.damage_mark_opaque(0 as u32)
    runner.ui.ctx.declare_hints(&runner.ui, &rr)
    var ds = runner.ui.ctx.damage_state()
    check(rr.state.has_cover, 'opaque node declares cover hint')
    check(rr.state.cover.w == 80.0 as f32 && rr.state.cover.h == 60.0 as f32, 'cover hint covers the opaque root window')
    check((*ds).base.len() == 0, 'cover hint supersedes base fill hints')
    var cov = rr.state.take_cover()
    runner.ui.ctx.damage_clear_opaque()
    runner.ui.ctx.declare_hints(&runner.ui, &rr)
    check((*ds).base.len() > 0, 'clearing opaque list restores base fill hints')
}

fn main() {
    var st = damage_box_state_t{}
    var app = core.app_runner_app_new(&st as anyptr, damage_box_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 80.0 as f32, 60.0 as f32)
    runner.start()
    var rr = r.renderer_software_new(80.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var rr_full = r.renderer_software_new(80.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    runner.run_frame(0.0)
    var ds = runner.ui.ctx.damage_state()
    check((*ds).paints.len() == 0 && !(*ds).has_painted, 'damage state starts empty')
    runner.ui.ctx.declare_hints(&runner.ui, &rr)
    check(rr.state.base_len() > 0, 'declare_hints emits base rectangles for plain boxes')
    var snap0 = core.paint_runner_to_software(&rr, &runner)
    var full0 = core.paint_ui_to_software(&rr_full, &runner.ui)
    check(!rr.last_partial && !rr.last_skipped, 'first damage frame redraws fully')
    check(same_pixels(rr.pixels, rr_full.pixels) && hash_pixels(rr.pixels) == hash_pixels(rr_full.pixels), 'first damage frame equals full redraw')
    check((*ds).painted.len() == runner.ui.tree.nodes.len() && (*ds).has_painted, 'paint hashes recorded per node and committed')
    var serial0 = rr.serial
    var h0 = hash_pixels(rr.pixels)

    runner.run_frame(0.01)
    core.paint_runner_to_software(&rr, &runner)
    check(rr.last_skipped && rr.serial == serial0, 'unchanged frame skips painting')
    check(hash_pixels(rr.pixels) == h0, 'skip leaves pixels untouched')

    st.style = 1
    runner.run_frame(0.02)
    core.paint_ui_to_software(&rr_full, &runner.ui)
    core.paint_runner_to_software(&rr, &runner)
    check(rr.last_partial && !rr.last_had_move, 'style change declares partial paint damage')
    check(same_pixels(rr.pixels, rr_full.pixels), 'style change paint damage matches full redraw')
    check(rr.pixel_at(10, 10) == 0xffff9900, 'changed box uses new paint hash damage')

    st.style = 2
    runner.run_frame(0.03)
    core.paint_ui_to_software(&rr_full, &runner.ui)
    core.paint_runner_to_software(&rr, &runner)
    check(rr.last_partial && same_pixels(rr.pixels, rr_full.pixels), 'second style change remains partial and exact')
    check(rr.pixel_at(10, 30) == 0xffaa22cc, 'second box damage repainted')
    runner.run_frame(0.04)
    core.paint_runner_to_software(&rr, &runner)
    check(rr.last_skipped, 'settled frame returns to skip path')

    // CPUI moved-subtree path: plain scroll area with shadowed content.
    var ss = damage_scroll_state_t{}
    var app2 = core.app_runner_app_new(&ss as anyptr, damage_scroll_ui as core.app_runner_ui_fn_t)
    var runner2 = core.app_runner_new(app2, 100.0 as f32, 80.0 as f32)
    runner2.start()
    var rm = r.renderer_software_new(100.0 as f32, 80.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var rm_full = r.renderer_software_new(100.0 as f32, 80.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    runner2.run_frame(0.0)
    check(runner2.ui.scroll_areas.len() == 1, 'scroll damage scene declares one area')
    var area_id = runner2.ui.scroll_areas[0].id
    core.paint_runner_to_software(&rm, &runner2)
    runner2.run_frame(0.01)
    core.paint_runner_to_software(&rm, &runner2)
    check(rm.last_skipped, 'unchanged scroll damage frame skips')
    runner2.ui.scroll_to(area_id, 7.0 as f32)
    runner2.run_frame(0.02)
    core.paint_ui_to_software(&rm_full, &runner2.ui)
    core.paint_runner_to_software(&rm, &runner2)
    check(rm.last_partial && rm.last_had_move, 'shadowed scroll frame declares CPUI moved subtree')
    check(same_pixels(rm.pixels, rm_full.pixels) && hash_pixels(rm.pixels) == hash_pixels(rm_full.pixels), 'moved subtree frame matches full redraw')
    ss.hot = 2
    runner2.ui.scroll_to(area_id, 14.0 as f32)
    runner2.run_frame(0.03)
    core.paint_ui_to_software(&rm_full, &runner2.ui)
    core.paint_runner_to_software(&rm, &runner2)
    check(rm.last_partial && rm.last_had_move, 'style change inside moved viewport still uses move copy')
    check(same_pixels(rm.pixels, rm_full.pixels), 'moved subtree with content change matches full redraw')
    check(rm.pixel_at(20, 35) == 0xffffaa00, 'changed row inside moved content repainted')
    // damage.rs moved_area: the area's own node must look as before, and no overlay may be shown. A rounded clip, which
    // rules it out there, only has its corners drawn again here.
    var sl = damage_scroll_state_t{narrow: true, area_bg: 0x203040}
    damage_scroll_moves(&sl, 0x406080, false, 'scroll area with a new background is drawn again', 'scroll area with a new background matches full redraw')
    var so = damage_scroll_state_t{overlay: true}
    damage_scroll_moves(&so, 0, false, 'scroll frame under an overlay is drawn again', 'scroll frame under an overlay matches full redraw')
    var sr = damage_scroll_state_t{rounded: true, area_bg: 0x203040}
    damage_scroll_moves(&sr, 0, true, 'scroll frame under a bottom-rounded clip moves its pixels, all but the corners', 'scroll frame under a bottom-rounded clip matches full redraw')

    test_property_changes()
    test_text_bytes()
    test_text_after_longer_text()
    test_color_bits_and_canvas_font()
    test_frame_damage()
    test_cover_hint()
    println('context_damage tests:', g_pass, 'passed,', g_fail, 'failed')
}
