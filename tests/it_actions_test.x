import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/actions.rs: triggering, what blocks keys, and reading and writing key text (the
// tests not ported in core_action_test).

// cpui::actions! { enum Command { Save = "save", Rescan = "rescan", SelectAll = "select-all", Next = "next" } }
fn commands():vec<string> {
    var all = vec<string>.alloc(&ac.heap, '', 0)
    all.push('save')
    all.push('rescan')
    all.push('select-all')
    all.push('next')
    return all
}

fn same(core.shortcut_t a, core.shortcut_t b):bool {
    return a.key.kind == b.key.kind && a.key.named == b.key.named && a.key.ch == b.key.ch && a.mods.cmd == b.mods.cmd && a.mods.ctrl == b.mods.ctrl && a.mods.alt == b.mods.alt && a.mods.shift == b.mods.shift
}

fn plain(int ch):core.shortcut_t {
    return core.shortcut_t{key: core.keycode_char(ch)}
}

fn parse(string text):core.shortcut_t {
    return core.shortcut_parse(text, tk.is_apple()).value
}

// ---- Editor ----

type editor_t:core.app_t = struct {
    string text
    bool busy
    bool dialog
    // Query the action after declaring the button.
    bool query_after
    // Triggered by Ui::trigger next frame ('' for none).
    string palette
    int save
    int rescan
    int select_all
    int next
    int in_dialog
    core.shortcut_option_t save_key
    int passes
}

fn editor_t.handle(*self, ptr<core.ui_core_t> ui) {
    if ui.action(core.action_key('save')) { self.save += 1 }
    if ui.action(core.action_key('rescan')) { self.rescan += 1 }
    if ui.action(core.action_key('select-all')) { self.select_all += 1 }
    if ui.action(core.action_key('next')) { self.next += 1 }
}

pub fn editor_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.passes += 1
    ui.set_action_enabled(core.action_key('rescan'), !self.busy)
    if self.palette != '' {
        var command = self.palette
        self.palette = ''
        ui.trigger(core.action_key(command))
    }
    if !self.query_after {
        self.handle(ui)
    }
    self.save_key = ui.key_for(core.action_key('save'))
    ui.button('保存').action(core.action_key('save')).show()
    ui.button('重新扫描').action(core.action_key('rescan')).show()
    ui.text_input(&self.text).show()
    if self.dialog {
        ui.open_dialog('dialog')
    }
    ui.dialog('dialog').title('对话框').children(fn(ptr<core.ui_core_t> ui) {
        if ui.action(core.action_key('next')) { self.in_dialog += 1 }
    })
    self.dialog = ui.is_dialog_open('dialog')
    if self.query_after {
        self.handle(ui)
    }
}

// The editor with the keys bound and its second frame built.
fn editor(ptr<editor_t> app):tk.harness_t {
    var h = tk.sized(core.app_runner_app_for(app), 400.0, 400.0)
    var apple = tk.is_apple()
    var km = core.action_keymap_new()
    km.bind('mod-s', 'save', apple)
    km.bind('f5', 'rescan', apple)
    km.bind('mod-r', 'rescan', apple)
    km.bind('mod-a', 'select-all', apple)
    km.bind('j', 'next', apple)
    h.ui().set_keymap(km)
    h.frame()
    return h
}

// Presses `shortcut`, then draws an idle frame.
fn press(ptr<tk.harness_t> h, core.shortcut_t shortcut) {
    h.input().shortcuts.push(shortcut)
    // The editing key a host sends with a shortcut; only select all is needed.
    if same(shortcut, tk.command(97)) {
        h.input().keys.push(core.KEY_SELECT_ALL)
    }
    h.frame()
    h.frame()
}

fn click(ptr<tk.harness_t> h, (f32, f32) at) {
    h.move_to(at[0], at[1])
    h.click_at(at[0], at[1])
    h.frame()
}

fn a_key_triggers_its_action_once() {
    var k = 0
    for k < 2 {
        var app = editor_t{query_after: k == 1}
        var h = editor(&app)
        press(&h, tk.command(115))
        tk.check(app.save == 1, tk.cat('key action: once, query after ', tk.itoa(k)))
        press(&h, core.shortcut_new_key(core.KEY_F5))
        press(&h, tk.command(114))
        tk.check(app.rescan == 2, 'key action: both keys of rescan')
        press(&h, tk.command(115).shift())
        tk.check(app.save == 1, 'key action: with Shift held it is a different key')
        k += 1
    }
}

