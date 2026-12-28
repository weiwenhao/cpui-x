import cpui.core as core
import cpui.render as render
import allocator as ac

// Port of crates/cpui/tests/integration/pointer_dnd.rs (drag and drop in a window) and the
// drag_out.rs unit tests.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// ---------------------------------------------------------------------------
// A small harness: Harness::press_at / move_to / release at a fixed clock, settle by refreshes.
// ---------------------------------------------------------------------------

f64 g_now = 0.0

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y):core.frame_output_t {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    return runner.run_frame(g_now)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y):core.frame_output_t {
    runner.push_pointer_move(x, y)
    return runner.run_frame(g_now)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y):core.frame_output_t {
    runner.push_pointer_up(x, y)
    return runner.run_frame(g_now)
}

fn frame(ptr<core.app_runner_t> runner):core.frame_output_t {
    return runner.run_frame(g_now)
}

fn key(ptr<core.app_runner_t> runner, int k):core.frame_output_t {
    runner.push_key_down(k)
    var out = runner.run_frame(g_now)
    runner.push_key_up(k)
    return out
}

// Frames a refresh apart while the interface asks for them, as Harness::settle.
fn settle(ptr<core.app_runner_t> runner):core.frame_output_t {
    var out = runner.run_frame(g_now)
    var n = 0
    for out.repaint && n < 600 {
        g_now += 1.0 / 60.0
        out = runner.run_frame(g_now)
        n += 1
    }
    return out
}

fn advance(ptr<core.app_runner_t> runner, f64 seconds):void {
    var end = g_now + seconds
    for g_now + 1.0 / 60.0 <= end {
        g_now += 1.0 / 60.0
        runner.run_frame(g_now)
    }
}

fn center(ptr<core.app_runner_t> runner, u64 id):(f32, f32) {
    var r = runner.ui.ctx.full_rect_of(id)
    return (r[1].x + r[1].w / 2.0, r[1].y + r[1].h / 2.0)
}

// ---------------------------------------------------------------------------
// TabsApp
// ---------------------------------------------------------------------------

type drag_tab_t = struct {
    int index
}

type tabs_app_t = struct {
    vec<string> tabs
    [u64; 3] ids
    int clicks
    int hovered_target
    bool has_relative
    f32 rx
    f32 ry
    bool outside_dragging
    bool has_detached
    string detached
    bool previewed
}

fn remove_tab(ptr<tabs_app_t> s, int at):string {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var removed = ''
    var i = 0
    for i < s.tabs.len() {
        if i == at {
            removed = s.tabs[i]
        } else {
            out.push(s.tabs[i])
        }
        i += 1
    }
    s.tabs = out
    return removed
}

fn insert_tab(ptr<tabs_app_t> s, int at, string tab) {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < s.tabs.len() {
        if i == at { out.push(tab) }
        out.push(s.tabs[i])
        i += 1
    }
    if at >= s.tabs.len() { out.push(tab) }
    s.tabs = out
}

fn tabs_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tabs_app_t>
    s.hovered_target = -1
    s.has_relative = false
    s.outside_dragging = ui.drag_outside_window()
    var has_moved = false
    var moved_from = 0
    var moved_to = 0
    ui.container_begin(ui.row().p(16.0).gap(12.0))
    var i = 0
    for i < s.tabs.len() {
        var title = s.tabs[i]
        ui.key_enter_str(title)
        var r = ui.button_place(ui.button(title))
        ui.key_leave()
        if i < 3 { s.ids[i] = r.id }
        if r.clicked { s.clicks += 1 }
        var index = i
        ui.drag_source(&r, fn():drag_tab_t {
            return drag_tab_t{index: index}
        })
        var target = ui.drop_target<drag_tab_t>(&r)
        if target.hovered() {
            s.hovered_target = i
            var rel = target.pointer_relative()
            s.has_relative = rel[0]
            s.rx = rel[1]
            s.ry = rel[2]
        }
        var dropped = target.drop<drag_tab_t>()
        if dropped != null {
            has_moved = true
            moved_from = dropped.index
            moved_to = i
        }
        i += 1
    }
    ui.container_end()
    s.previewed = false
    var dragged = ui.drag_payload<drag_tab_t>()
    if dragged != null {
        var title = s.tabs[dragged.index]
        ui.drag_preview(fn(ptr<core.ui_core_t> ui) {
            ui.text(title).show()
        })
        s.previewed = true
    }
    var outside = ui.take_dropped_outside<drag_tab_t>()
    if outside != null {
        s.has_detached = true
        s.detached = remove_tab(s, outside.index)
    }
    if has_moved && moved_from != moved_to {
        var tab = remove_tab(s, moved_from)
        insert_tab(s, moved_to, tab)
    }
}

