import cpui.core as core
import cpui.render as render
import allocator as ac

// Ports of cpui's tests of the virtual list's own row heights and keys
// (tests/integration/interaction.rs: rows_of_their_own_heights_scroll_as_far_as_asked,
// a_keyed_list_keeps_its_place_as_rows_come_and_go_above, a_list_reopens_at_the_row_it_was_left_at,
// a_row_taller_than_the_view_shows_its_top_when_revealed) and of List::bordered. Frames run
// offscreen with the platform's fonts in a 400 × 300 window, as the Rust window() does.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0

// A 200 high list of messages of one to four lines each, keyed by their number; or of rows of one
// height, if `fixed`.
pub type chat_t:core.app_t = struct {
    vec<u64> ids
    bool stick
    bool fixed
    // An estimate of a few pixels, far short of what the rows take.
    bool short
    int jump
    bool has_offset
    f32 offset
    // A place to put at the top once, or every pass while `keep` is set.
    bool has_place
    int place_row
    f32 place_offset
    bool keep
    // The place read.
    int top
    f32 top_within
    int built
}

fn chat_new(u64 from, u64 to):chat_t {
    var ids = vec<u64>.alloc(&ac.heap, 0, 0)
    var n = from
    for n < to {
        ids.push(n)
        n += 1
    }
    return chat_t{ids: ids, jump: -1}
}

pub fn chat_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.built = 0
    var list = ui.list(self.ids.len()).h_px(200.0)
    if self.fixed {
        list = list.row_height(20.0)
    } else if self.short {
        list = list.estimated_row_height(2.0)
    } else {
        list = list.estimated_row_height(20.0)
    }
    if self.stick { list = list.stick_to_end() }
    var res = list.row_key(fn(int row):u64 {
        return self.ids[row]
    }).show(fn(ptr<core.ui_core_t> ui, int row) {
        self.built += 1
        var id = self.ids[row]
        var mark = ui.text_mark()
        ui.write_int(id as int)
        var k = 0
        for k < (id % 4) as int {
            ui.write_str('\n…')
            k += 1
        }
        ui.text_written(mark).show()
    })
    if self.jump >= 0 {
        ui.scroll_to_row(res.id, self.jump)
        self.jump = -1
    }
    if self.has_offset {
        ui.scroll_to(res.id, self.offset)
        self.has_offset = false
    }
    if self.has_place {
        ui.set_top_row(res.id, self.place_row, self.place_offset)
        if !self.keep { self.has_place = false }
    }
    var t = ui.top_row(res.id)
    self.top = t[0]
    self.top_within = t[1]
}

type harness_t = struct {
    core.offscreen_t target
    core.app_runner_t runner
}

fn window(ptr<chat_t> app):harness_t {
    var runner = core.app_runner_new(core.app_runner_app_for(app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    return h
}

fn frame(ptr<harness_t> h):core.frame_output_t {
    g_now += 0.016
    return h.target.frame(&h.runner, g_now)
}

fn scroll_at(ptr<harness_t> h, f32 x, f32 y, f32 dx, f32 dy):core.frame_output_t {
    var input = &h.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    input.scroll_x = dx
    input.scroll = dy
    return frame(h)
}

// A built message: its number, node, top and bottom.
type message_t = struct {
    bool some
    u64 number
    u64 node
    f32 top
    f32 bottom
}

// The number a message's text starts with.
fn number_of(string text):(bool, u64) {
    u64 n = 0
    var i = 0
    for i < text.len() && text[i] >= 48 && text[i] <= 57 {
        n = n * 10 + ((text[i] - 48) as u64)
        i += 1
    }
    return (i > 0, n)
}

// The built messages, in the order of the tree.
fn messages(ptr<harness_t> h):vec<message_t> {
    var out = vec<message_t>.alloc(&ac.heap, message_t{}, 0)
    var tree = h.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == core.ACCESS_ROLE_LABEL {
            var name = ''
            if node.has_label { name = node.label } else if node.has_value { name = node.value }
            var parsed = number_of(name)
            if parsed[0] {
                out.push(message_t{some: true, number: parsed[1], node: node.id, top: node.bounds.y, bottom: node.bounds.bottom()})
            }
        }
        i += 1
    }
    return out
}

fn message(ptr<harness_t> h, u64 number):message_t {
    var all = messages(h)
    var i = 0
    for i < all.len() {
        if all[i].number == number { return all[i] }
        i += 1
    }
    return message_t{}
}

fn same(message_t a, message_t b):bool {
    return a.some == b.some && a.node == b.node && a.top == b.top && a.bottom == b.bottom
}

fn near(f32 a, f32 b, f32 by):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < by
}

