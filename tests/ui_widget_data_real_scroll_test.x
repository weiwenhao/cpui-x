import cpui.core as core
import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < (0.001 as f32) }
fn col_near(r.color_t a, r.color_t b):bool { return near(a.r, b.r) && near(a.g, b.g) && near(a.b, b.b) && near(a.a, b.a) }
fn opt(u64 id):core.ui_core_opt_id_t { return core.ui_core_opt_id_t{has: true, id: id} }

fn list_row(ptr<core.ui_core_t> ui, int i) {
    ui.leaf(core.style_default().w_fill().h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
}

fn list_frame(ptr<core.ui_core_t> ui, f64 now):core.ui_core_list_result_t {
    ui.begin_frame(now)
    ui.begin_build(300.0 as f32, 180.0 as f32)
    return ui.list(10).row_height(20.0 as f32).h_px(60.0 as f32).w_fill().show(list_row)
}

fn list_done(ptr<core.ui_core_t> ui, string name) {
    check(ui.end_build() && ui.layout_and_publish(1.0), name)
    ui.end_frame()
    ui.ctx.finish_output()
}

// list.rs: the rows a virtual list builds follow the scroll offset the context holds.
fn test_list_context_scroll() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)

    // Frame 1: a scroll_to made during the build is applied when the layout is published.
    var o1 = list_frame(&ui, 1.0)
    var lid = o1.id
    check(o1.first_row == 0 && o1.offset == 0.0, 'list frame 1 starts at the top')
    ui.scroll_to(lid, 55.0)
    list_done(&ui, 'list scroll frame 1 layout')
    var sm = ui.scroll_metrics(lid)[1]
    check(near(sm.viewport, 60.0) && near(sm.extent, 200.0) && near(sm.max_offset(), 140.0), 'list scroll metrics viewport/extent/max')
    check(near(ui.scroll_offset(lid), 55.0), 'list scroll_to offset applied by context publish')
    var vp = ui.scroll_viewport(lid)
    check(vp[0] && near(vp[1].h, 60.0), 'list scroll viewport published')

    // Frame 2: the rebuild reads offset 55 and builds rows 2..7 between two spacers (list.rs
    // plan_rows: floor(55 / 20) to ceil((55 + 60) / 20) + 1).
    var o2 = list_frame(&ui, 1.016)
    check(o2.id == lid && near(o2.offset, 55.0) && o2.first_row == 2 && o2.end_row == 7, 'list rebuild uses context offset for culling')
    list_done(&ui, 'list scroll frame 2 layout')

    // Frame 3: a scroll_to past the end clamps to the most it can scroll.
    list_frame(&ui, 1.032)
    ui.scroll_to(lid, 999.0)
    list_done(&ui, 'list scroll frame 3 layout')
    check(near(ui.scroll_offset(lid), 140.0), 'list scroll offset clamps to max 140')

    // Frame 4: offset 140 builds the last rows, 7..10.
    var o4 = list_frame(&ui, 1.048)
    check(near(o4.offset, 140.0) && o4.first_row == 7 && o4.end_row == 10, 'list context offset 140 reveals final window')
    list_done(&ui, 'list scroll frame 4 layout')
    ui.deinit()
}

fn main() {
    test_list_context_scroll()
    println('ui_widget_data_real_scroll tests:', g_pass, 'passed,', g_fail, 'failed')
}
