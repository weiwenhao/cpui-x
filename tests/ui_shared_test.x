// The shared Ui helpers widgets build on: Ui::local/local_mut, widget_text, note_off/is_off/
// arrow_choice, ctx.toggles, culled rows, set_position/set_size, the row requests of lists and
// the public scroll API (ui.rs, ui/list.rs, ui/scroll.rs).
import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0

fn begin(ptr<core.ui_core_t> ui, f32 w, f32 h) {
    g_now += 0.016
    ui.begin_frame(g_now)
    ui.begin_build(w, h)
}

fn finish(ptr<core.ui_core_t> ui) {
    check(ui.end_build(), 'build ends cleanly')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
}

pub type counter_t = struct {
    int n
    f32 x
}

fn locals_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    begin(&ui, 100.0 as f32, 100.0 as f32)
    var c = ui.local_mut(7 as u64, counter_t{n: 1, x: 0.5})
    check(c.n == 1 && c.x == 0.5, 'local_mut starts from init')
    c.n += 1
    var k = ui.local(8 as u64, 5 as i64)
    check(k == 5, 'local starts from init')
    var s = ui.local_mut_str('name', 3.5)
    check(*s == 3.5, 'local_mut_str starts from init')
    *s = 4.5
    finish(&ui)

    begin(&ui, 100.0 as f32, 100.0 as f32)
    var c2 = ui.local_mut(7 as u64, counter_t{n: 1})
    check(c2.n == 2 && c2.x == 0.5, 'local_mut kept while declared')
    var s2 = ui.local_str('name', 0.0)
    check(s2 == 4.5, 'local_str reads the kept value')
    // Another key in a container is another value.
    ui.container_begin(ui.column())
    var inner = ui.local_mut(7 as u64, counter_t{n: 9})
    check(inner.n == 9, 'keys are scoped to the container')
    ui.container_end()
    finish(&ui)

    // Not declared for a frame: dropped.
    begin(&ui, 100.0 as f32, 100.0 as f32)
    finish(&ui)
    begin(&ui, 100.0 as f32, 100.0 as f32)
    var c3 = ui.local_mut(7 as u64, counter_t{n: 1})
    check(c3.n == 1, 'local dropped when not declared')
    finish(&ui)

    // The key holding another type starts over.
    begin(&ui, 100.0 as f32, 100.0 as f32)
    var f = ui.local_mut(7 as u64, 2.5)
    check(*f == 2.5, 'local of another type starts from init')
    finish(&ui)
}

fn widget_text_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    begin(&ui, 200.0 as f32, 100.0 as f32)
    ui.text_place(ui.widget_text('Hi'))
    finish(&ui)
    var tree = ui.accessibility()
    check(tree.nodes.len() == 2 && tree.nodes[0].role == core.ACCESS_ROLE_LABEL && tree.nodes[0].value == 'Hi', 'widget text is described as text')
}

fn push_keys(ptr<core.ui_core_t> ui, int a, int b, int c) {
    ui.ctx.input.end_frame()
    if a != 0 { ui.ctx.input.push_key(a) }
    if b != 0 { ui.ctx.input.push_key(b) }
    if c != 0 { ui.ctx.input.push_key(c) }
}

