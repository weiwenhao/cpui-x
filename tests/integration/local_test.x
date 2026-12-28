import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/local.rs: widget local state, per instance, kept across frames, dropped when no
// longer declared.

// A widget of the app's own, placed with Ui::add, counting its clicks in a local.
type counter_t:core.ui_widget_t = struct {
    ptr<u32> count
    ptr<r.rect_t> rect
}

pub fn counter_t.show(*self, ptr<core.ui_core_t> ui):core.ui_core_response_t {
    var n = ui.local_str('n', 0 as u32)
    var start = ui.text_mark()
    ui.write_str('点了 ')
    ui.write_int(n as int)
    ui.write_str(' 次')
    var response = ui.button_written(start).response()
    if response.clicked {
        var kept = ui.local_mut_str('n', 0 as u32)
        *kept += 1
    }
    *self.count = ui.local_str('n', 0 as u32)
    *self.rect = response.rect()
    return response
}

// Counts its drops: Rust's Guard(Rc<Cell<u32>>), whose Drop adds one.
type guard_t = struct {
    ptr<u32> dropped
}

fn guard_drop(anyptr value) {
    var guard = value as ptr<guard_t>
    *guard.dropped += 1
}

type page_t:core.app_t = struct {
    [u32; 2] counts
    [r.rect_t; 2] rects
    bool guard_shown
    u32 dropped
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.add(counter_t{count: &self.counts[0], rect: &self.rects[0]}).show()
    ui.add(counter_t{count: &self.counts[1], rect: &self.rects[1]}).show()
    if self.guard_shown {
        ui.local_mut_str_drop('guard', guard_t{dropped: &self.dropped}, guard_drop)
    }
}

// The page with its second frame built.
fn page(ptr<page_t> app):tk.harness_t {
    var h = tk.sized(core.app_runner_app_for(app), 300.0, 200.0)
    h.frame()
    return h
}

fn click(ptr<tk.harness_t> h, r.rect_t rect) {
    var at = tk.rect_center(rect)
    h.click_at(at[0], at[1])
    h.frame()
}

fn each_instance_keeps_its_own_state_across_frames() {
    var app = page_t{}
    var h = page(&app)
    var first = app.rects[0]
    click(&h, first)
    click(&h, first)
    tk.check(app.counts[0] == 2 && app.counts[1] == 0, 'local: the first counts its own clicks')
    var second = app.rects[1]
    click(&h, second)
    var i = 0
    for i < 5 {
        h.frame()
        i += 1
    }
    tk.check(app.counts[0] == 2 && app.counts[1] == 1, 'local: each keeps its own state across frames')
}

fn state_is_dropped_once_it_is_no_longer_declared() {
    var app = page_t{}
    var h = page(&app)
    app.guard_shown = true
    h.frame()
    h.frame()
    tk.check(app.dropped == 0, 'local: kept while declared')
    app.guard_shown = false
    h.frame()
    tk.check(app.dropped == 1, 'local: dropped once no longer declared')
    h.frame()
    tk.check(app.dropped == 1, 'local: dropped once only')
}

fn main() {
    each_instance_keeps_its_own_state_across_frames()
    state_is_dropped_once_it_is_no_longer_declared()
    tk.report('local')
}
