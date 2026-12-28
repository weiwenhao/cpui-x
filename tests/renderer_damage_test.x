import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn hash_pixels(vec<u32> px):u64 {
    var h = 1469598103934665603 as u64
    var i = 0
    for i < px.len() {
        h = (h ^ (px[i] as u64)) * (1099511628211 as u64)
        i += 1
    }
    return h
}

fn count_changed(r.renderer_software_t rr, vec<u32> before):int {
    var n = 0
    var i = 0
    for i < before.len() {
        if before[i] != rr.pixels[i] { n += 1 }
        i += 1
    }
    return n
}

fn main() {
    var bg = r.color_hex(0x101010)
    var blue = r.color_hex(0x0000ff)
    var red = r.color_hex(0xff0000)
    var green = r.color_hex(0x00ff00)

    // --- Damage-driven partial redraw with clip -----------------------------
    var rr = r.renderer_software_new(100.0 as f32, 100.0 as f32, 1.0 as f32, bg)
    var f = rr.begin()
    check(!rr.last_partial, 'first frame is full')
    f.rect(r.rect_new(0.0 as f32, 0.0 as f32, 50.0 as f32, 100.0 as f32), blue)
    f.rect(r.rect_new(50.0 as f32, 0.0 as f32, 50.0 as f32, 100.0 as f32), red)
    rr.end(true)
    check(rr.pixel_at(10, 10) == 0xff0000ff && rr.pixel_at(60, 10) == 0xffff0000, 'full frame baseline painted')
    var h0 = hash_pixels(rr.pixels)

    // Declare only the left half dirty; draw over the whole window. The clip
    // must keep the right half unchanged.
    rr.state.damage_next_frame(r.rect_new(0.0 as f32, 0.0 as f32, 50.0 as f32, 100.0 as f32))
    var before = rr.present_copy()
    f = rr.begin()
    check(rr.last_partial, 'declared damage takes the partial plan')
    check(rr.plan.partial && rr.plan.requested, 'renderer_state plan is partial')
    check(rr.last_dirty.x0 == 0 && rr.last_dirty.y0 == 0 && rr.last_dirty.x1 == 50 && rr.last_dirty.y1 == 100, 'dirty clip is the physical damage rect')
    f.rect(r.rect_new(0.0 as f32, 0.0 as f32, 100.0 as f32, 100.0 as f32), green)
    rr.end(true)
    check(rr.pixel_at(10, 10) == 0xff00ff00, 'dirty half repainted green')
    check(rr.pixel_at(60, 10) == 0xffff0000, 'outside dirty clip kept previous red')
    check(count_changed(rr, before.pixels) == 5000, 'only the 50x100 dirty pixels changed')
    var h1 = hash_pixels(rr.pixels)
    check(h1 != h0, 'snapshot hash changes after real repaint')

    // A partial repaint with identical content must reproduce the same hash.
    rr.state.damage_next_frame(r.rect_new(10.0 as f32, 20.0 as f32, 30.0 as f32, 40.0 as f32))
    f = rr.begin()
    check(rr.last_partial, 'second declared damage partial')
    f.rect(r.rect_new(0.0 as f32, 0.0 as f32, 50.0 as f32, 100.0 as f32), green)
    f.rect(r.rect_new(50.0 as f32, 0.0 as f32, 50.0 as f32, 100.0 as f32), red)
    rr.end(true)
    check(hash_pixels(rr.pixels) == h1, 'same scene partial repaint matches previous hash')

    // Area beyond the partial limit falls back to a full redraw.
    rr.state.damage_next_frame(r.rect_new(0.0 as f32, 0.0 as f32, 100.0 as f32, 100.0 as f32))
    f = rr.begin()
    check(!rr.last_partial && !rr.plan.partial, 'large damage falls back to full redraw')
    f.rect(r.rect_new(0.0 as f32, 0.0 as f32, 50.0 as f32, 100.0 as f32), blue)
    rr.end(true)
    check(rr.pixel_at(60, 10) == 0xff101010, 'full redraw cleared old right half to background')

    // Empty damage on an up-to-date buffer skips painting entirely.
    f = rr.begin()
    rr.end(true)
    check(rr.pixel_at(10, 10) == 0xff101010, 'no-damage frame redraws whole buffer to background')
    var step0 = rr.serial
    var skip_before = rr.present_copy()
    rr.state.damage_next_frame(r.rect_new(5.0 as f32, 5.0 as f32, 0.0 as f32, 0.0 as f32))
    f = rr.begin()
    check(rr.last_skipped && rr.plan.skip, 'zero-area damage skips the frame')
    rr.end(true)
    check(rr.serial == step0, 'skipped frame does not advance the serial')
    check(count_changed(rr, skip_before.pixels) == 0, 'skipped frame leaves every pixel untouched')
    skip_before.pixels.deinit()
    before.pixels.deinit()

    // --- Scroll/move optimization: move_rect copies pixels -------------------
    var rm = r.renderer_software_new(80.0 as f32, 80.0 as f32, 1.0 as f32, bg)
    f = rm.begin()
    f.rect(r.rect_new(10.0 as f32, 30.0 as f32, 20.0 as f32, 10.0 as f32), blue)
    rm.end(true)
    check(rm.pixel_at(15, 32) == 0xff0000ff && rm.pixel_at(15, 22) == 0xff101010, 'scroll baseline')
    var hm0 = hash_pixels(rm.pixels)
    rm.state.scroll_next_frame(r.rect_new(0.0 as f32, 0.0 as f32, 80.0 as f32, 80.0 as f32), 0.0 as f32, -5.0 as f32)
    f = rm.begin()
    check(rm.last_partial, 'scroll uses partial plan')
    check(rm.last_had_move && rm.plan.has_move, 'scroll plan carries a move')
    check(rm.last_move.dy == -5 && rm.last_move.dx == 0, 'move delta recorded')
    check(rm.last_dirty.y0 == 75 && rm.last_dirty.y1 == 80, 'scroll damage is the bottom strip')
    // Draw nothing: the unchanged blue rectangle should only exist moved up 5px.
    rm.end(true)
    check(rm.pixel_at(15, 27) == 0xff0000ff, 'moved copy now at y 25..35')
    check(rm.pixel_at(15, 32) == 0xff0000ff, 'moved copy original row still inside moved rect')
    check(rm.pixel_at(15, 37) == 0xff101010, 'old bottom row of moved rect is background')
    check(rm.pixel_at(15, 22) == 0xff101010, 'above moved copy stays background')
    check(hash_pixels(rm.pixels) != hm0, 'scroll move changes snapshot hash')

    // --- Ui paint: scroll clip from paint items + damage repaint hash --------
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_build(80.0 as f32, 60.0 as f32)
    ui.tree.nodes[0].style.padding.left = 10.0 as f32
    ui.tree.nodes[0].style.padding.top = 10.0 as f32
    var clip_style = core.style_column().w_px(40.0 as f32).h_px(20.0 as f32).overflow_hidden()
    ui.container_begin(core.ui_core_container_new(clip_style))
    var scroll_node = ui.tree.current()
    var red_box = core.style_default().w_px(40.0 as f32).h_px(15.0 as f32).bg(red)
    var green_box = core.style_default().w_px(40.0 as f32).h_px(15.0 as f32).bg(green)
    var blue_box = core.style_default().w_px(40.0 as f32).h_px(15.0 as f32).bg(blue)
    ui.leaf(red_box, 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.leaf(green_box, 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.leaf(blue_box, 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    ui.container_end()
    check(ui.end_build(), 'scroll Ui end_build')
    ui.tree.nodes[scroll_node as int].scroll_y = 10
    check(ui.layout(1.0 as f32), 'scroll Ui layout')

    var scene_bg = r.color_hex(0x202020)
    var ru = r.renderer_software_new(80.0 as f32, 60.0 as f32, 1.0 as f32, scene_bg)
    var snap = core.paint_ui_to_software(&ru, &ui)
    check(snap.width == 80 && snap.height == 60, 'scroll Ui snapshot')
    // Root padding 10, scroll viewport at (10,10)-(50,30), scroll_y 10:
    // red box now occupies y 0..15 (visible 10..15), green 15..30, blue 30..45 clipped.
    check(ru.pixel_at(20, 12) == 0xffff0000, 'scrolled red box visible in top viewport rows')
    check(ru.pixel_at(20, 20) == 0xff00ff00, 'scrolled green box visible')
    check(ru.pixel_at(20, 35) == 0xff202020, 'blue child clipped by scroll viewport clip')
    check(ru.pixel_at(5, 20) == 0xff202020, 'outside scroll viewport clip stays background')
    var hu = hash_pixels(ru.pixels)
    ru.state.damage_next_frame(r.rect_new(15.0 as f32, 15.0 as f32, 30.0 as f32, 10.0 as f32))
    var snap_partial = core.paint_ui_to_software(&ru, &ui)
    check(ru.last_partial, 'Ui repaint over damage is partial')
    check(hash_pixels(ru.pixels) == hu, 'partial Ui repaint matches full snapshot hash')

    println('renderer_damage tests:', g_pass, 'passed,', g_fail, 'failed')
}