fn tabs_app():tabs_app_t {
    var tabs = vec<string>.alloc(&ac.heap, '', 0)
    tabs.push('main.rs')
    tabs.push('lib.rs')
    tabs.push('Cargo.toml')
    return tabs_app_t{tabs: tabs, hovered_target: -1, detached: ''}
}

fn tabs_are(ptr<tabs_app_t> s, string a, string b, string c):bool {
    return s.tabs.len() == 3 && s.tabs[0] == a && s.tabs[1] == b && s.tabs[2] == c
}

fn test_dragging_past_threshold_reorders_tabs_and_suppresses_click() {
    g_now = 0.0
    var s = tabs_app()
    var app = core.app_runner_app_new(&s as anyptr, tabs_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 500.0 as f32, 200.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    var from = center(&runner, s.ids[0])
    var to = center(&runner, s.ids[2])

    // A small movement still clicks.
    press_at(&runner, from[0], from[1])
    move_to(&runner, from[0] + 2.0, from[1])
    release_at(&runner, from[0] + 2.0, from[1])
    check(s.clicks == 1, 'a small movement still clicks')
    check(tabs_are(&s, 'main.rs', 'lib.rs', 'Cargo.toml'), 'a click does not reorder')

    // Past the threshold onto Cargo.toml: the cursor grabs, the target hovers, a drop reorders and
    // the source is not clicked.
    press_at(&runner, from[0], from[1])
    var out = move_to(&runner, to[0], to[1])
    check(out.cursor == core.CURSOR_GRABBING, 'cursor becomes Grabbing')
    check(s.hovered_target == 2, 'the target under the pointer hovers')
    check(s.has_relative && s.rx >= 0.3 && s.rx <= 0.7 && s.ry >= 0.3 && s.ry <= 0.7, 'normalized relative coords')
    check(runner.ui.is_dragging() && s.previewed && runner.ui.tree.floats.len() == 1, 'a drag in progress shows its preview')
    release_at(&runner, to[0], to[1])
    check(s.clicks == 1, 'drag release does not fire click')
    check(tabs_are(&s, 'lib.rs', 'Cargo.toml', 'main.rs'), 'the drop reorders the tabs')
    check(!runner.ui.is_dragging() && !runner.ui.ctx.drags.has_drag, 'the drop ends the drag')
}

fn test_releasing_outside_window_triggers_detach() {
    g_now = 0.0
    var s = tabs_app()
    var app = core.app_runner_app_new(&s as anyptr, tabs_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 500.0 as f32, 200.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    var from = center(&runner, s.ids[1])
    press_at(&runner, from[0], from[1])
    // Past the threshold, then outside the window.
    move_to(&runner, -20.0, 50.0)
    check(s.outside_dragging, 'dragging outside the window')
    check(s.previewed && runner.ui.tree.floats.len() == 0, 'no preview panel outside the window')
    release_at(&runner, -20.0, 50.0)
    check(s.has_detached && s.detached == 'lib.rs', 'released outside: detached')
    check(s.tabs.len() == 2 && s.tabs[0] == 'main.rs' && s.tabs[1] == 'Cargo.toml', 'the detached tab leaves the row')
}

// ---------------------------------------------------------------------------
// Escape cancels a drag (pointer_dnd.rs InDialog, without the dialog)
// ---------------------------------------------------------------------------

type bin_app_t = struct {
    u64 card
    u64 bin
    bool dropped
}

fn bin_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<bin_app_t>
    var card = ui.button_place(ui.button('Card'))
    s.card = card.id
    ui.drag_source(&card, fn():u8 {
        return 1 as u8
    })
    var bin = ui.button_place(ui.button('Bin'))
    s.bin = bin.id
    var target = ui.drop_target<u8>(&bin)
    if target.drop<u8>() != null { s.dropped = true }
}

fn test_escape_cancels_a_drag() {
    g_now = 0.0
    var s = bin_app_t{}
    var app = core.app_runner_app_new(&s as anyptr, bin_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    var card = center(&runner, s.card)
    var bin = center(&runner, s.bin)
    press_at(&runner, card[0], card[1])
    var out = move_to(&runner, bin[0], bin[1])
    check(out.cursor == core.CURSOR_GRABBING, 'dragging the card')
    key(&runner, core.KEY_ESCAPE)
    check(!runner.ui.ctx.drags.has_drag, 'Escape cancels the drag')
    release_at(&runner, bin[0], bin[1])
    check(!s.dropped, 'nothing is dropped after Escape')
}

// ---------------------------------------------------------------------------
// Scrolling at the edge of a scroll area
// ---------------------------------------------------------------------------

type rows_app_t = struct {
    f32 height
    int count
    f32 first
    u64 row0
    u64 last
}

fn rows_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<rows_app_t>
    ui.container_begin(ui.scroll().h_px(s.height).w_px(200.0))
    var i = 0
    for i < s.count {
        ui.key_enter(i as u64)
        var row = ui.button_place(ui.button('Row').w_fill())
        ui.key_leave()
        var index = i
        ui.drag_source(&row, fn():int {
            return index
        })
        if i == 0 {
            s.first = row.last_rect.y
            s.row0 = row.id
        }
        if i == s.count - 1 { s.last = row.id }
        i += 1
    }
    ui.container_end()
}

fn test_a_drag_near_the_edge_of_a_scroll_area_scrolls_it_to_the_end() {
    g_now = 0.0
    var s = rows_app_t{height: 100.0, count: 20}
    var app = core.app_runner_app_new(&s as anyptr, rows_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    var row = center(&runner, s.row0)
    press_at(&runner, row[0], row[1])
    var top = s.first
    var out = move_to(&runner, row[0], 95.0)
    check(out.repaint, 'frames come while it scrolls')
    // And stop at the end.
    settle(&runner)
    var last = runner.ui.ctx.full_rect_of(s.last)
    check(s.first < top && last[1].bottom() <= 100.5, 'scrolled to the end')
    release_at(&runner, row[0], 95.0)
}

fn test_a_drag_past_the_end_of_a_scroll_area_keeps_scrolling_it() {
    g_now = 0.0
    var s = rows_app_t{height: 100.0, count: 20}
    var app = core.app_runner_app_new(&s as anyptr, rows_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    var row = center(&runner, s.row0)
    press_at(&runner, row[0], row[1])
    var top = s.first
    // Past the bottom of the area, where an item carried to the end takes the pointer.
    move_to(&runner, row[0], 140.0)
    settle(&runner)
    var last = runner.ui.ctx.full_rect_of(s.last)
    check(s.first < top && last[1].bottom() <= 100.5, 'the list the drag came from scrolls to the end')
    release_at(&runner, row[0], 140.0)
}

fn test_a_tall_area_scrolls_from_further_off_than_a_short_one() {
    g_now = 0.0
    var s = rows_app_t{height: 600.0, count: 40}
    var app = core.app_runner_app_new(&s as anyptr, rows_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 700.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    runner.run_frame(g_now)
    var row = center(&runner, s.row0)
    press_at(&runner, row[0], row[1])
    var top = s.first
    // 90 pixels from the bottom of a 600 pixel area: past the least reach, inside its band.
    move_to(&runner, row[0], 510.0)
    advance(&runner, 0.2)
    check(s.first < top, 'a tall area scrolls from further off')
    release_at(&runner, row[0], 510.0)
}

// ---------------------------------------------------------------------------
// Dragging out of the window
// ---------------------------------------------------------------------------

type link_app_t = struct {
    core.drag_out_t drag
    bool shown
    vec<int> ended
    int clicks
    u64 link
}

fn link_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<link_app_t>
    if !s.shown { return }
    var link = ui.button_place(ui.button('Link'))
    s.link = link.id
    if link.clicked { s.clicks += 1 }
    var ended = ui.drag_out(&link, fn():core.drag_out_t {
        return s.drag
    })
    if ended[0] { s.ended.push(ended[1]) }
}

fn test_dragging_out_hands_the_payload_to_the_system_once() {
    g_now = 0.0
    var s = link_app_t{drag: core.drag_out_text('https://example.com'), shown: true, ended: vec<int>.alloc(&ac.heap, 0, 0)}
    var app = core.app_runner_app_new(&s as anyptr, link_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 400.0 as f32, 300.0 as f32)
    runner.start()
    runner.run_frame(g_now)
    var at = center(&runner, s.link)

    // A small movement is a click.
    press_at(&runner, at[0], at[1])
    var out = move_to(&runner, at[0] + 2.0, at[1])
    check(!out.has_drag_out, 'a small movement does not drag out')
    release_at(&runner, at[0] + 2.0, at[1])
    check(s.clicks == 1, 'a small movement is a click')

    // Past the threshold the drag goes to the system, once, and the release is not a click.
    press_at(&runner, at[0], at[1])
    out = move_to(&runner, at[0] + 12.0, at[1])
    check(out.has_drag_out && out.drag_out.as_text() == 'https://example.com', 'the drag goes to the system')
    out = move_to(&runner, at[0] + 20.0, at[1])
    check(!out.has_drag_out, 'only once')
    release_at(&runner, at[0] + 20.0, at[1])
    check(s.clicks == 1, 'the release after a drag out is not a click')

    // How it ended is reported on the frame after, once.
    runner.ui.ctx.input.has_drag_ended = true
    runner.ui.ctx.input.drag_ended = core.DRAG_END_DROPPED
    frame(&runner)
    frame(&runner)
    check(s.ended.len() == 1 && s.ended[0] == core.DRAG_END_DROPPED, 'how it ended is reported once')

    // A source that is gone when it ends does not keep the next drag from starting.
    release_at(&runner, at[0], at[1])
    press_at(&runner, at[0], at[1])
    move_to(&runner, at[0] + 12.0, at[1])
    s.shown = false
    runner.ui.ctx.input.has_drag_ended = true
    runner.ui.ctx.input.drag_ended = core.DRAG_END_CANCELLED
    frame(&runner)
    s.shown = true
    release_at(&runner, at[0] + 12.0, at[1])
    press_at(&runner, at[0], at[1])
    out = move_to(&runner, at[0] + 12.0, at[1])
    check(out.has_drag_out, 'a gone source does not block the next drag out')

    // A drag of nothing does not start.
    release_at(&runner, at[0] + 12.0, at[1])
    s.drag = core.drag_out_text('')
    press_at(&runner, at[0], at[1])
    out = move_to(&runner, at[0] + 12.0, at[1])
    check(!out.has_drag_out, 'a drag of nothing does not start')
}

// ---------------------------------------------------------------------------
// DragOut (drag_out.rs)
// ---------------------------------------------------------------------------

fn test_drag_out_value() {
    var text = core.drag_out_text('https://example.com')
    check(text.label() == 'https://example.com', 'text label')
    var files = core.drag_out_new()
    files.add_file('/tmp/a.txt')
    files.add_file('/tmp/b.txt')
    check(files.label() == '2 files', 'files label')
    var lines = core.drag_out_text('\n  first line  \nsecond')
    check(lines.label() == 'first line', 'the first line that is not blank')
    var one = core.drag_out_new()
    one.add_file('/tmp/photo.png')
    check(one.label() == 'photo.png', 'the name of one file')
    var dir = core.drag_out_new()
    dir.add_file('/tmp/photos/')
    check(dir.label() == 'photos', 'a trailing separator is not a name')
    var dot = core.drag_out_new()
    dot.add_file('/tmp/a.txt/.')
    check(dot.label() == 'a.txt', 'a trailing . drops out')
    var up = core.drag_out_new()
    up.add_file('/tmp/..')
    check(up.label() == '/tmp/..', 'a path that ends in .. shows whole')
    var none = core.drag_out_new()
    check(none.is_empty() && none.label() == '0 files', 'an empty drag')
    // DragOut::files(paths) and as_files.
    var paths = vec<string>.alloc(&ac.heap, '', 0)
    paths.push('/tmp/a.txt')
    paths.push('/tmp/b.txt')
    var both = core.drag_out_files(paths)
    var listed = both.as_files()
    check(listed.len() == 2 && listed[0] == '/tmp/a.txt' && listed[1] == '/tmp/b.txt' && both.label() == '2 files', 'DragOut::files keeps the paths in order')
    check(core.drag_out_text('').is_empty() && !text.is_empty(), 'empty text is empty')
}

fn main() {
    test_drag_out_value()
    test_dragging_past_threshold_reorders_tabs_and_suppresses_click()
    test_releasing_outside_window_triggers_detach()
    test_escape_cancels_a_drag()
    test_a_drag_near_the_edge_of_a_scroll_area_scrolls_it_to_the_end()
    test_a_drag_past_the_end_of_a_scroll_area_keeps_scrolling_it()
    test_a_tall_area_scrolls_from_further_off_than_a_short_one()
    test_dragging_out_hands_the_payload_to_the_system_once()
    println('ui_drag tests:', g_pass, 'passed,', g_fail, 'failed')
}
