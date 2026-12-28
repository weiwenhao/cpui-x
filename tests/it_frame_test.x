import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/frame.rs: frame flow, cursors, middle clicks and clicks in a row, scrollbars,
// window requests and wakeups (the tests not ported elsewhere).

int g_woken = 0

fn ints(vec<u32> v):string {
    var out = ''
    var i = 0
    for i < v.len() {
        if i > 0 { out = tk.cat(out, ',') }
        out = tk.cat(out, tk.itoa(v[i] as int))
        i += 1
    }
    return out
}

// ---- Counter ----

type counter_t:core.app_t = struct {
    int count
    string name
    int double
    int middle
    // The click count of each click.
    vec<u32> runs
    vec<string> menu
    int first_row
}

fn counter_new():counter_t {
    return counter_t{runs: vec<u32>.alloc(&ac.heap, 0 as u32, 0), menu: vec<string>.alloc(&ac.heap, '', 0)}
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading(tk.cat('计数 ', tk.itoa(self.count))).show()
        var button = ui.button('加一').response()
        if button.clicked { self.count += 1 }
        if button.clicked && button.double_clicked() { self.double += 1 }
        if button.middle_clicked { self.middle += 1 }
        if button.clicked {
            self.runs.push(button.clicks)
        }
        ui.context_menu(button).children(fn(ptr<core.ui_core_t> ui) {
            if ui.menu_item('复制').clicked() { self.menu.push('复制') }
            if ui.menu_item('删除').clicked() { self.menu.push('删除') }
        })
        ui.text_input(&self.name).placeholder('名字').show()
        self.first_row = 1 << 30
        ui.list(1000).row_height(20.0).w_fill().h_px(100.0).show(fn(ptr<core.ui_core_t> ui, int row) {
            if row < self.first_row { self.first_row = row }
            ui.text(tk.cat3('第 ', tk.itoa(row), ' 行')).show()
        })
    })
}

fn counter(ptr<counter_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 400.0, 400.0)
}

fn heading(ptr<tk.harness_t> h):string {
    return h.only(core.ACCESS_ROLE_HEADING).node.label
}

fn the_presented_frame_reflects_state_changed_by_its_input() {
    var app = counter_new()
    var h = counter(&app)
    var at = h.get(core.ACCESS_ROLE_BUTTON, '加一').center()
    h.click_at(at[0], at[1])
    // The heading, declared first, already shows the count in the release frame.
    tk.check(app.count == 1 && heading(&h) == '计数 1', tk.cat('presented frame: heading ', heading(&h)))
}

fn clicks_in_a_row_are_counted_until_a_pause() {
    var app = counter_new()
    var h = counter(&app)
    var at = h.get(core.ACCESS_ROLE_BUTTON, '加一').center()
    h.advance(0.0)
    h.click_at(at[0], at[1])
    h.advance(0.2)
    h.click_at(at[0], at[1])
    h.advance(0.2)
    h.click_at(at[0], at[1])
    h.advance(0.6)
    h.click_at(at[0], at[1])
    tk.check(ints(app.runs) == '1,2,3,1', tk.cat('clicks in a row: ', ints(app.runs)))
    tk.check(app.count == 4 && app.double == 1, 'clicks in a row: only the second is a double click')
}

fn keyboard_and_assistive_clicks_count_one_even_after_a_double_click() {
    var app = counter_new()
    var h = counter(&app)
    var at = h.get(core.ACCESS_ROLE_BUTTON, '加一').center()
    h.click_at(at[0], at[1])
    h.click_at(at[0], at[1])
    var target = h.get(core.ACCESS_ROLE_BUTTON, '加一').id
    tk.check(h.ctx().accessibility_action(target, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'one click: assistive click accepted')
    h.frame()
    h.key(core.KEY_SPACE)
    tk.check(ints(app.runs) == '1,2,1,1', tk.cat('one click: ', ints(app.runs)))
    tk.check(app.double == 1, 'one click: one double click')
}

fn hovering_a_text_input_shows_the_text_cursor() {
    var app = counter_new()
    var h = counter(&app)
    tk.check(h.frame().cursor == core.CURSOR_DEFAULT, 'text cursor: the default first')
    tk.check(!h.ctx().pointer_grabbed(), 'text cursor: nothing grabs the pointer')
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    tk.check(h.move_to(input[0], input[1]).cursor == core.CURSOR_TEXT, 'text cursor: over the input')
}

fn a_middle_click_is_released_on_the_widget_it_was_pressed_on() {
    var app = counter_new()
    var h = counter(&app)
    var on = h.get(core.ACCESS_ROLE_BUTTON, '加一').center()
    var k = 0
    for k < 2 {
        var to_y = on[1]
        if k == 1 { to_y = on[1] + 200.0 }
        var input = h.input()
        input.has_pointer = true
        input.pointer_x = on[0]
        input.pointer_y = on[1]
        input.middle_pressed = true
        input.middle_down = true
        h.frame()
        input = h.input()
        input.has_pointer = true
        input.pointer_x = on[0]
        input.pointer_y = to_y
        input.middle_released = true
        input.middle_down = false
        h.frame()
        k += 1
    }
    tk.check(app.middle == 1 && app.count == 0, 'middle click: only the one released on it')
}

// ---- Pin ----

type pin_t:core.app_t = struct {
    bool has
    bool pinned
}

pub fn pin_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has {
        self.has = false
        ui.set_always_on_top(self.pinned)
    }
}