fn arrow_choice_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    begin(&ui, 100.0 as f32, 100.0 as f32)
    var values = vec<int>.alloc(&ac.heap, 0, 0)
    values.push(10)
    values.push(20)
    values.push(30)
    values.push(40)
    values.push(50)
    var off = vec<int>.alloc(&ac.heap, 0, 0)
    off.push(40)
    off.push(20)
    var run = ui.note_off(values, off)
    check(run[1] - run[0] == 2 && ui.ctx.disabled_items[run[0] as int] == 1 && ui.ctx.disabled_items[run[0] as int + 1] == 3, 'note_off notes indices in order')
    check(ui.is_off(run[0], run[1], 1) && ui.is_off(run[0], run[1], 3) && !ui.is_off(run[0], run[1], 0) && !ui.is_off(run[0], run[1], 4), 'is_off')
    var none = ui.note_off(values, vec<int>.alloc(&ac.heap, 0, 0))
    check(none[0] == none[1] && !ui.is_off(none[0], none[1], 1), 'empty run')
    var up = core.KEY_UP
    var down = core.KEY_DOWN
    var home = core.KEY_HOME
    var end = core.KEY_END

    push_keys(&ui, down, 0, 0)
    var a = ui.arrow_choice(up, down, true, home, end, -1, 5, run[0], run[1])
    check(a[0] == 0 && a[1], 'forward from none chooses the first')
    a = ui.arrow_choice(up, down, true, home, end, 0, 5, run[0], run[1])
    check(a[0] == 2 && a[1], 'forward skips an option that is off')
    push_keys(&ui, up, 0, 0)
    a = ui.arrow_choice(up, down, true, home, end, 2, 5, run[0], run[1])
    check(a[0] == 0 && a[1], 'back skips an option that is off')
    a = ui.arrow_choice(up, down, true, home, end, 0, 5, run[0], run[1])
    check(a[0] == 0 && !a[1], 'back stops at the first')
    a = ui.arrow_choice(up, down, true, home, end, -1, 5, run[0], run[1])
    check(a[0] == 0 && a[1], 'back from none chooses the first')
    push_keys(&ui, end, 0, 0)
    a = ui.arrow_choice(up, down, true, home, end, 0, 5, run[0], run[1])
    check(a[0] == 4 && a[1], 'End goes to the last')
    a = ui.arrow_choice(up, down, false, home, end, 0, 5, run[0], run[1])
    check(a[0] == 0 && !a[1], 'without ends End is not handled')
    push_keys(&ui, home, 0, 0)
    a = ui.arrow_choice(up, down, true, home, end, 4, 5, run[0], run[1])
    check(a[0] == 0 && a[1], 'Home goes to the first')
    push_keys(&ui, down, down, down)
    a = ui.arrow_choice(up, down, true, home, end, 0, 5, run[0], run[1])
    check(a[0] == 4 && a[1], 'keys apply in order and stop at the end')
    push_keys(&ui, down, up, 0)
    a = ui.arrow_choice(up, down, true, home, end, 0, 5, run[0], run[1])
    check(a[0] == 0 && a[1], 'there and back again still changed')
    ui.ctx.input.end_frame()
    finish(&ui)
    check(ui.ctx.disabled_items.len() == 2, 'disabled items kept until the next build')
    begin(&ui, 100.0 as f32, 100.0 as f32)
    check(ui.ctx.disabled_items.len() == 0, 'disabled items cleared each build')
    finish(&ui)
}

fn toggles_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    var outer = 100 as u64
    var inner = 101 as u64
    var plain = 102 as u64
    begin(&ui, 100.0 as f32, 100.0 as f32)
    var t = ui.ctx.toggle_entry(plain, true, ui.frame)
    check(t.open && t.seen == ui.frame, 'entry inserted open')
    ui.ctx.set_toggle(outer, true, ui.frame)
    ui.ctx.set_toggle(inner, true, ui.frame)
    ui.ctx.set_inside(inner, outer)
    finish(&ui)
    var g = ui.ctx.toggle(plain)
    check(g[0] && g[1], 'toggle kept while declared')
    check(ui.ctx.inside_of(inner)[0] && ui.ctx.inside_of(inner)[1] == outer, 'inside recorded')

    // The outer branch closes: the inner one is hidden, and keeps whether it is open.
    begin(&ui, 100.0 as f32, 100.0 as f32)
    ui.ctx.set_toggle(outer, false, ui.frame)
    ui.ctx.toggle_entry(plain, false, ui.frame).seen = ui.frame
    finish(&ui)
    var gi = ui.ctx.toggle(inner)
    check(gi[0] && gi[1], 'a branch inside a closed one is kept')
    var gp = ui.ctx.toggle(plain)
    check(gp[0] && gp[1], 'or_insert keeps the existing value')

    // Nothing declared: all go, with where they were declared.
    begin(&ui, 100.0 as f32, 100.0 as f32)
    finish(&ui)
    check(!ui.ctx.toggle(outer)[0] && !ui.ctx.toggle(inner)[0] && !ui.ctx.toggle(plain)[0], 'undeclared toggles dropped')
    check(!ui.ctx.inside_of(inner)[0] && ui.ctx.toggles.len() == 0 && ui.ctx.inside.len() == 0, 'storage compacted')

    begin(&ui, 100.0 as f32, 100.0 as f32)
    ui.ctx.set_toggle(plain, true, ui.frame)
    var removed = ui.ctx.remove_toggle(plain)
    check(removed[0] && removed[1] && !ui.ctx.toggle(plain)[0], 'remove_toggle')
    var again = ui.ctx.toggle_entry(plain, false, ui.frame)
    check(!again.open && ui.ctx.toggle(plain)[0], 'a removed toggle is inserted again')
    finish(&ui)
    check(ui.ctx.toggles.len() == 1, 'one live toggle after compaction')
}

