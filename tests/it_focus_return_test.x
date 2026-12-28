import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/focus_return.rs: focus goes back where it was once a popup, a dialog or a
// revealed subtree closes.

fn focused_id(ptr<tk.harness_t> h):u64 {
    var f = h.focused()
    if !f[0] { return 0 }
    return f[1].id
}

fn is_focused(ptr<tk.harness_t> h, int role, string name):bool {
    var f = h.focused()
    var e = h.find(role, name)
    return f[0] && e[0] && f[1].id == e[1].id
}

// ---- Page ----

type page_t:core.app_t = struct {
    int fruit
    // Declares the dialog's trigger, so that a test can take it away.
    bool trigger
    vec<core.select_option_t> fruits
}

fn page_new():page_t {
    var fruits = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    fruits.push(core.select_option(0, 'Apple'))
    fruits.push(core.select_option(1, 'Banana'))
    fruits.push(core.select_option(2, 'Cherry'))
    return page_t{trigger: true, fruits: fruits}
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(8.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.select_box(&self.fruit, self.fruits).show()
        var more = ui.button('More').response()
        ui.popover(more).children(fn(ptr<core.ui_core_t> ui) {
            ui.button('Inside').show()
        })
        // Keyed, so that taking it away leaves the ids of the others alone.
        if self.trigger {
            ui.key_str('rename', fn(ptr<core.ui_core_t> ui) {
                if ui.button('Rename').clicked() { ui.open_dialog('rename') }
            })
        }
        ui.dialog('rename').title('Rename').children(fn(ptr<core.ui_core_t> ui) {
            ui.button('Keep').show()
            if ui.button('Done').clicked() {
                ui.close_dialog('rename')
            }
        })
        if ui.button('Delete').clicked() {
            ui.open_dialog('delete')
        }
        ui.alert_dialog('delete', 'Delete?').confirm('Yes').confirmed()
        if ui.button('Goal').clicked() {
            ui.open_dialog('goal')
        }
        ui.drawer('goal').title('Goal').children(fn(ptr<core.ui_core_t> ui) {
            ui.button('Set').show()
        })
    })
}

fn page(ptr<page_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 600.0, 500.0)
}

fn dialogs(ptr<tk.harness_t> h):int {
    // Role::Dialog and Role::AlertDialog: cpui describes both kinds as Dialog.
    return h.all(core.ACCESS_ROLE_DIALOG).len()
}

fn escape_from_a_select_list_entered_with_the_arrows_returns_to_the_select() {
    var app = page_new()
    var h = page(&app)
    h.key(core.KEY_TAB)
    tk.check(focused_id(&h) == h.only(core.ACCESS_ROLE_COMBO_BOX).id, 'select list: tab focuses the select')
    h.key(core.KEY_ENTER)
    h.frame()
    h.key(core.KEY_DOWN)
    h.frame()
    tk.check(focused_id(&h) != h.only(core.ACCESS_ROLE_COMBO_BOX).id, 'select list: the arrows move focus into the list')
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(h.all(core.ACCESS_ROLE_LIST_BOX).len() == 0, 'select list: escape closes the list')
    tk.check(focused_id(&h) == h.only(core.ACCESS_ROLE_COMBO_BOX).id, 'select list: focus back on the select')
}

fn a_dialog_returns_focus_to_its_trigger_however_it_closes() {
    var app = page_new()
    var h = page(&app)
    h.click(core.ACCESS_ROLE_BUTTON, 'Rename')
    h.frame()
    h.click(core.ACCESS_ROLE_BUTTON, 'Keep')
    h.frame()
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Keep'), 'dialog return: a click focuses Keep')
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(dialogs(&h) == 0, 'dialog return: escape closes it')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Rename'), 'dialog return: after Escape')

    h.click(core.ACCESS_ROLE_BUTTON, 'Rename')
    h.frame()
    h.click(core.ACCESS_ROLE_BUTTON, 'Done')
    h.frame()
    tk.check(dialogs(&h) == 0, 'dialog return: its button closes it')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Rename'), 'dialog return: after its button')

    h.click(core.ACCESS_ROLE_BUTTON, 'Rename')
    h.frame()
    h.click_at(590.0, 490.0)
    h.frame()
    tk.check(dialogs(&h) == 0, 'dialog return: the scrim closes it')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Rename'), 'dialog return: after the scrim')
}

fn a_dialog_whose_trigger_is_gone_leaves_focus_alone() {
    var app = page_new()
    var h = page(&app)
    h.click(core.ACCESS_ROLE_BUTTON, 'Rename')
    h.frame()
    app.trigger = false
    h.frame()
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(dialogs(&h) == 0, 'trigger gone: closed')
    tk.check(!h.focused()[0], 'trigger gone: nothing is focused')
}

fn an_alert_dialog_and_a_drawer_return_focus_to_their_triggers() {
    var app = page_new()
    var h = page(&app)
    h.key(core.KEY_TAB)
    h.key(core.KEY_TAB)
    h.key(core.KEY_TAB)
    h.key(core.KEY_TAB)
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Delete'), 'alert return: tab reaches Delete')
    h.key(core.KEY_ENTER)
    h.frame()
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Yes'), 'alert return: its button takes focus')
    h.key(core.KEY_ENTER)
    h.frame()
    tk.check(dialogs(&h) == 0, 'alert return: confirmed and closed')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Delete'), 'alert return: back on Delete')

    h.click(core.ACCESS_ROLE_BUTTON, 'Goal')
    h.frame()
    h.click(core.ACCESS_ROLE_BUTTON, 'Set')
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(dialogs(&h) == 0, 'drawer return: escape closes it')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Goal'), 'drawer return: back on Goal')
}

