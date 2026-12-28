import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/keys.rs: keys handled by the focused widget or an open popup are not reported
// to the interface (the tests not ported elsewhere).

type page_t:core.app_t = struct {
    string text
    int clicks
    bool dialog
    // Keys seen before the widgets are declared.
    vec<int> seen
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.key_pressed(core.KEY_BACKSPACE) { self.seen.push(core.KEY_BACKSPACE) }
    if ui.key_pressed(core.KEY_ENTER) { self.seen.push(core.KEY_ENTER) }
    if ui.key_pressed(core.KEY_ESCAPE) { self.seen.push(core.KEY_ESCAPE) }
    if ui.key_pressed(core.KEY_LEFT) { self.seen.push(core.KEY_LEFT) }
    if ui.key_pressed(core.KEY_SPACE) { self.seen.push(core.KEY_SPACE) }
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.text).placeholder('名字').show()
        if ui.button('提交').clicked() { self.clicks += 1 }
    })
    if self.dialog {
        ui.open_dialog('confirm')
    }
    ui.dialog('confirm').title('确认').children(fn(ptr<core.ui_core_t> ui) {
        ui.text('内容').show()
    })
    self.dialog = ui.is_dialog_open('confirm')
}

fn page_new():page_t {
    return page_t{text: '张三', seen: vec<int>.alloc(&ac.heap, 0, 0)}
}

// The keys seen after pressing `key`: '' for none, else their numbers joined by commas.
fn seen_after(ptr<tk.harness_t> h, ptr<page_t> app, int key):string {
    app.seen = vec<int>.alloc(&ac.heap, 0, 0)
    h.key(key)
    var out = ''
    var i = 0
    for i < app.seen.len() {
        if i > 0 { out = tk.cat(out, ',') }
        out = tk.cat(out, tk.itoa(app.seen[i]))
        i += 1
    }
    return out
}

fn keys_reach_the_interface_when_nothing_has_focus() {
    var app = page_new()
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(seen_after(&h, &app, core.KEY_BACKSPACE) == tk.itoa(core.KEY_BACKSPACE), 'nothing focused: Backspace is reported')
    tk.check(seen_after(&h, &app, core.KEY_ENTER) == tk.itoa(core.KEY_ENTER), 'nothing focused: Enter is reported')
    tk.check(app.text == '张三', 'nothing focused: the text is unchanged')
}

fn a_focused_button_keeps_space_and_enter_only() {
    var app = page_new()
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, '提交')
    tk.check(app.clicks == 1, 'focused button: clicked')
    tk.check(seen_after(&h, &app, core.KEY_ENTER) == '', 'focused button: keeps Enter')
    tk.check(seen_after(&h, &app, core.KEY_SPACE) == '', 'focused button: keeps Space')
    tk.check(app.clicks == 3, 'focused button: both clicked it')
    tk.check(seen_after(&h, &app, core.KEY_BACKSPACE) == tk.itoa(core.KEY_BACKSPACE), 'focused button: Backspace is reported')
}

fn keys_are_reported_again_after_focus_moves_away() {
    var app = page_new()
    var h = tk.window(core.app_runner_app_for(&app))
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])
    tk.check(seen_after(&h, &app, core.KEY_BACKSPACE) == '', 'focus moves: the input keeps Backspace')
    h.click(core.ACCESS_ROLE_BUTTON, '提交')
    tk.check(seen_after(&h, &app, core.KEY_BACKSPACE) == tk.itoa(core.KEY_BACKSPACE), 'focus moves: reported again')
    tk.check(app.text == '张', 'focus moves: only the first Backspace edited')
}

fn an_open_dialog_keeps_escape() {
    var app = page_new()
    var h = tk.window(core.app_runner_app_for(&app))
    app.dialog = true
    h.frame()
    tk.check(seen_after(&h, &app, core.KEY_ESCAPE) == '', 'dialog escape: the dialog keeps it')
    tk.check(!app.dialog, 'dialog escape: and closes')
    h.frame()
    tk.check(seen_after(&h, &app, core.KEY_ESCAPE) == tk.itoa(core.KEY_ESCAPE), 'dialog escape: reported once closed')
}

// ---- Search ----

type search_t:core.app_t = struct {
    bool paste
    int actions
    int raw_events
    int received
    bool has_target
    core.ui_core_response_t target
    string text
    [int; 1] keys
}

fn contains_key(vec<int> keys, int key):bool {
    var i = 0
    for i < keys.len() {
        if keys[i] == key { return true }
        i += 1
    }
    return false
}

fn contains_shortcut(vec<core.shortcut_t> all, core.shortcut_t s):bool {
    var i = 0
    for i < all.len() {
        var a = all[i]
        if a.key.kind == s.key.kind && a.key.named == s.key.named && a.key.ch == s.key.ch && a.mods.cmd == s.mods.cmd && a.mods.ctrl == s.mods.ctrl && a.mods.alt == s.mods.alt && a.mods.shift == s.mods.shift { return true }
        i += 1
    }
    return false
}

pub fn search_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var paste = tk.command(118)
    var trigger = false
    var raw = false
    if self.paste {
        trigger = ui.shortcut_pressed(paste, tk.is_apple())
        raw = contains_shortcut(ui.input().shortcuts, paste)
    } else {
        trigger = ui.key_pressed(core.KEY_ESCAPE)
        raw = contains_key(ui.input().keys, core.KEY_ESCAPE)
    }
    if raw { self.raw_events += 1 }
    if trigger && self.has_target {
        self.actions += 1
        ui.focus(self.target)
    }
    var target = core.ui_core_response_t{}
    if self.paste {
        target = ui.text_input(&self.text).response()
    } else {
        self.keys[0] = core.KEY_ESCAPE
        target = ui.canvas(core.sizing_fixed(32.0), core.sizing_fixed(24.0)).keys(&self.keys[0], 1).paint(fn(ptr<core.painter_t> p) {
        })
    }
    var received = false
    if self.paste {
        received = target.pasted
    } else {
        received = ui.key_pressed_on(target, core.KEY_ESCAPE)
    }
    if received { self.received += 1 }
    self.target = target
    self.has_target = true
}

fn focus_replay_delivers_input_without_repeating_app_events() {
    var k = 0
    for k < 2 {
        var paste = k == 1
        var app = search_t{paste: paste}
        var h = tk.window(core.app_runner_app_for(&app))
        if paste {
            h.input().push_shortcut(tk.command(118), tk.is_apple())
            h.input().push_text('abc')
        } else {
            h.input().push_key(core.KEY_ESCAPE)
        }
        h.frame()
        tk.check(app.actions == 1 && app.raw_events == 1 && app.received == 1, tk.cat3('focus replay: once each, paste ', tk.itoa(k), tk.cat3(' got ', tk.itoa(app.actions * 100 + app.raw_events * 10 + app.received), '')))
        if paste {
            tk.check(app.text == 'abc', 'focus replay: the paste reaches the input')
        }
        k += 1
    }
}

fn main() {
    keys_reach_the_interface_when_nothing_has_focus()
    a_focused_button_keeps_space_and_enter_only()
    keys_are_reported_again_after_focus_moves_away()
    an_open_dialog_keeps_escape()
    focus_replay_delivers_input_without_repeating_app_events()
    tk.report('keys')
}