fn test_rows_of_their_own_heights_scroll_as_far_as_asked() {
    var app = chat_new(0, 10000)
    var h = window(&app)
    frame(&h)
    check(app.built <= 12, 'only the rows in view are built')
    var one = message(&h, 1)
    var two = message(&h, 2)
    check(one.some && two.some && one.bottom == two.top, 'rows touch')
    check(two.bottom - two.top > one.bottom - one.top, 'each as tall as its text')

    app.jump = 5000
    frame(&h)
    check(message(&h, 5000).bottom == 200.0, 'scroll_to_row reveals the row at the bottom')

    // Up over rows never measured: what is in view moves by just as much.
    var step = 0
    for step < 20 {
        var all = messages(&h)
        var seen = message_t{}
        var i = 0
        for i < all.len() {
            if all[i].top >= 0.0 {
                seen = all[i]
                break
            }
            i += 1
        }
        scroll_at(&h, 50.0, 100.0, 0.0, -15.0)
        var top = message(&h, seen.number).top
        check(seen.some && near(top, seen.top + (15.0 as f32), 0.5), 'what is in view moves by as much as asked')
        step += 1
    }
    app.has_offset = true
    app.offset = 3.0e38 as f32
    frame(&h)
    check(message(&h, 9999).bottom == 200.0, 'the end')

    // Sticking to its end, it starts there and follows what is added.
    var sticky = chat_new(0, 100)
    sticky.stick = true
    var h2 = window(&sticky)
    frame(&h2)
    frame(&h2)
    sticky.ids.push(103)
    frame(&h2)
    check(message(&h2, 103).bottom == 200.0, 'a list sticking to its end follows what is added')
}

fn test_a_keyed_list_keeps_its_place_as_rows_come_and_go_above() {
    var s = 0
    for s < 2 {
        var stick = s == 1
        var app = chat_new(1000, 1300)
        app.stick = stick
        var h = window(&app)
        frame(&h)
        app.jump = 100
        frame(&h)
        // The same node in the same place, so what a row holds went with it.
        var before = message(&h, 1100)
        check(before.some, 'row 1100 is built')
        var ids = vec<u64>.alloc(&ac.heap, 0, 0)
        u64 n = 950
        for n < 1000 {
            ids.push(n)
            n += 1
        }
        var i = 0
        for i < app.ids.len() {
            ids.push(app.ids[i])
            i += 1
        }
        app.ids = ids
        frame(&h)
        check(same(message(&h, 1100), before), 'added above, it keeps its place')
        var rest = vec<u64>.alloc(&ac.heap, 0, 0)
        i = 80
        for i < app.ids.len() {
            rest.push(app.ids[i])
            i += 1
        }
        app.ids = rest
        frame(&h)
        check(same(message(&h, 1100), before), 'removed above, it keeps its place')

        // At the start, only a list sticking to its end holds on to the rows it showed.
        app.has_offset = true
        app.offset = 0.0
        frame(&h)
        var front = vec<u64>.alloc(&ac.heap, 0, 0)
        n = 1025
        for n < 1030 {
            front.push(n)
            n += 1
        }
        i = 0
        for i < app.ids.len() {
            front.push(app.ids[i])
            i += 1
        }
        app.ids = front
        frame(&h)
        u64 top = 1025
        if stick { top = 1030 }
        check(message(&h, top).top == 0.0, 'at the start, the rows added before show unless it sticks')
        s += 1
    }
}

