import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/api.rs: stable ids, keys, text sizes, frame timing and the focus inspector
// (the tests not ported elsewhere).

fn large(core.app_runner_app_t app):tk.harness_t {
    return tk.sized(app, 600.0, 400.0)
}

// ---- Hint ----

type hint_t:core.app_t = struct {
    bool show_hint
    string name
}

pub fn hint_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.show_hint {
        ui.text('提示：名字不能为空').show()
    }
    ui.text_input(&self.name).placeholder('名字').show()
    ui.text('在输入框后面的文字').show()
}

fn conditional_label_does_not_move_focus_off_the_input() {
    var app = hint_t{}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])
    h.type_text('张')
    // Ids counted per kind survive the extra text.
    app.show_hint = true
    var out = h.type_text('三')
    tk.check(out.ime, 'conditional label: the input keeps the input method')
    tk.check(app.name == '张三', tk.cat('conditional label: typed into the input: ', app.name))
}

// ---- Todos ----

type todos_t:core.app_t = struct {
    vec<int> keys
    vec<string> texts
}

pub fn todos_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var i = 0
    for i < self.keys.len() {
        var index = i
        ui.key(self.keys[index] as u64, fn(ptr<core.ui_core_t> ui) {
            ui.text_input(&self.texts[index]).placeholder('待办').show()
        })
        i += 1
    }
}

fn keyed_items_keep_focus_when_reordered() {
    var keys = vec<int>.alloc(&ac.heap, 0, 0)
    keys.push(1)
    keys.push(2)
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('买菜')
    texts.push('写代码')
    var app = todos_t{keys: keys, texts: texts}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    var at = h.all(core.ACCESS_ROLE_TEXT_INPUT)[1].center()
    h.click_at(at[0], at[1])
    // Focus follows the keyed item.
    app.keys[0] = 2
    app.keys[1] = 1
    var t = app.texts[0]
    app.texts[0] = app.texts[1]
    app.texts[1] = t
    h.type_text('！')
    tk.check(app.keys[0] == 2 && app.texts[0] == '写代码！', tk.cat('keyed items: the focused item took the text: ', app.texts[0]))
    tk.check(app.keys[1] == 1 && app.texts[1] == '买菜', 'keyed items: the other is unchanged')
}

// ---- Paragraph ----

type paragraph_t:core.app_t = struct {
    bool wrap
    r.rect_t after
}

pub fn paragraph_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().w_px(200.0).with_gap(4.0)).children(fn(ptr<core.ui_core_t> ui) {
        var text = 'CPU 渲染的立即模式 UI 框架：不创建 GPU 上下文，常驻内存更少，中文排版一流。'
        if self.wrap {
            ui.text(text).show()
        } else {
            ui.text(text).truncate().show()
        }
        self.after = ui.button('之后').response().last_rect
    })
}

fn long_labels_wrap_to_their_container() {
    [f32; 2] y = [0.0, 0.0]
    var k = 0
    for k < 2 {
        var app = paragraph_t{wrap: k == 1}
        var h = large(core.app_runner_app_for(&app))
        h.frame()
        h.frame()
        y[k] = app.after.y
        k += 1
    }
    // Wraps to at least three lines.
    var line = tk.theme_light().font_size * 1.5
    tk.check(y[1] >= y[0] + 2.0 * line, tk.cat3('long labels: before ', tk.itoa(y[0] as int), tk.cat(', after ', tk.itoa(y[1] as int))))
}

// ---- LongRow ----

type long_row_t:core.app_t = struct {
    r.rect_t button
}

pub fn long_row_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var text = '第 1 行：CPU 合成，只画看得见的部分，其余的一概不画'
    ui.list(1).row_height(30.0).w_px(200.0).h_px(120.0).show(fn(ptr<core.ui_core_t> ui, int row) {
        ui.text(text).show()
        self.button = ui.button('选中').response().last_rect
    })
}

fn list_rows_keep_text_on_one_line_with_an_ellipsis() {
    var app = long_row_t{}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    h.frame()
    tk.check(app.button.x + app.button.w <= 200.5, 'long row: the button stays in the row')
    var image = h.snapshot()
    var w = image.width as int
    var background = image.pixels[390 * w + 590]
    var spilled = false
    var y = 32
    for y < 120 && !spilled {
        var x = 0
        for x < 200 {
            if image.pixels[y * w + x] != background {
                spilled = true
                break
            }
            x += 1
        }
        y += 1
    }
    tk.check(!spilled, 'long row: text did not spill out of the fixed-height row')
    var text_right = app.button.x as int
    var ends_near_button = false
    y = 0
    for y < 30 && !ends_near_button {
        var x = text_right - 20
        for x < text_right {
            if image.pixels[y * w + x] != background {
                ends_near_button = true
                break
            }
            x += 1
        }
        y += 1
    }
    tk.check(ends_near_button, 'long row: truncated text reaches the button (ellipsis)')
}