int g_built = 0

fn culled_frame(ptr<core.ui_core_t> ui, u64 cid, f32 offset, bool set):u64 {
    begin(ui, 200.0 as f32, 200.0 as f32)
    var area = ui.container_begin(ui.scroll().h(core.sizing_fixed(100.0 as f32)).w_fill())
    if set { ui.set_scroll_offset(area, offset) }
    var rows = ui.begin_culled(cid, 20.0 as f32)
    g_built = 0
    var i = 0
    for i < 50 {
        if ui.culled_row(&rows, i == 49) {
            ui.leaf(core.style_default().w_fill().h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
            g_built += 1
        }
        i += 1
    }
    ui.end_culled(rows)
    ui.container_end()
    check(ui.end_build(), 'culled build')
    ui.layout_and_publish(1.0 as f32)
    return area
}

fn culled_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    var cid = 555 as u64
    var area = culled_frame(&ui, cid, 0.0 as f32, false)
    check(g_built == 11, 'before layout, a window height of rows and the kept one')
    var full = ui.ctx.full_rect_of(cid)
    check(full[0] && full[1].h == 1000.0, 'skipped rows keep their space')
    ui.end_frame()
    ui.ctx.finish_output()

    culled_frame(&ui, cid, 0.0 as f32, false)
    check(g_built == 16, 'the visible part and a screen each side')
    check(!ui.ctx.relayout, 'still inside the window')
    ui.end_frame()
    ui.ctx.finish_output()

    culled_frame(&ui, cid, 600.0 as f32, true)
    check(ui.scroll_offset(area) == 600.0, 'scrolled to 600')
    check(ui.ctx.relayout, 'a scroll asks for another pass')
    ui.end_frame()
    ui.ctx.finish_output()
    // The rows were built for the old view: the next pass sees the visible part leave the
    // window and asks for one more, which builds the rows near the new view.
    culled_frame(&ui, cid, 0.0 as f32, false)
    check(g_built == 16 && ui.ctx.relayout, 'the visible part left the window: another pass')
    var w = ui.cull_window(cid)
    check(w[0] == 400.0 && w[1] == 900.0, 'window around the visible part')
    ui.end_frame()
    ui.ctx.finish_output()
    culled_frame(&ui, cid, 0.0 as f32, false)
    check(g_built == 26 && !ui.ctx.relayout, 'rows near the new view and the kept one')
    ui.end_frame()
    ui.ctx.finish_output()
}

