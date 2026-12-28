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

fn build_scroll_ui(ptr<core.ui_core_t> ui, int hot_row) {
    (*ui).begin_build(100.0 as f32, 80.0 as f32)
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    var sc = (*ui).scroll()
    sc = sc.style(core.style_column().w(core.sizing_fixed(60.0 as f32)).h(core.sizing_fixed(50.0 as f32)))
    sc = sc.scrollbar(core.SCROLLBAR_NEVER)
    (*ui).container_begin(sc)
    var i = 0
    for i < 6 {
        var col = r.color_hex(0x336699)
        if (i % 2) == 0 { col = r.color_hex(0x224466) }
        if i == hot_row { col = r.color_hex(0xffaa00) }
        (*ui).leaf(core.style_default().w_px(60.0 as f32).h_px(20.0 as f32).bg(col), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
        i += 1
    }
    (*ui).container_end()
    (*ui).container_end()
}

fn list_row(ptr<core.ui_core_t> ui, int i) {
    ui.text('Row').show()
}

fn build_real_list_ui(ptr<core.ui_core_t> ui) {
    (*ui).begin_build(100.0 as f32, 70.0 as f32)
    var root = core.ui_core_column().w_fill().h_fill().p(4.0 as f32)
    (*ui).container_begin(root)
    ui.list(30).row_height(20.0 as f32).h_px(50.0 as f32).w_fill().show(list_row)
    (*ui).container_end()
}

fn main() {
    // --- Scroll container frame loop: incremental scroll helper must match a
    // full redraw pixel-for-pixel, including a hover/style change -----------
    var ui = core.ui_core_new(core.theme_light(true))
    var rr_full = r.renderer_software_new(100.0 as f32, 80.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var rr_inc = r.renderer_software_new(100.0 as f32, 80.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    var tracker = core.ui_scroll_frame_new()
    var offsets = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    offsets.push(0.0 as f32)
    offsets.push(7.0 as f32)
    offsets.push(14.0 as f32)
    offsets.push(21.0 as f32)
    offsets.push(28.0 as f32)
    offsets.push(35.0 as f32)
    var area_id = 0 as u64
    var have_area = false
    var saw_partial = 0
    var saw_move = 0
    var saw_hot_change = false
    var frame = 0
    for frame < offsets.len() {
        var hot = -1
        if frame == 3 { hot = 2 }
        ui.begin_frame(0.0)
        build_scroll_ui(&ui, hot)
        check(ui.end_build(), 'scroll ui end_build')
        if have_area { ui.scroll_to(area_id, offsets[frame]) }
        check(ui.layout_and_publish(1.0 as f32), 'scroll ui layout/publish')
        if !have_area && ui.scroll_areas.len() > 0 {
            area_id = ui.scroll_areas[0].id
            have_area = true
        }
        var sf = core.paint_ui_to_software(&rr_full, &ui)
        var si = core.paint_ui_to_software_scroll(&rr_inc, &ui, &tracker, true)
        check(same_pixels(rr_full.pixels, rr_inc.pixels), 'incremental scroll frame equals full redraw')
        check(hash_pixels(rr_full.pixels) == hash_pixels(rr_inc.pixels), 'incremental scroll hash equals full hash')
        if rr_inc.last_partial { saw_partial += 1 }
        if rr_inc.last_had_move { saw_move += 1 }
        if frame == 3 {
            check(rr_inc.last_partial && rr_inc.last_had_move, 'hot-row + scroll frame keeps partial move')
            if rr_inc.last_partial && rr_inc.last_had_move { saw_hot_change = true }
        }
        check(have_area, 'scroll area id found')
        ui.end_frame()
        frame += 1
    }
    check(saw_partial >= 3, 'tracker produced partial frames for real scroll offsets')
    check(saw_move >= 3, 'tracker produced move-copy frames')
    check(saw_hot_change, 'style change inside moved viewport was damaged and repainted')
    offsets.deinit()

    // allow_scroll=false leaves the renderer on the full path and still agrees.
    ui.begin_frame(0.0)
    build_scroll_ui(&ui, -1)
    check(ui.end_build(), 'guard frame end_build')
    check(ui.layout_and_publish(1.0 as f32), 'guard frame layout')
    var gf = core.paint_ui_to_software(&rr_full, &ui)
    var gi = core.paint_ui_to_software_scroll(&rr_inc, &ui, &tracker, false)
    check(!rr_inc.last_partial, 'allow_scroll false stays full')
    check(same_pixels(rr_full.pixels, rr_inc.pixels), 'allow_scroll false equals full redraw')
    ui.end_frame()

    // --- A virtual list (list.rs) across scrolling frames --------------------
    var ui2 = core.ui_core_new(core.theme_light(true))
    var rf = r.renderer_software_new(100.0 as f32, 70.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
    var ri = r.renderer_software_new(100.0 as f32, 70.0 as f32, 1.0 as f32, r.color_hex(0xffffff))
    var tr2 = core.ui_scroll_frame_new()
    var area2 = 0 as u64
    var have2 = false
    var offs2 = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    offs2.push(0.0 as f32)
    offs2.push(7.0 as f32)
    offs2.push(14.0 as f32)
    offs2.push(21.0 as f32)
    offs2.push(28.0 as f32)
    var saw_real_partial = false
    var f2 = 0
    for f2 < offs2.len() {
        ui2.begin_frame(0.0)
        build_real_list_ui(&ui2)
        check(ui2.end_build(), 'real list end_build')
        if have2 { ui2.scroll_to(area2, offs2[f2]) }
        check(ui2.layout_and_publish(1.0 as f32), 'real list layout/publish')
        if !have2 && ui2.scroll_areas.len() > 0 {
            area2 = ui2.scroll_areas[0].id
            have2 = true
        }
        var s1 = core.paint_ui_to_software(&rf, &ui2)
        var s2 = core.paint_ui_to_software_scroll(&ri, &ui2, &tr2, true)
        check(same_pixels(rf.pixels, ri.pixels), 'real list incremental frame equals full redraw')
        check(hash_pixels(rf.pixels) == hash_pixels(ri.pixels), 'real list incremental hash equals full hash')
        if ri.last_partial { saw_real_partial = true }
        check(have2, 'real list scroll area id found')
        ui2.end_frame()
        f2 += 1
    }
    check(saw_real_partial, 'real list frames used the partial scroll path')
    offs2.deinit()

    println('renderer_scroll_frame tests:', g_pass, 'passed,', g_fail, 'failed')
}