fn a_bound_button_triggers_its_action_once() {
    var k = 0
    for k < 2 {
        var app = editor_t{query_after: k == 1}
        var h = editor(&app)
        click(&h, h.get(core.ACCESS_ROLE_BUTTON, '保存').center())
        tk.check(app.save == 1, tk.cat('bound button: once, query after ', tk.itoa(k)))
        tk.check(app.rescan == 0, 'bound button: only its own action')
        k += 1
    }
}

fn a_disabled_action_ignores_keys_and_disables_its_buttons() {
    var app = editor_t{busy: true}
    var h = editor(&app)
    press(&h, core.shortcut_new_key(core.KEY_F5))
    click(&h, h.get(core.ACCESS_ROLE_BUTTON, '重新扫描').center())
    tk.check(app.rescan == 0, 'disabled action: keys and buttons ignored')
    app.busy = false
    h.frame()
    press(&h, core.shortcut_new_key(core.KEY_F5))
    click(&h, h.get(core.ACCESS_ROLE_BUTTON, '重新扫描').center())
    tk.check(app.rescan == 2, 'disabled action: enabled again')
}

fn a_focused_text_input_keeps_its_keys() {
    var app = editor_t{}
    var h = editor(&app)
    press(&h, plain(106))
    press(&h, tk.command(97))
    tk.check(app.next == 1 && app.select_all == 1, 'input keys: actions without focus')
    click(&h, h.only(core.ACCESS_ROLE_TEXT_INPUT).center())
    press(&h, plain(106))
    press(&h, tk.command(97))
    press(&h, tk.command(115))
    tk.check(app.next == 1 && app.select_all == 1, 'input keys: characters and select-all go to the input')
    tk.check(app.save == 1, 'input keys: the input does not handle command S')
}

// ---- Probe ----

type probe_t:core.app_t = struct {
    string text
    int seen
}

pub fn probe_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.shortcut_pressed(tk.command(97), tk.is_apple()) { self.seen += 1 }
    ui.text_input(&self.text).show()
}

fn ui_shortcut_skips_keys_the_focused_widget_handles() {
    var app = probe_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 100.0)
    h.shortcut(tk.command(97))
    tk.check(app.seen == 1, 'shortcut skip: seen without focus')
    var rect = h.only(core.ACCESS_ROLE_TEXT_INPUT).rect()
    h.click_at(rect.x + 4.0, rect.y + rect.h / 2.0)
    h.shortcut(tk.command(97))
    tk.check(app.seen == 1, 'shortcut skip: select-all goes to the input while it has focus')
}

fn a_modal_dialog_keeps_keys_from_actions_outside_it() {
    var app = editor_t{dialog: true}
    var h = editor(&app)
    h.frame()
    press(&h, plain(106))
    press(&h, tk.command(115))
    tk.check(app.in_dialog == 1 && app.next == 0, 'modal keys: the dialog\'s own action')
    tk.check(app.save == 0, 'modal keys: none outside it')
}

fn trigger_reports_the_action_within_the_same_frame() {
    var app = editor_t{}
    var h = editor(&app)
    var passes = app.passes
    app.palette = 'save'
    h.frame()
    tk.check(app.save == 1, 'trigger: reported in the same frame')
    // The passes trigger, deliver to the app, and show its change.
    tk.check(app.passes == passes + 3, tk.cat('trigger: three passes, got ', tk.itoa(app.passes - passes)))
    h.frame()
    tk.check(app.save == 1, 'trigger: only once')
}

fn key_for_gives_the_first_key_of_this_platform() {
    var app = editor_t{}
    var h = editor(&app)
    tk.check(app.save_key.ok && same(app.save_key.value, tk.command(115)), 'key for: command S')
    var apple = tk.is_apple()
    var km = core.action_keymap_new()
    km.bind('cmd-,', 'save', apple)
    km.bind('ctrl-alt-s', 'save', apple)
    var keys = km.keys('save', apple)
    if apple {
        tk.check(keys.len() > 0 && same(keys[0], parse('cmd-,')), 'key for: cmd-, on Apple')
    } else {
        tk.check(keys.len() > 0 && same(keys[0], parse('ctrl-alt-s')), 'key for: other platforms have no Command')
    }
}

