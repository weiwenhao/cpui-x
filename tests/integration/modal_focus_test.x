import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/modal_focus.rs: modal focus and accessibility in nested layouts.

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

// ---- Alert ----

type alert_t:core.app_t = struct {
    int confirmed
    int dismissed
}

pub fn alert_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.button('Open alert').clicked() {
        ui.open_dialog('alert')
    }
    if ui.alert_dialog('alert', 'Question').cancel('Cancel').confirm('Confirm').confirmed() { self.confirmed += 1 }
    if ui.dialog_dismissed('alert') { self.dismissed += 1 }
}

fn presses_on_an_alert_dialogs_blank_space_keep_its_button_focused() {
    var app = alert_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Open alert')
    h.frame()
    // The default button, then the other one chosen with Tab.
    var k = 0
    for k < 2 {
        var button = 'Confirm'
        if k == 1 {
            button = 'Cancel'
            h.key(core.KEY_TAB)
        }
        var chosen = h.get(core.ACCESS_ROLE_BUTTON, button).id
        var panel = h.only(core.ACCESS_ROLE_DIALOG).rect()
        // On the backdrop, then on the panel's padding.
        h.click_at(2.0, 2.0)
        tk.check(focused_id(&h) == chosen, tk.cat(button, ': a press on the backdrop keeps it'))
        h.click_at(panel.x + 2.0, panel.y + 2.0)
        tk.check(focused_id(&h) == chosen, tk.cat(button, ': a press on the padding keeps it'))
        k += 1
    }
    h.key(core.KEY_ENTER)
    h.frame()
    tk.check(h.all(core.ACCESS_ROLE_DIALOG).len() == 0, 'alert blank: closed')
    tk.check(app.confirmed == 0 && app.dismissed == 1, 'alert blank: Enter chose Cancel')
    // Confirming is the app's answer, not a dismissal.
    h.click(core.ACCESS_ROLE_BUTTON, 'Open alert')
    h.frame()
    h.key(core.KEY_ENTER)
    tk.check(app.confirmed == 1 && app.dismissed == 1, 'alert blank: confirming is not a dismissal')
}

// ---- A dialog inside an accordion or a table ----

type in_accordion_t:core.app_t = struct {
    int unused
}

pub fn in_accordion_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.accordion().children(fn(ptr<core.ui_accordion_ui_t> a) {
        a.item('Section').children(fn(ptr<core.ui_core_t> ui) {
            if ui.button('Open').clicked() {
                ui.open_dialog('d')
            }
            ui.dialog('d').title('Dlg').children(fn(ptr<core.ui_core_t> ui) {
                ui.button('Inside').show()
            })
        })
    })
}

// Whether the dialog and the button inside it are described.
fn dialog_described(ptr<tk.harness_t> h):bool {
    return h.all(core.ACCESS_ROLE_DIALOG).len() > 0 && h.find(core.ACCESS_ROLE_BUTTON, 'Inside')[0]
}

type in_table_t:core.app_t = struct {
    vec<core.table_column_t> columns
}

pub fn in_table_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.table(self.columns, 1).show(fn(ptr<core.ui_table_row_t> row, int i) {
        row.cell(fn(ptr<core.ui_core_t> ui) {
            if ui.button('Del').clicked() {
                ui.open_dialog('d')
            }
            ui.dialog('d').title('Dlg').children(fn(ptr<core.ui_core_t> ui) {
                ui.button('Inside').show()
            })
        })
    })
}

fn a_dialog_inside_an_accordion_or_a_table_stays_in_the_access_tree() {
    var accordion = in_accordion_t{}
    var h = tk.sized(core.app_runner_app_for(&accordion), 600.0, 400.0)
    h.click(core.ACCESS_ROLE_BUTTON, 'Section')
    h.frame()
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    h.frame()
    tk.check(dialog_described(&h), 'nested dialog: in an accordion')

    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('Name'))
    var table = in_table_t{columns: columns}
    var t = tk.sized(core.app_runner_app_for(&table), 600.0, 400.0)
    t.click(core.ACCESS_ROLE_BUTTON, 'Del')
    t.frame()
    tk.check(dialog_described(&t), 'nested dialog: in a table')
}

// ---- FocusAfter ----

type focus_after_t:core.app_t = struct {
    string name
    bool focus_name
    bool save
}

pub fn focus_after_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(8.0)).children(fn(ptr<core.ui_core_t> ui) {
        var name = ui.text_input(&self.name).placeholder('名字').response()
        if self.focus_name {
            self.focus_name = false
            ui.focus(name)
        }
        if ui.button('Edit').clicked() {
            ui.open_dialog('d')
        }
        self.save = false
        ui.dialog('d').title('Dlg').children(fn(ptr<core.ui_core_t> ui) {
            self.save = ui.button('Save').clicked()
            if self.save {
                ui.close_dialog('d')
            }
        })
        if self.save {
            self.focus_name = true
        }
    })
}

