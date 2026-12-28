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

fn same_pixels(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn build_box_ui(ptr<core.ui_core_t> ui, int hot) {
    (*ui).begin_build(80.0 as f32, 60.0 as f32)
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    var c1 = r.color_hex(0x2244aa)
    if hot == 0 { c1 = r.color_hex(0xff9900) }
    (*ui).leaf(core.style_default().w_px(40.0 as f32).h_px(20.0 as f32).bg(c1), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    var c2 = r.color_hex(0x22aa44)
    if hot == 1 { c2 = r.color_hex(0xaa22cc) }
    (*ui).leaf(core.style_default().w_px(40.0 as f32).h_px(20.0 as f32).bg(c2), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    (*ui).container_end()
}

fn main() {
    var ui = core.ui_core_new(core.theme_light(true))
    var rr_full = r.renderer_software_new(80.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var rr_inc = r.renderer_software_new(80.0 as f32, 60.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var tracker = core.ui_scroll_frame_new()

    // Frame 0: first frame is full.
    ui.begin_frame(0.0)
    build_box_ui(&ui, -1)
    check(ui.end_build(), 'frame0 end_build')
    check(ui.layout_and_publish(1.0 as f32), 'frame0 layout')
    var s0 = core.paint_ui_to_software(&rr_full, &ui)
    var i0 = core.paint_ui_to_software_incremental(&rr_inc, &ui, &tracker, true, true)
    check(!rr_inc.last_partial && !rr_inc.last_skipped, 'first frame is full')
    check(same_pixels(rr_full.pixels, rr_inc.pixels) && hash_pixels(rr_full.pixels) == hash_pixels(rr_inc.pixels), 'frame0 matches full')
    ui.end_frame()
    var serial0 = rr_inc.serial
    var h0 = hash_pixels(rr_inc.pixels)

    // Identical frame: allow_skip declares empty damage -> skipped painting.
    ui.begin_frame(0.0)
    build_box_ui(&ui, -1)
    check(ui.end_build(), 'frame1 end_build')
    check(ui.layout_and_publish(1.0 as f32), 'frame1 layout')
    var s1 = core.paint_ui_to_software_incremental(&rr_inc, &ui, &tracker, true, true)
    check(rr_inc.last_skipped && rr_inc.plan.skip, 'unchanged frame skips painting')
    check(rr_inc.serial == serial0, 'skip does not advance serial')
    check(hash_pixels(rr_inc.pixels) == h0, 'skip keeps snapshot hash identical')
    ui.end_frame()

    // Style change on box 0: signature damage only; matches a full redraw.
    ui.begin_frame(0.0)
    build_box_ui(&ui, 0)
    check(ui.end_build(), 'frame2 end_build')
    check(ui.layout_and_publish(1.0 as f32), 'frame2 layout')
    var full2 = core.paint_ui_to_software(&rr_full, &ui)
    var inc2 = core.paint_ui_to_software_incremental(&rr_inc, &ui, &tracker, true, true)
    check(rr_inc.last_partial && !rr_inc.last_skipped, 'style change uses partial damage')
    check(!rr_inc.last_had_move, 'style change has no scroll move')
    check(same_pixels(rr_full.pixels, rr_inc.pixels), 'style change partial equals full pixels')
    check(hash_pixels(rr_full.pixels) == hash_pixels(rr_inc.pixels), 'style change partial equals full hash')
    check(rr_inc.pixel_at(10, 10) == 0xffff9900, 'changed box paints new color')
    check(rr_inc.pixel_at(10, 30) == 0xff22aa44, 'unchanged box keeps its color')
    ui.end_frame()

    // Change the second box too.
    ui.begin_frame(0.0)
    build_box_ui(&ui, 1)
    check(ui.end_build(), 'frame3 end_build')
    check(ui.layout_and_publish(1.0 as f32), 'frame3 layout')
    var full3 = core.paint_ui_to_software(&rr_full, &ui)
    var inc3 = core.paint_ui_to_software_incremental(&rr_inc, &ui, &tracker, true, true)
    check(rr_inc.last_partial, 'second style change partial')
    check(same_pixels(rr_full.pixels, rr_inc.pixels), 'second style change equals full')
    check(rr_inc.pixel_at(10, 30) == 0xffaa22cc, 'second box paints new color')
    ui.end_frame()

    // allow_scroll=false keeps the full path even when nothing changed.
    ui.begin_frame(0.0)
    build_box_ui(&ui, 1)
    check(ui.end_build(), 'frame4 end_build')
    check(ui.layout_and_publish(1.0 as f32), 'frame4 layout')
    var h4 = hash_pixels(rr_inc.pixels)
    var s4 = core.paint_ui_to_software_incremental(&rr_inc, &ui, &tracker, false, true)
    check(!rr_inc.last_partial && !rr_inc.last_skipped, 'allow_scroll false uses full path')
    check(hash_pixels(rr_inc.pixels) == h4, 'full path preserves pixels')
    ui.end_frame()

    println('renderer_incremental tests:', g_pass, 'passed,', g_fail, 'failed')
}