// ---- Spaced ----

const LONG = '每一行都是三十像素高，换行以后也一样。'

type spaced_t:core.app_t = struct {
    int unused
}

pub fn spaced_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(200.0).line_height(30.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('一行').show()
        ui.text(LONG).show()
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('运行 ')
            t.code('cargo test')
        }).show()
        ui.text('自己的').line_height(12.0).show()
        ui.heading('标题一').show()
        ui.sidebar_label('分组一')
    })
    ui.heading('标题二').show()
    ui.sidebar_label('分组二')
}

fn a_line_height_sets_the_height_of_each_line() {
    var app = spaced_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    // Text takes no pointer, so read heights from the accessibility tree.
    var one = h.get(core.ACCESS_ROLE_LABEL, '一行').rect().h
    var rich = h.get(core.ACCESS_ROLE_LABEL, '运行 cargo test').rect().h
    var own = h.get(core.ACCESS_ROLE_LABEL, '自己的').rect().h
    tk.check(one == 30.0 && rich == 30.0 && own == 12.0, tk.cat3('line height: ', tk.itoa(one as int), tk.cat3(',', tk.itoa(rich as int), tk.cat(',', tk.itoa(own as int)))))
    var wrapped = h.get(core.ACCESS_ROLE_LABEL, LONG).rect().h
    var lines = (wrapped / 30.0) as int
    tk.check(wrapped >= 60.0 && (lines as f32) * 30.0 == wrapped, tk.cat('line height: wrapped lines, height ', tk.itoa(wrapped as int)))
    // Headings and the text of built-in widgets keep their own.
    tk.check(h.get(core.ACCESS_ROLE_HEADING, '标题一').rect().h == h.get(core.ACCESS_ROLE_HEADING, '标题二').rect().h, 'line height: headings keep their own')
    tk.check(h.get(core.ACCESS_ROLE_LABEL, '分组一').rect().h == h.get(core.ACCESS_ROLE_LABEL, '分组二').rect().h, 'line height: sidebar labels keep their own')
}

// ---- Clamped ----

const BODY = '这条消息很长，会换成好几行，但最多只显示两行，其余的部分以省略号结尾。'

type clamped_t:core.app_t = struct {
    int unused
}

pub fn clamped_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(160.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text(BODY).line_height(20.0).line_clamp(2).show()
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.bold('通知：')
            t.text(BODY)
        }).line_height(20.0).line_clamp(2).show()
    })
}

fn a_line_clamp_keeps_text_to_its_lines() {
    var app = clamped_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    var plain = h.get(core.ACCESS_ROLE_LABEL, BODY).rect().h
    var rich = h.get(core.ACCESS_ROLE_LABEL, tk.cat('通知：', BODY)).rect().h
    tk.check(plain == 40.0 && rich == 40.0, tk.cat3('line clamp: ', tk.itoa(plain as int), tk.cat(',', tk.itoa(rich as int))))
}

// ---- Aligned ----

type aligned_t:core.app_t = struct {
    int align
}

pub fn aligned_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().w_px(200.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('对齐的段落会按行对齐：最后一行比较短。').text_align(self.align).show()
    })
}

// The leftmost inked x of the last line.
fn last_line_start(int align):int {
    var app = aligned_t{align: align}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    var image = h.snapshot()
    var w = image.width as int
    var bg = image.pixels[0]
    var y = (image.height as int) - 1
    for y >= 0 {
        var x = 0
        for x < w {
            if image.pixels[y * w + x] != bg { return x }
            x += 1
        }
        y -= 1
    }
    return -1
}

fn wrapped_lines_follow_the_text_alignment() {
    var start = last_line_start(core.ALIGN_START)
    var center = last_line_start(core.ALIGN_CENTER)
    var end = last_line_start(core.ALIGN_END)
    tk.check(start < center && center < end, tk.cat3('text align: ', tk.itoa(start), tk.cat3(' ', tk.itoa(center), tk.cat(' ', tk.itoa(end)))))
}

// ---- Timing ----

type timing_t:core.app_t = struct {
    bool on
}

pub fn timing_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.profile_frames(self.on)
}

fn count_of(string s, string part):int {
    var n = 0
    var i = 0
    for i + part.len() <= s.len() {
        var j = 0
        var same = true
        for j < part.len() {
            if s[i + j] != part[j] {
                same = false
                break
            }
            j += 1
        }
        if same { n += 1 }
        i += 1
    }
    return n
}