fn focus_requested_right_after_closing_a_dialog() {
    var app = focus_after_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 600.0, 400.0)
    h.click(core.ACCESS_ROLE_BUTTON, 'Edit')
    h.frame()
    h.click(core.ACCESS_ROLE_BUTTON, 'Save')
    h.frame()
    h.frame()
    tk.check(focused_id(&h) == h.only(core.ACCESS_ROLE_TEXT_INPUT).id, 'focus after close: ui.focus after close was kept')
}

// ---- AutofocusBehind ----

type autofocus_behind_t:core.app_t = struct {
    bool show_input
    string text
}

pub fn autofocus_behind_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.show_input {
        ui.text_input(&self.text).autofocus().show()
    }
    if ui.button('Open').clicked() {
        ui.open_dialog('modal')
    }
    ui.dialog('modal').title('Modal').children(fn(ptr<core.ui_core_t> ui) {
        ui.button('Inside').show()
    })
}

fn a_background_autofocus_request_waits_for_the_modal_to_close() {
    var app = autofocus_behind_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 600.0, 400.0)
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    app.show_input = true
    h.frame()
    h.type_text('blocked')
    tk.check(app.text == '', 'autofocus behind: the modal keeps the keyboard')
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(focused_id(&h) == h.only(core.ACCESS_ROLE_TEXT_INPUT).id, 'autofocus behind: focused once the modal closes')
}

// ---- Entry ----

type entry_t:core.app_t = struct {
    bool disabled
    bool outside
    bool has_explicit
    bool explicit
    bool has_viewport
    r.rect_t viewport
    bool keep_open
    bool reopen
}

pub fn entry_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var trigger = ui.button('Open').response()
    if trigger.clicked || self.keep_open {
        ui.open_dialog('entry')
    }
    if self.reopen {
        self.reopen = false
        ui.close_dialog('entry')
        ui.open_dialog('entry')
    }
    ui.dialog('entry').title('Entry').children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has_view, r.rect_t view) {
        var next = ui.button('Continue').response()
        var area = ui.scroll().h_px(70.0).w_fill().children_with_response(fn(ptr<core.ui_core_t> ui) {
            ui.column().h_px(220.0).children(fn(ptr<core.ui_core_t> ui) {
            })
            var back = ui.button('Back').disabled(self.disabled).response()
            if self.outside {
                ui.focus_on_open(trigger)
            } else {
                ui.focus_on_open(back)
            }
        })
        if trigger.clicked {
            ui.set_scroll_offset(area.id, 0.0)
        }
        var viewport = ui.scroll_viewport(area.id)
        self.has_viewport = viewport[0]
        self.viewport = viewport[1]
        if self.has_explicit {
            self.has_explicit = false
            var disabled = ui.button('Disabled').disabled(true).response()
            if self.explicit {
                ui.focus(next)
            } else {
                ui.focus(disabled)
            }
        }
    })
}

fn rect_eq(r.rect_t a, r.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn a_dialog_nominates_focus_once_per_opening() {
    var app = entry_t{has_explicit: true, explicit: false}
    var h = tk.sized(core.app_runner_app_for(&app), 480.0, 220.0)
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Back'), 'entry: the nominee takes focus')
    app.keep_open = true
    var back = h.get(core.ACCESS_ROLE_BUTTON, 'Back').rect()
    tk.check(app.has_viewport && rect_eq(back.intersect(app.viewport), back), 'entry: entry target visible')
    h.key(core.KEY_TAB)
    h.frame()
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Continue'), 'entry: tab moves on')
    app.keep_open = false
    app.reopen = true
    h.frame()
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Back'), 'entry: reopening nominates again')
    h.key(core.KEY_ESCAPE)
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Open'), 'entry: escape back to the trigger')

    app.has_explicit = true
    app.explicit = true
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    tk.check(is_focused(&h, core.ACCESS_ROLE_BUTTON, 'Continue'), 'entry: an explicit focus wins')
    h.key(core.KEY_ESCAPE)

    var k = 0
    for k < 2 {
        var outside = k == 1
        app.outside = outside
        app.disabled = !outside
        h.click(core.ACCESS_ROLE_BUTTON, 'Open')
        tk.check(!h.focused()[0], tk.cat('entry: an unavailable nominee is ignored, case ', tk.itoa(k)))
        if !outside {
            app.disabled = false
            h.frame()
            tk.check(!h.focused()[0], 'entry: no retry after enabling')
        }
        h.key(core.KEY_ESCAPE)
        k += 1
    }
}

fn main() {
    presses_on_an_alert_dialogs_blank_space_keep_its_button_focused()
    a_dialog_inside_an_accordion_or_a_table_stays_in_the_access_tree()
    focus_requested_right_after_closing_a_dialog()
    a_background_autofocus_request_waits_for_the_modal_to_close()
    a_dialog_nominates_focus_once_per_opening()
    tk.report('modal_focus')
}