fn always_on_top_requests_reach_the_frame_they_were_made_in() {
    var app = pin_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 100.0, 100.0)
    tk.check(!h.output.has_always_on_top, 'always on top: none at first')
    app.has = true
    app.pinned = true
    var out = h.frame()
    tk.check(out.has_always_on_top && out.always_on_top, 'always on top: on')
    tk.check(!h.frame().has_always_on_top, 'always on top: sent once')
    app.has = true
    app.pinned = false
    out = h.frame()
    tk.check(out.has_always_on_top && !out.always_on_top, 'always on top: off')
}

// ---- Waiting ----

type waiting_t:core.app_t = struct {
    int ask
}

pub fn waiting_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var ask = self.ask
    self.ask = 0
    if ask == 1 {
        ui.request_attention(core.ATTENTION_CRITICAL)
    } else if ask == 2 {
        // The last request of the frame wins.
        ui.request_attention(core.ATTENTION_INFORMATIONAL)
        ui.cancel_attention()
        ui.focus_window()
    }
}

fn focus_and_attention_requests_reach_the_frame_they_were_made_in() {
    var app = waiting_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 100.0, 100.0)
    var idle = h.output
    tk.check(!idle.focus_window && !idle.has_attention, 'attention: nothing at first')
    app.ask = 1
    var asked = h.frame()
    tk.check(asked.has_attention && asked.attention_has && asked.attention == core.ATTENTION_CRITICAL, 'attention: critical')
    tk.check(!asked.focus_window, 'attention: no focus asked')
    tk.check(!h.frame().has_attention, 'attention: sent once')
    app.ask = 2
    var done = h.frame()
    tk.check(done.has_attention && !done.attention_has, 'attention: cancelled')
    tk.check(done.focus_window, 'attention: focus the window')
    tk.check(!h.frame().focus_window, 'attention: focus sent once')
}

// ---- Inbox ----

type inbox_t:core.app_t = struct {
    int unread
}

pub fn inbox_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.set_title(tk.cat3('Inbox (', tk.itoa(self.unread), ')'))
    if self.unread > 0 {
        ui.set_badge(tk.itoa(self.unread))
    } else {
        ui.clear_badge()
    }
}

fn a_title_and_badge_set_every_frame_reach_the_window_when_they_change() {
    var app = inbox_t{unread: 3}
    var h = tk.sized(core.app_runner_app_for(&app), 100.0, 100.0)
    var first = h.output
    tk.check(first.has_title && first.title == 'Inbox (3)', 'title badge: the first title')
    tk.check(first.has_badge && first.badge_has && first.badge == '3', 'title badge: the first badge')
    var again = h.frame()
    tk.check(!again.has_title && !again.has_badge, 'title badge: unchanged')
    app.unread = 12
    var more = h.frame()
    tk.check(more.has_title && more.title == 'Inbox (12)', 'title badge: a new title')
    tk.check(more.has_badge && more.badge_has && more.badge == '12', 'title badge: a longer text')
    app.unread = 1
    var fewer = h.frame()
    tk.check(fewer.has_badge && fewer.badge_has && fewer.badge == '1', 'title badge: a shorter one')
    app.unread = 0
    var read = h.frame()
    tk.check(read.has_badge && !read.badge_has, 'title badge: cleared')
    tk.check(!h.frame().has_badge, 'title badge: cleared once')
}

// ---- Drop ----

type drop_t:core.app_t = struct {
    vec<string> files
    bool hovering
    vec<string> texts
}

pub fn drop_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var dropped = ui.dropped_files()
    var i = 0
    for i < dropped.len() {
        self.files.push(dropped[i])
        i += 1
    }
    self.hovering = ui.files_hovering()
    var text = ui.dropped_text()
    if text[0] { self.texts.push(text[1]) }
    if ui.dropped_files().len() > 0 {
        ui.set_fullscreen(true)
    }
}