fn frames_are_timed_only_when_asked() {
    var app = timing_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(h.ctx().frame_times().len() == 0, 'timing: off by default')
    app.on = true
    // The frame that turns timing on is already under way, so timing starts with the next one.
    h.frame()
    h.frame()
    h.frame()
    var times = h.ctx().frame_times()
    tk.check(times.len() == 2, tk.cat('timing: each timed frame is kept, got ', tk.itoa(times.len())))
    var phases = true
    var i = 0
    for i < times.len() {
        var t = times[i]
        // Each is rounded on its own; a nanosecond is the least the clock tells.
        if t.total + 0.000000001 < t.input + t.layout + t.paint { phases = false }
        i += 1
    }
    tk.check(phases, 'timing: a frame lasts as long as its phases')
    var trace = h.ctx().frame_trace()
    tk.check(count_of(trace, '{"frames":[{"input":') == 1 && trace[0] == 123, tk.cat('timing: the trace starts with the frames: ', trace))
    tk.check(count_of(trace, '"total":') == 2, tk.cat('timing: two frames in the trace: ', trace))
    app.on = false
    h.frame()
    tk.check(h.ctx().frame_times().len() == 0, 'timing: turning it off forgets the frames kept')
}

// ---- Focus ----

type focus_t:core.app_t = struct {
    bool on
}

pub fn focus_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.inspect_focus(self.on)
    ui.button('One').show()
    ui.button('Two').show()
}

fn the_focus_inspector_keeps_the_widgets_focus_passed_through() {
    var app = focus_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(h.ctx().focus_history().len() == 0, 'inspector history: off by default')
    app.on = true
    h.frame()
    var one = h.get(core.ACCESS_ROLE_BUTTON, 'One').center()
    h.click_at(one[0], one[1])
    var two = h.get(core.ACCESS_ROLE_BUTTON, 'Two').center()
    h.click_at(two[0], two[1])
    var history = h.ctx().focus_history()
    tk.check(history.len() == 2, tk.cat('inspector history: two changes, got ', tk.itoa(history.len())))
    if history.len() == 2 {
        tk.check(history[0].id != history[1].id, 'inspector history: each widget focused is kept')
        tk.check(history[0].via == core.FOCUS_VIA_OTHER && history[1].via == core.FOCUS_VIA_OTHER, 'inspector history: a press is not Tab')
    }
}

fn the_focus_inspector_says_what_moved_focus() {
    var app = focus_t{on: true}
    var h = tk.window(core.app_runner_app_for(&app))
    h.frame()
    h.key(core.KEY_TAB)
    h.key(core.KEY_TAB)
    h.shortcut(core.shortcut_new_key(core.KEY_TAB).shift())
    var history = h.ctx().focus_history()
    tk.check(history.len() == 3, tk.cat('inspector via: three changes, got ', tk.itoa(history.len())))
    if history.len() == 3 {
        tk.check(history[0].via == core.FOCUS_VIA_TAB && history[1].via == core.FOCUS_VIA_TAB, 'inspector via: Tab')
        tk.check(history[2].via == core.FOCUS_VIA_BACK_TAB, 'inspector via: Shift+Tab')
        tk.check(history[0].id == history[2].id, 'inspector via: Shift+Tab goes back')
    }
}

fn focus_shot(bool on):vec<u32> {
    var app = focus_t{on: on}
    var h = tk.window(core.app_runner_app_for(&app))
    var one = h.get(core.ACCESS_ROLE_BUTTON, 'One').center()
    h.click_at(one[0], one[1])
    h.frame()
    return h.snapshot().pixels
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

fn the_focus_inspector_draws_over_the_focused_widget() {
    tk.check(!same_pixels(focus_shot(false), focus_shot(true)), 'inspector draw: the inspector draws over the frame')
}

fn turning_the_focus_inspector_off_paints_over_it() {
    var app = focus_t{on: true}
    var h = tk.window(core.app_runner_app_for(&app))
    var one = h.get(core.ACCESS_ROLE_BUTTON, 'One').center()
    h.click_at(one[0], one[1])
    h.frame()
    app.on = false
    h.frame()
    tk.check(same_pixels(h.snapshot().pixels, focus_shot(false)), 'inspector off: what the inspector drew is painted over')
}

fn main() {
    conditional_label_does_not_move_focus_off_the_input()
    keyed_items_keep_focus_when_reordered()
    long_labels_wrap_to_their_container()
    list_rows_keep_text_on_one_line_with_an_ellipsis()
    a_line_height_sets_the_height_of_each_line()
    a_line_clamp_keeps_text_to_its_lines()
    wrapped_lines_follow_the_text_alignment()
    frames_are_timed_only_when_asked()
    the_focus_inspector_keeps_the_widgets_focus_passed_through()
    the_focus_inspector_says_what_moved_focus()
    the_focus_inspector_draws_over_the_focused_widget()
    turning_the_focus_inspector_off_paints_over_it()
    tk.report('api')
}