fn test_a_list_reopens_at_the_row_it_was_left_at() {
    [bool; 3] fixed = [false, false, true]
    [bool; 3] stick = [false, true, false]
    [bool; 3] short = [false, true, false]
    var v = 0
    for v < 3 {
        var app = chat_new(0, 100)
        app.fixed = fixed[v]
        app.stick = stick[v]
        app.short = short[v]
        var h = window(&app)
        frame(&h)
        // Near the end, where estimates fall shortest of the content below.
        app.jump = 90
        check(!frame(&h).repaint, 'jumping settles within the frame')
        scroll_at(&h, 50.0, 100.0, 0.0, -7.0)
        var left_row = app.top
        var left_within = app.top_within
        var seen = message(&h, left_row as u64).top

        // In a list that has measured none of the rows above, and all within one frame.
        var app2 = chat_new(0, 100)
        app2.fixed = fixed[v]
        app2.stick = stick[v]
        app2.short = short[v]
        var h2 = window(&app2)
        app2.has_place = true
        app2.place_row = left_row
        app2.place_offset = left_within
        check(!frame(&h2).repaint, 'placed within the first frame')
        check(app2.top == left_row && near(app2.top_within, left_within, 0.5), 'top_row reads the place set')
        check(message(&h2, left_row as u64).top == seen, 'the row is where it was left')

        // Past what the content allows, it stops at the end, and asked every pass it idles.
        app2.has_place = true
        app2.place_row = 1 << 40
        app2.place_offset = 0.0
        app2.keep = true
        check(!frame(&h2).repaint, 'past the end, it settles')
        check(!frame(&h2).repaint, 'asked again, it idles')
        var last = message(&h2, 99)
        check(last.some && last.bottom <= 200.0, 'it stops at the end')
        app2.ids = vec<u64>.alloc(&ac.heap, 0, 0)
        frame(&h2)
        check(!frame(&h2).repaint, 'empty, it idles')
        v += 1
    }
}

// Rows 32 high in a view less than that, as a table with a row selected or a list scrolled to a
// row.
pub type tall_t:core.app_t = struct {
    bool table
    int row
}

pub fn tall_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.table {
        var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
        columns.push(core.table_column_new('Name'))
        ui.table(columns, 5).row_height(32.0).h_px(56.0).selected(&self.row).show(fn(ptr<core.ui_table_row_t> row, int i) {
            var m = row.ui.text_mark()
            row.ui.write_str('Row ')
            row.ui.write_int(i)
            row.text_written(m).show()
        })
        return
    }
    var list = ui.list(5).row_height(32.0).h_px(24.0).show(fn(ptr<core.ui_core_t> ui, int i) {
        var mark = ui.text_mark()
        ui.write_str('Row ')
        ui.write_int(i)
        ui.text_written(mark).show()
    })
    if self.row >= 0 {
        ui.scroll_to_row(list.id, self.row)
        self.row = -1
    }
}

fn label_top(ptr<core.app_runner_t> runner, string name):(bool, f32) {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == core.ACCESS_ROLE_LABEL && ((n.has_label && n.label == name) || (n.has_value && n.value == name)) {
            return (true, n.bounds.y)
        }
        i += 1
    }
    return (false, 0.0 as f32)
}

fn test_a_row_taller_than_the_view_shows_its_top_when_revealed() {
    var t = 0
    for t < 2 {
        tall_at(t == 0)
        t += 1
    }
}

fn tall_at(bool table) {
    var app = tall_t{table: table, row: -1}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var target = core.offscreen_new(400.0, 300.0, 1.0)
    runner.start()
    g_now += 0.016
    target.frame(&runner, g_now)
    var start = label_top(&runner, 'Row 0')
    app.row = 2
    g_now += 0.016
    target.frame(&runner, g_now)
    g_now += 0.016
    target.frame(&runner, g_now)
    var top = label_top(&runner, 'Row 2')
    check(start[0] && top[0] && top[1] == start[1], 'a row taller than the view shows its top')
}