fn dropped_files_and_fullscreen_requests_pass_through() {
    var app = drop_t{files: vec<string>.alloc(&ac.heap, '', 0), texts: vec<string>.alloc(&ac.heap, '', 0)}
    // A window reports files in the input itself.
    var h = tk.sized(core.app_runner_app_for(&app), 100.0, 100.0)
    h.input().file_hover = true
    var hovering = h.frame()
    tk.check(app.hovering && !hovering.has_fullscreen, 'drops: files hovering')
    h.input().file_hover = false
    h.input().dropped.push('/tmp/a.txt')
    var dropped = h.frame()
    tk.check(app.files.len() == 1 && app.files[0] == '/tmp/a.txt', 'drops: the file is reported')
    tk.check(dropped.has_fullscreen && dropped.fullscreen, 'drops: fullscreen asked')
    h.input().has_dropped_text = true
    h.input().dropped_text = 'hi'
    h.frame()
    tk.check(app.texts.len() == 1 && app.texts[0] == 'hi', 'drops: the text is reported')
    h.frame()
    tk.check(app.files.len() == 1, 'drops: dropped files are reported for one frame')
    tk.check(app.texts.len() == 1, 'drops: and text for one frame')
}

fn dragging_the_scrollbar_scrolls_the_list() {
    var app = counter_new()
    var h = counter(&app)
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).rect()
    // The list is below the input, its scrollbar at the right.
    var right = input.x + input.w
    var top = input.y + input.h + 10.0
    h.move_to(right - 5.0, top + 6.0)
    tk.check(h.ctx().pointer_grabbed(), 'scrollbar drag: the scrollbar handles its own drag')
    h.press()
    tk.check(app.first_row == 0, 'scrollbar drag: at the top')
    h.move_to(right - 5.0, top + 6.0 + 38.0)
    // Track 96, thumb 24: just over half of the 72 travel scrolls just over halfway.
    tk.check(app.first_row >= 480 && app.first_row < 560, tk.cat('scrollbar drag: first row ', tk.itoa(app.first_row)))
}

// ---- Commands ----

type commands_t:core.app_t = struct {
    int passes
    bool wake
}

pub fn commands_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.passes += 1
    ui.set_title(tk.cat3('第 ', tk.itoa(self.passes), ' 帧'))
    if self.wake {
        self.wake = false
        ui.waker().wake()
        ui.quit()
    }
}

fn starts_with(string s, string prefix):bool {
    if s.len() < prefix.len() { return false }
    var i = 0
    for i < prefix.len() {
        if s[i] != prefix[i] { return false }
        i += 1
    }
    return true
}

fn wakers_quit_and_title_reach_the_window_layer() {
    var app = commands_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 100.0, 100.0)
    g_woken = 0
    h.ctx().set_waker(core.waker_new(fn() {
        g_woken += 1
    }))
    app.wake = true
    var asked = h.frame()
    tk.check(g_woken >= 1, 'waker: woken')
    tk.check(asked.quit, 'waker: quit asked')
    tk.check(asked.has_title && starts_with(asked.title, '第 '), 'waker: the title')
    tk.check(!h.frame().quit, 'waker: the quit request is reported for one frame')
}

// ---- Strip ----

type strip_t:core.app_t = struct {
    f32 first
}

pub fn strip_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).w_px(240.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.scroll().style(core.style_row().w_fill().with_gap(10.0)).children(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < 10 {
                var index = i
                ui.key(index as u64, fn(ptr<core.ui_core_t> ui) {
                    var button = ui.button(tk.itoa(index)).w(core.sizing_fixed(80.0)).response()
                    if index == 0 {
                        self.first = button.last_rect.x
                    }
                })
                i += 1
            }
        })
    })
}

fn rows_scroll_sideways_with_either_wheel_axis() {
    var app = strip_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 200.0)
    tk.check(app.first == 20.0, 'sideways: at the start')
    h.scroll_at(100.0, 30.0, 150.0, 0.0)
    h.frame()
    tk.check(app.first == -130.0, tk.cat('sideways: the horizontal wheel, at ', tk.itoa(app.first as int)))
    // With no vertical scroll area, the wheel scrolls it, up to 890 - 200.
    h.scroll_at(100.0, 30.0, 0.0, 1000.0)
    h.frame()
    tk.check(app.first == 20.0 - 690.0, tk.cat('sideways: the vertical wheel, at ', tk.itoa(app.first as int)))
}

fn main() {
    the_presented_frame_reflects_state_changed_by_its_input()
    clicks_in_a_row_are_counted_until_a_pause()
    keyboard_and_assistive_clicks_count_one_even_after_a_double_click()
    hovering_a_text_input_shows_the_text_cursor()
    a_middle_click_is_released_on_the_widget_it_was_pressed_on()
    always_on_top_requests_reach_the_frame_they_were_made_in()
    focus_and_attention_requests_reach_the_frame_they_were_made_in()
    a_title_and_badge_set_every_frame_reach_the_window_when_they_change()
    dropped_files_and_fullscreen_requests_pass_through()
    dragging_the_scrollbar_scrolls_the_list()
    wakers_quit_and_title_reach_the_window_layer()
    rows_scroll_sideways_with_either_wheel_axis()
    tk.report('frame')
}