// ---- Counter ----

type counter_t:core.app_t = struct {
    int saves
    vec<int> shown
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // Declared before the action is handled, so another pass is needed.
    ui.text(tk.itoa(self.saves)).show()
    self.shown.push(self.saves)
    if ui.action(core.action_key('save')) {
        self.saves += 1
    }
    ui.button('Save').action(core.action_key('save')).show()
}

// The change shows in the same frame as the click.
fn state_changed_by_a_clicked_action_shows_in_the_same_frame() {
    var app = counter_t{shown: vec<int>.alloc(&ac.heap, 0, 0)}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 100.0)
    var at = h.get(core.ACCESS_ROLE_BUTTON, 'Save').center()
    h.press_at(at[0], at[1])
    app.shown = vec<int>.alloc(&ac.heap, 0, 0)
    var output = h.release_at(at[0], at[1])
    tk.check(app.saves == 1, 'clicked action: saved')
    tk.check(app.shown.len() > 0 && app.shown[app.shown.len() - 1] == 1, 'clicked action: the last build pass shows the new value')
    tk.check(!output.repaint, 'clicked action: this frame is settled and needs no repaint')
}

// The comma separates, so the text reads back unchanged.
fn a_minus_key_followed_by_more_keys_round_trips() {
    var apple = tk.is_apple()
    var defaults = core.action_keymap_new()
    defaults.bind('mod--', 'save', apple)
    defaults.bind('f3', 'save', apple)
    defaults.bind('-', 'next', apple)
    defaults.bind('f4', 'next', apple)
    var text = defaults.to_text(commands(), apple)
    var empty = core.action_keymap_new()
    var parsed = empty.with_overrides(commands(), text, apple)
    tk.check(parsed[1].len() == 0, tk.cat('minus round trip: no problems in ', text))
    tk.check(parsed[0].eq(&defaults), 'minus round trip: the same keymap')
}

// Reports the problem and keeps the old keys.
fn a_line_of_unknown_keys_keeps_the_old_keys() {
    var apple = tk.is_apple()
    var defaults = core.action_keymap_new()
    defaults.bind('mod-s', 'save', apple)
    var parsed = defaults.with_overrides(commands(), 'save = hyper-x', apple)
    var keys = parsed[0].keys('save', apple)
    tk.check(keys.len() == 1 && same(keys[0], tk.command(115)), 'unknown keys: the old keys kept')
    tk.check(parsed[1].len() == 1 && parsed[1][0].kind == core.KEYMAP_PROBLEM_UNKNOWN_KEY && parsed[1][0].line == 1, 'unknown keys: reported on line 1')
}

fn a_byte_order_mark_is_ignored() {
    var apple = tk.is_apple()
    var empty = core.action_keymap_new()
    var parsed = empty.with_overrides(commands(), '﻿save = mod-k\n', apple)
    tk.check(parsed[1].len() == 0, 'byte order mark: no problems')
    var keys = parsed[0].keys('save', apple)
    tk.check(keys.len() == 1 && same(keys[0], tk.command(107)), 'byte order mark: the key is read')
}

fn main() {
    a_key_triggers_its_action_once()
    a_bound_button_triggers_its_action_once()
    a_disabled_action_ignores_keys_and_disables_its_buttons()
    a_focused_text_input_keeps_its_keys()
    ui_shortcut_skips_keys_the_focused_widget_handles()
    a_modal_dialog_keeps_keys_from_actions_outside_it()
    trigger_reports_the_action_within_the_same_frame()
    key_for_gives_the_first_key_of_this_platform()
    state_changed_by_a_clicked_action_shows_in_the_same_frame()
    a_minus_key_followed_by_more_keys_round_trips()
    a_line_of_unknown_keys_keeps_the_old_keys()
    a_byte_order_mark_is_ignored()
    tk.report('actions')
}