// List::bordered: a 1 logical pixel border in the theme's border color.
fn test_bordered_draws_a_border_in_the_theme_color() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_frame(1.0)
    ui.begin_build(400.0, 300.0)
    var list = ui.list(3).bordered()
    check(list.style_value.has_border && list.style_value.border_width == 1.0, 'a 1 pixel border')
    var c = list.style_value.border_color
    var b = theme.border
    check(c.r == b.r && c.g == b.g && c.b == b.b && c.a == b.a, 'in the theme\'s border color')
}

// A list of rows of one height among others: how many, how high the list is, and whether it stays at its end.
pub type log_t:core.app_t = struct {
    int count
    f32 high
    bool stick
    bool has_offset
    f32 offset
    int first
    int last
}

pub fn log_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var list = ui.list(self.count).h_px(self.high).row_height(20.0)
    if self.stick { list = list.stick_to_end() }
    self.first = -1
    self.last = -1
    var res = list.show(fn(ptr<core.ui_core_t> ui, int row) {
        if self.first < 0 { self.first = row }
        self.last = row
        var mark = ui.text_mark()
        ui.write_int(row)
        ui.text_written(mark).show()
    })
    if self.has_offset {
        ui.scroll_to(res.id, self.offset)
        self.has_offset = false
    }
}

int g_seed = 12345
fn random(int n):int {
    g_seed = (g_seed * 1103515245 + 12345) & 0x7fffffff
    return (g_seed >> 8) % n
}

// How far there is to scroll is known before rows of one height are built: a list that follows its end is there in one
// pass, and whatever becomes of the rows, the list and the wheel, a frame shows what the next one without any change does.
fn test_a_list_of_even_rows_is_built_where_it_ends_up() {
    var app = log_t{count: 100, high: 200.0, stick: true}
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)}
    h.runner.start()
    frame(&h)
    frame(&h)
    var step = 0
    var once = true
    for step < 20 {
        app.count += 1 + step % 3
        frame(&h)
        if h.runner.passes_last_frame != 1 || app.last != app.count - 1 { once = false }
        step += 1
    }
    check(once, 'a list at its end follows it in one pass')
    var settled = true
    step = 0
    for step < 600 {
        var what = random(10)
        if what < 4 { app.count = random(60) }
        if what == 4 { app.high = 60.0 + (random(12) * 10) as f32 }
        if what == 5 { app.stick = !app.stick }
        if what == 6 {
            app.has_offset = true
            app.offset = random(900) as f32
        }
        if what > 6 { scroll_at(&h, 50.0, 30.0, 0.0, (random(200) - 100) as f32) } else { frame(&h) }
        var k = 0
        for k < 40 && h.runner.passes_last_frame > 0 && what > 6 {
            // The wheel glides.
            frame(&h)
            k += 1
        }
        var first = app.first
        var last = app.last
        var offset = h.runner.ui.ctx.scrolls[0].state.offset
        frame(&h)
        if first != app.first || last != app.last || offset != h.runner.ui.ctx.scrolls[0].state.offset {
            settled = false
            println('step', step, 'what', what, 'rows', first, last, 'then', app.first, app.last, 'offset', offset, h.runner.ui.ctx.scrolls[0].state.offset)
        }
        step += 1
    }
    check(settled, 'a frame shows a list of even rows where the next one does')
}

fn main() {
    test_a_list_of_even_rows_is_built_where_it_ends_up()
    test_rows_of_their_own_heights_scroll_as_far_as_asked()
    test_a_keyed_list_keeps_its_place_as_rows_come_and_go_above()
    test_a_list_reopens_at_the_row_it_was_left_at()
    test_a_row_taller_than_the_view_shows_its_top_when_revealed()
    test_bordered_draws_a_border_in_the_theme_color()
    println('ui_list tests:', g_pass, 'passed,', g_fail, 'failed')
}