// ---- Tools: a reveal ----

type tools_t:core.app_t = struct {
    bool open
    bool restore
    int clicks
    int builds
    bool has_shown
    f32 shown
    core.ui_core_response_t trigger
}

pub fn tools_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.has_shown = false
    ui.container(core.style_column().p(20.0).with_gap(8.0)).children(fn(ptr<core.ui_core_t> ui) {
        var trigger = ui.button('Tools').response()
        self.trigger = trigger
        if trigger.clicked {
            self.open = !self.open
        }
        ui.button('Outside').show()
        var reveal = ui.reveal('tools', self.open)
        if self.restore {
            reveal = reveal.restore_focus(trigger)
        }
        reveal.children(fn(ptr<core.ui_core_t> ui, f32 shown) {
            self.builds += 1
            self.has_shown = true
            self.shown = shown
            ui.column().opacity(shown).children(fn(ptr<core.ui_core_t> ui) {
                if ui.button('Pin').clicked() {
                    self.clicks += 1
                }
            })
        })
    })
}

fn tools(ptr<tools_t> app, bool restore, bool motion):tk.harness_t {
    app.open = true
    app.restore = restore
    var h = tk.harness_with(tk.setup_new().size(400.0, 300.0).motion(motion), core.app_runner_app_for(app))
    h.settle()
    return h
}

fn a_reveal_closes_inert_while_drawn_and_resumes_from_its_progress() {
    var app = tools_t{}
    var h = tools(&app, false, true)
    tk.check(app.has_shown && app.shown == 1.0, 'reveal: fully shown')
    var pin = h.get(core.ACCESS_ROLE_BUTTON, 'Pin').center()
    var pin_id = h.get(core.ACCESS_ROLE_BUTTON, 'Pin').id

    app.open = false
    h.advance(0.016)
    var fading = app.shown
    tk.check(app.has_shown, 'reveal: still drawn while it fades out')
    tk.check(fading > 0.0 && fading < 1.0, 'reveal: part way out')
    tk.check(!h.find(core.ACCESS_ROLE_BUTTON, 'Pin')[0], 'reveal: out of the access tree while closing')
    // A click there reaches nothing in it.
    var clicks = app.clicks
    h.click_at(pin[0], pin[1])
    tk.check(app.clicks == clicks, 'reveal: a click reaches nothing in it')
    // Neither does assistive technology find it, or Tab reach it.
    tk.check(!h.ctx().accessibility_action(pin_id, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'reveal: assistive technology does not find it')
    h.click(core.ACCESS_ROLE_BUTTON, 'Outside')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Outside'), 'reveal: outside takes focus')
    h.key(core.KEY_TAB)
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Tools'), 'reveal: tab passes over it, round to the start')

    // Reopening while it fades resumes from where it is.
    app.open = true
    h.advance(0.016)
    var resumed = app.shown
    tk.check(app.has_shown && resumed > fading && resumed < 1.0, 'reveal: reopening resumes from its progress')
    tk.check(h.find(core.ACCESS_ROLE_BUTTON, 'Pin')[0], 'reveal: back in the access tree')
    h.click(core.ACCESS_ROLE_BUTTON, 'Pin')
    tk.check(app.clicks == clicks + 1, 'reveal: takes clicks again')

    // Once fully hidden it is no longer built.
    app.open = false
    h.settle()
    tk.check(!app.has_shown, 'reveal: not shown once hidden')
    var builds = app.builds
    h.frame()
    tk.check(app.builds == builds, 'reveal: no longer built')
}

fn a_reveal_restores_focus_inside_and_preserves_it_outside() {
    var app = tools_t{}
    var h = tools(&app, true, true)
    // Focus outside is kept.
    h.click(core.ACCESS_ROLE_BUTTON, 'Outside')
    app.open = false
    h.advance(0.016)
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Outside'), 'reveal focus: focus outside is kept')

    // Focus inside goes back to the trigger when the caller asks.
    app.open = true
    h.settle()
    h.click(core.ACCESS_ROLE_BUTTON, 'Pin')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Pin'), 'reveal focus: a click focuses Pin')
    app.open = false
    h.advance(0.016)
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Tools'), 'reveal focus: back to the trigger')

    // Without a trigger, focus inside is cleared.
    app.open = true
    h.settle()
    h.click(core.ACCESS_ROLE_BUTTON, 'Pin')
    app.restore = false
    app.open = false
    h.advance(0.016)
    tk.check(!h.focused()[0], 'reveal focus: without a trigger, focus inside is cleared')
}

fn a_reveal_without_motion_closes_at_once() {
    var app = tools_t{}
    var h = tools(&app, false, false)
    tk.check(app.has_shown && app.shown == 1.0, 'reveal no motion: shown')
    app.open = false
    h.frame()
    tk.check(!app.has_shown, 'reveal no motion: closes at once')
    tk.check(!h.find(core.ACCESS_ROLE_BUTTON, 'Pin')[0], 'reveal no motion: gone')
}

fn main() {
    escape_from_a_select_list_entered_with_the_arrows_returns_to_the_select()
    a_dialog_returns_focus_to_its_trigger_however_it_closes()
    a_dialog_whose_trigger_is_gone_leaves_focus_alone()
    an_alert_dialog_and_a_drawer_return_focus_to_their_triggers()
    a_reveal_closes_inert_while_drawn_and_resumes_from_its_progress()
    a_reveal_restores_focus_inside_and_preserves_it_outside()
    a_reveal_without_motion_closes_at_once()
    tk.report('focus_return')
}
