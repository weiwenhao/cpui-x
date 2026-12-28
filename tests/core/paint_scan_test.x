import cpui.src.core
import cpui.src.render as r

// paint_ui_software_direct walks the nodes with paint_scan_next: nodes scrolled out of view, a clipped row's
// subtree, a transparent container's subtree, a node whose reach context_damage_reach_slow works out (a shadow
// cast from a border box) and a float on its own layer. Each visible box must keep its color and nothing hidden
// may show, with one layer (subtrees passed over whole) and with two.

int g_pass = 0
int g_fail = 0
string g_tag = ''
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name, g_tag) } }

pub type scan_state_t = struct {
    bool overlay
}

fn row_color(int i):r.color_t {
    return r.color_hex((0x203040 + i * 0x181008) as u32)
}

fn leaf_color(int i):r.color_t {
    return r.color_hex((0x806040 + i * 0x081018) as u32)
}

fn leaf_rgb(int i):u32 {
    return leaf_color(i).argb() & (0x00ffffff as u32)
}

fn row_rgb(int i):u32 {
    return row_color(i).argb() & (0x00ffffff as u32)
}

fn scan_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<scan_state_t>
    var root = core.ui_core_column().w_fill().h_fill().bg(r.color_hex(0xffffff))
    (*ui).container_begin(root)
    var area = core.style_column().w(core.sizing_fixed(60.0 as f32)).h(core.sizing_fixed(50.0 as f32))
    var sc = (*ui).scroll().style(area).scrollbar(core.SCROLLBAR_NEVER)
    (*ui).container_begin(sc)
    var i = 0
    for i < 6 {
        var row = core.ui_core_column().style(core.style_column().w_px(60.0 as f32).h_px(20.0 as f32).bg(row_color(i)))
        row.style_value.clip = true
        (*ui).container_begin(row)
        (*ui).leaf(core.style_default().w_px(40.0 as f32).h_px(20.0 as f32).bg(leaf_color(i)), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
        (*ui).container_end()
        i += 1
    }
    (*ui).container_end()
    var hidden = core.ui_core_column().style(core.style_column().w_px(30.0 as f32).h_px(10.0 as f32).with_opacity(0.0 as f32))
    (*ui).container_begin(hidden)
    (*ui).leaf(core.style_default().w_px(30.0 as f32).h_px(10.0 as f32).bg(r.color_hex(0x00ff00)), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    (*ui).container_end()
    var boxed = core.style_default().w_px(30.0 as f32).h_px(20.0 as f32).bg(r.color_hex(0x0000ff)).border(1.0 as f32, r.color_hex(0x000000))
    boxed = boxed.with_shadow(6.0 as f32, 2.0 as f32, r.color_hex(0x000000).alpha(0.5 as f32))
    (*ui).leaf(boxed, 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    (*ui).leaf(core.style_default().w_px(30.0 as f32).h_px(10.0 as f32).bg(r.color_hex(0xffff00)), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    (*ui).container_end()
    if (*s).overlay {
        (*ui).overlay(core.place_at(150.0 as f32, 10.0 as f32)).style(core.style_column().w_px(20.0 as f32).h_px(20.0 as f32).bg(r.color_hex(0xff00ff))).children(fn(ptr<core.ui_core_t> ui) {
        })
    }
}

fn px(ptr<r.renderer_software_t> rr, int x, int y):u32 {
    return rr.pixels[y * 200 + x] & (0x00ffffff as u32)
}

fn run(bool overlay) {
    var st = scan_state_t{overlay: overlay}
    var app = core.app_runner_app_new(&st as anyptr, scan_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 200.0 as f32, 160.0 as f32)
    runner.start()
    runner.run_frame(0.0)
    var area_id = runner.ui.scroll_areas[0].id
    runner.ui.scroll_to(area_id, 25.0 as f32)
    runner.run_frame(0.01)
    runner.run_frame(0.02)
    var full = r.renderer_software_new(200.0 as f32, 160.0 as f32, 1.0 as f32, r.color_hex(0x101010))
    core.paint_ui_to_software(&full, &runner.ui)
    g_tag = '(one layer)'
    if overlay { g_tag = '(two layers)' }
    // row 0 is above the view, its subtree passed over; rows 1 to 3 show from y -5, 15 and 35, clipped at 50, each a
    // row background beside a narrower leaf
    check(px(&full, 50, 5) == row_rgb(1), 'row 1 after a hidden row painted')
    check(px(&full, 20, 5) == leaf_rgb(1), 'row 1 leaf painted')
    check(px(&full, 50, 25) == row_rgb(2), 'row 2 painted')
    check(px(&full, 20, 25) == leaf_rgb(2), 'row 2 leaf painted')
    check(px(&full, 50, 45) == row_rgb(3), 'row 3 painted')
    check(px(&full, 50, 52) != row_rgb(3), 'row 3 clipped at the view')
    // the transparent container's child does not show
    check(px(&full, 15, 55) == 0xffffff as u32, 'transparent subtree hidden')
    // the bordered box with its shadow, then the box after it
    check(px(&full, 15, 70) == 0x0000ff as u32, 'bordered box painted')
    check(px(&full, 33, 72) != 0xffffff as u32, 'its shadow painted')
    check(px(&full, 15, 85) == 0xffff00 as u32, 'last box painted')
    if overlay {
        check(px(&full, 160, 20) == 0xff00ff as u32, 'float painted on its layer')
    } else {
        check(px(&full, 160, 20) == 0xffffff as u32, 'no float')
    }
}

fn main() {
    run(false)
    run(true)
    println('paint_scan tests:', g_pass, 'passed,', g_fail, 'failed')
}