fn position_size_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    begin(&ui, 100.0 as f32, 100.0 as f32)
    var n = ui.leaf(core.style_default().w_px(10.0 as f32).h_px(10.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
    var range = ui.push_text('Item')
    ui.describe(9, n, core.ACCESS_ROLE_LIST_BOX_OPTION).label = range
    ui.set_position(3)
    ui.set_size(40)
    finish(&ui)
    var tree = ui.accessibility()
    var at = tree.find(9)
    check(at >= 0 && tree.nodes[at].has_position_in_set && tree.nodes[at].position_in_set == 3, 'set_position')
    check(tree.nodes[at].has_size_of_set && tree.nodes[at].size_of_set == 40, 'set_size')
}

fn list_row(ptr<core.ui_core_t> ui, int i) {
    ui.leaf(core.style_default().w_fill().h_px(20.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
}

u64 g_list = 0

fn list_frame(ptr<core.ui_core_t> ui, int scroll_to, int top, f32 within) {
    begin(ui, 200.0 as f32, 300.0 as f32)
    if scroll_to >= 0 { ui.scroll_to_row(g_list, scroll_to) }
    if top >= 0 { ui.set_top_row(g_list, top, within) }
    var res = ui.list(100).row_height(20.0 as f32).h_px(100.0 as f32).w_fill().show(list_row)
    g_list = res.id
    finish(ui)
}

fn list_rows_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    list_frame(&ui, -1, -1, 0.0 as f32)
    var t = ui.top_row(g_list)
    check(t[0] == 0 && t[1] == 0.0, 'top row of a list at its start')
    list_frame(&ui, 30, -1, 0.0 as f32)
    check(ui.scroll_offset(g_list) == 520.0, 'scroll_to_row reveals the row at the bottom')
    t = ui.top_row(g_list)
    check(t[0] == 26 && t[1] == 0.0, 'top row after the reveal')
    begin(&ui, 200.0 as f32, 300.0 as f32)
    ui.scroll_to_row(g_list, 28)
    check(ui.ctx.row_requests.len() == 0, 'a row in view asks for nothing')
    ui.scroll_to_row(g_list, 2)
    check(ui.ctx.row_requests.len() == 1 && ui.ctx.row_requests[0].row == 2, 'a row out of view is requested')
    ui.scroll_to_row(g_list, 3)
    check(ui.ctx.row_requests.len() == 1 && ui.ctx.row_requests[0].row == 3, 'the last request for a list counts')
    ui.list(100).row_height(20.0 as f32).h_px(100.0 as f32).w_fill().show(list_row)
    finish(&ui)
    check(ui.scroll_offset(g_list) == 60.0, 'revealed from below: at the top')
    list_frame(&ui, -1, 10, 5.0 as f32)
    t = ui.top_row(g_list)
    check(ui.scroll_offset(g_list) == 205.0 && t[0] == 10 && t[1] == 5.0, 'set_top_row with an offset within the row')
    list_frame(&ui, -1, 99, 0.0 as f32)
    check(ui.scroll_offset(g_list) == 1900.0, 'set_top_row stops at the end')
    begin(&ui, 200.0 as f32, 300.0 as f32)
    ui.set_top_row(g_list, 95, 0.0 as f32)
    check(ui.ctx.row_requests.len() == 0, 'a top row the list is at asks for nothing')
    ui.list(100).row_height(20.0 as f32).h_px(100.0 as f32).w_fill().show(list_row)
    finish(&ui)
}

fn scroll_api_test() {
    var ui = core.ui_core_new(core.theme_light(true))
    check(ui.is_scrolled_to_end(12345), 'an area not laid out counts as at its end')
    check(ui.scroll_offset_x(12345) == 0.0 && !ui.scroll_metrics_x(12345)[0], 'no across scroll for an unknown area')
    var area = 0 as u64
    var k = 0
    for k < 4 {
        begin(&ui, 200.0 as f32, 300.0 as f32)
        area = ui.container_begin(ui.scroll().h(core.sizing_fixed(100.0 as f32)).w_fill())
        if k == 1 { ui.set_scroll_offset(area, 1000.0 as f32) }
        if k == 2 { ui.set_scroll_offset(area, 150.0 as f32) }
        if k == 3 { ui.set_scroll_offset(area, -5.0 as f32) }
        ui.leaf(core.style_default().w_fill().h_px(500.0 as f32), 0.0 as f32, 0.0 as f32, core.ui_core_content_box())
        ui.container_end()
        finish(&ui)
        if k == 0 { check(!ui.is_scrolled_to_end(area) && ui.scroll_offset(area) == 0.0, 'starts at the top') }
        if k == 1 { check(ui.is_scrolled_to_end(area) && ui.scroll_offset(area) == 400.0, 'set_scroll_offset clamps to the end') }
        if k == 2 { check(!ui.is_scrolled_to_end(area) && ui.scroll_offset(area) == 150.0, 'set_scroll_offset') }
        if k == 3 { check(ui.scroll_offset(area) == 0.0, 'a negative offset is the top') }
        k += 1
    }
    check(!ui.scroll_metrics_x(area)[0] && ui.scroll_offset_x(area) == 0.0, 'a vertical area does not scroll across')
    begin(&ui, 200.0 as f32, 300.0 as f32)
    ui.set_scroll_offset_x(area, 30.0 as f32)
    check(ui.ctx.offset_requests.len() == 1 && ui.ctx.offset_requests[0].id == core.context_across(area) && ui.ctx.offset_requests[0].offset == 30.0, 'set_scroll_offset_x asks the across axis')
    ui.set_scroll_offset_x(area, 40.0 as f32)
    check(ui.ctx.offset_requests.len() == 1 && ui.ctx.offset_requests[0].offset == 40.0, 'the last request for an area counts')
    finish(&ui)
}

fn main() {
    locals_test()
    widget_text_test()
    arrow_choice_test()
    toggles_test()
    culled_test()
    position_size_test()
    list_rows_test()
    scroll_api_test()
    println('ui_shared tests:', g_pass, 'passed,', g_fail, 'failed')
}
