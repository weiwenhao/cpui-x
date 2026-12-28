import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/focus.rs: keyboard focus and shortcuts.

fn absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

fn join(vec<string> items):string {
    var out = ''
    var i = 0
    for i < items.len() {
        if i > 0 { out = tk.cat(out, ',') }
        out = tk.cat(out, items[i])
        i += 1
    }
    return out
}

fn focused_name(ptr<tk.harness_t> h):string {
    var f = h.focused()
    if !f[0] { return '<none>' }
    return f[1].name()
}

fn focused_id(ptr<tk.harness_t> h):u64 {
    var f = h.focused()
    if !f[0] { return 0 }
    return f[1].id
}

// ---- Form ----

type form_t:core.app_t = struct {
    string name
    int clicks
    bool agree
    f64 volume
    int tab
    int fruit
    bool dialog
    int dialog_clicks
    int saved
    vec<core.ui_tab_t> tabs
    vec<core.select_option_t> fruits
}

fn form_new():form_t {
    var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    tabs.push(core.ui_tab(0, '一'))
    tabs.push(core.ui_tab(1, '二'))
    tabs.push(core.ui_tab(2, '三'))
    var fruits = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    fruits.push(core.select_option(0, '苹果'))
    fruits.push(core.select_option(1, '香蕉'))
    fruits.push(core.select_option(2, '橙子'))
    return form_t{tabs: tabs, fruits: fruits}
}

pub fn form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.shortcut_pressed(tk.command(115), tk.is_apple()) {
        self.saved += 1
    }
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(300.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.name).placeholder('名字').show()
        if ui.button('提交').clicked() { self.clicks += 1 }
        ui.checkbox_mut(&self.agree, '同意').show()
        ui.slider_mut(&self.volume, 0.0, 10.0, false).step(1.0).show()
        ui.tabs(&self.tab, self.tabs).show()
        ui.select_box(&self.fruit, self.fruits).show()
        if self.dialog {
            ui.open_dialog('dialog')
        }
        ui.dialog('dialog').title('对话框').children(fn(ptr<core.ui_core_t> ui) {
            if ui.button('甲').clicked() { self.dialog_clicks += 1 }
            if ui.button('乙').clicked() { self.dialog_clicks += 1 }
        })
        self.dialog = ui.is_dialog_open('dialog')
    })
}

fn form(ptr<form_t> app):tk.harness_t {
    var h = tk.sized(core.app_runner_app_for(app), 400.0, 400.0)
    h.frame()
    return h
}

// Sends `keys` in one frame, then draws an idle one.
fn send_keys(ptr<tk.harness_t> h, vec<int> keys) {
    var i = 0
    for i < keys.len() {
        h.input().push_key(keys[i])
        i += 1
    }
    h.frame()
    h.frame()
}

fn one(int key):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    v.push(key)
    return v
}

fn three(int key):vec<int> {
    var v = one(key)
    v.push(key)
    v.push(key)
    return v
}

fn tab(ptr<tk.harness_t> h, int n, bool back) {
    h.hold_shift(back)
    var i = 0
    for i < n {
        send_keys(h, one(core.KEY_TAB))
        i += 1
    }
    h.hold_shift(false)
}

fn tab_moves_focus_in_order_and_space_activates() {
    var app = form_new()
    var h = form(&app)
    tab(&h, 2, false)
    send_keys(&h, one(core.KEY_SPACE))
    tk.check(app.clicks == 1, 'tab order: the second tab reaches the button')
    tab(&h, 1, false)
    send_keys(&h, one(core.KEY_SPACE))
    tk.check(app.agree, 'tab order: space checks the checkbox')
    tab(&h, 1, true)
    send_keys(&h, one(core.KEY_ENTER))
    tk.check(app.clicks == 2, 'tab order: shift tab back, enter clicks')
    tk.check(app.name == '', 'tab order: the space did not land in the input')
}

fn tabbing_into_an_input_selects_its_text() {
    var app = form_new()
    app.name = '旧名字'
    var h = form(&app)
    tab(&h, 1, false)
    h.type_text('新')
    tk.check(app.name == '新', 'tab select: typing replaces the selected text')
}

fn arrows_adjust_the_focused_slider_tabs_and_select() {
    var app = form_new()
    var h = form(&app)
    tab(&h, 4, false)
    send_keys(&h, three(core.KEY_RIGHT))
    tk.check(app.volume == 3.0, 'arrows: slider steps')
    send_keys(&h, one(core.KEY_END))
    tk.check(app.volume == 10.0, 'arrows: end of the slider')
    tab(&h, 1, false)
    send_keys(&h, three(core.KEY_RIGHT))
    tk.check(app.tab == 2, 'arrows: tabs stop at the last one')
    tab(&h, 1, false)
    send_keys(&h, one(core.KEY_DOWN))
    tk.check(app.fruit == 1, 'arrows: select down')
    var up = one(core.KEY_UP)
    up.push(core.KEY_UP)
    send_keys(&h, up)
    tk.check(app.fruit == 0, 'arrows: select up')
}

fn dialogs_keep_focus_inside() {
    var app = form_new()
    app.dialog = true
    var h = form(&app)
    var i = 0
    for i < 5 {
        tab(&h, 1, false)
        send_keys(&h, one(core.KEY_SPACE))
        i += 1
    }
    tk.check(app.dialog_clicks == 5 && app.clicks == 0 && !app.agree, 'dialog focus: tab stays in the dialog')
}

fn shortcuts_are_reported_to_the_ui() {
    var app = form_new()
    var h = form(&app)
    h.shortcut(tk.command(83))
    h.frame()
    tk.check(app.saved == 1, 'shortcut: command S')
    h.shortcut(tk.command(115).shift())
    tk.check(app.saved == 1, 'shortcut: with Shift held it is a different shortcut')
}

// ---- Editor ----

type editor_t:core.app_t = struct {
    string query
    string typed
    bool holds
    bool focus
    bool copied
}

pub fn editor_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var input = ui.text_input(&self.query).response()
    if self.focus {
        self.focus = false
        ui.focus(input)
    }
    // Before the menu, and every frame, as an app that has the keyboard does.
    if self.holds {
        ui.clear_focus()
        self.typed = tk.cat(self.typed, ui.input().text)
    }
    var more = ui.button('More').response()
    ui.dropdown_menu(more).children(fn(ptr<core.ui_core_t> ui) {
        if ui.menu_item('Copy').clicked() { self.copied = true }
    })
    if ui.button('Settings').clicked() {
        ui.open_dialog('settings')
    }
    ui.dialog('settings').title('Settings').children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('Done').clicked() {
            ui.close_dialog('settings')
        }
    })
}

fn clear_focus_takes_the_keyboard_from_widgets_but_not_from_an_open_menu() {
    var app = editor_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    app.focus = true
    tk.check(h.frame().ime, 'clear focus: the input takes the keyboard')
    app.holds = true
    tk.check(!h.frame().ime, 'clear focus: the input method closes at once')
    h.type_text('a')
    tk.check(app.query == '' && app.typed == 'a', 'clear focus: the app reads the text')

    h.click(core.ACCESS_ROLE_BUTTON, 'More')
    h.key(core.KEY_DOWN)
    h.key(core.KEY_ENTER)
    tk.check(app.copied, 'clear focus: the menu is still used from the keyboard')

    // A request that waits for the dialog to close is dropped with the focus.
    app.holds = false
    h.click(core.ACCESS_ROLE_BUTTON, 'Settings')
    app.holds = true
    app.focus = true
    h.frame()
    app.holds = false
    h.click(core.ACCESS_ROLE_BUTTON, 'Done')
    tk.check(!h.frame().ime, 'clear focus: the waiting request is dropped')

    app.focus = true
    tk.check(h.frame().ime, 'clear focus: the input can take the focus again')
}

// ---- Bar ----

type bar_t:core.app_t = struct {
    vec<string> focused
}

pub fn bar_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.focused = vec<string>.alloc(&ac.heap, '', 0)
    if ui.button('Close').tab_stop(false).response().focused { self.focused.push('Close') }
    if ui.button('Save').tab_stop(true).response().focused { self.focused.push('Save') }
    if ui.button('Open').tab_stop(true).response().focused { self.focused.push('Open') }
}

fn bar_tab(ptr<tk.harness_t> h, ptr<bar_t> app, bool back):string {
    h.hold_shift(back)
    h.key(core.KEY_TAB)
    h.hold_shift(false)
    h.frame()
    return join(app.focused)
}

fn tab_passes_over_a_widget_that_is_no_tab_stop() {
    var app = bar_t{focused: vec<string>.alloc(&ac.heap, '', 0)}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(bar_tab(&h, &app, false) == 'Save', 'no tab stop: tab skips it')
    tk.check(bar_tab(&h, &app, true) == 'Open', 'no tab stop: back past it, round to the end')
    h.click(core.ACCESS_ROLE_BUTTON, 'Close')
    tk.check(join(app.focused) == 'Close', 'no tab stop: a press still focuses it')
    tk.check(bar_tab(&h, &app, false) == 'Save', 'no tab stop: and Tab goes on to its neighbor')
}

// ---- Corner ----

type corner_t:core.app_t = struct {
    bool has_target
    core.ui_core_response_t target
    bool ask
}

pub fn corner_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.ask && self.has_target {
        self.ask = false
        ui.focus(self.target)
    }
    ui.container(core.style_row().w_fill().justify_end()).children(fn(ptr<core.ui_core_t> ui) {
        var button = ui.canvas(core.sizing_fixed(46.0), core.sizing_fixed(32.0)).focusable().paint(fn(ptr<core.painter_t> p) {
            var size = p.size()
            p.rect(r.rect_t{x: 0.0, y: 0.0, w: size[0], h: size[1]}, p.theme().muted)
        })
        self.target = button
        self.has_target = true
    })
}

fn image_at(ptr<tk.harness_t> h, u32 x, u32 y):u32 {
    var image = h.snapshot()
    return image.pixels[(y * image.width + x) as int]
}

fn a_focus_ring_the_window_edge_would_cut_goes_inside() {
    var k = 0
    for k < 2 {
        var programmatic = k == 1
        var app = corner_t{}
        var h = tk.sized(core.app_runner_app_for(&app), 200.0, 100.0)
        var rect = app.target.last_rect
        var x = (rect.x + rect.w - 1.0) as u32
        var y = (rect.y + rect.h / 2.0) as u32
        var before = image_at(&h, x, y)
        if programmatic {
            app.ask = true
            h.input().push_key(core.KEY_RIGHT)
            h.frame()
        } else {
            h.key(core.KEY_TAB)
        }
        if programmatic {
            tk.check(image_at(&h, x, y) != before, 'window edge ring: programmatic focus draws inside')
        } else {
            tk.check(image_at(&h, x, y) != before, 'window edge ring: tab focus draws inside')
        }
        k += 1
    }
}

// ---- Strip ----

type strip_t:core.app_t = struct {
    f32 pad
    r.rect_t button
}

pub fn strip_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.scroll().w_px(120.0).h_px(32.0 + 2.0 * self.pad).p(self.pad).children(fn(ptr<core.ui_core_t> ui) {
            var button = ui.canvas(core.sizing_fixed(46.0), core.sizing_fixed(32.0)).focusable().paint(fn(ptr<core.painter_t> p) {
                var size = p.size()
                p.rect(r.rect_t{x: 0.0, y: 0.0, w: size[0], h: size[1]}, p.theme().muted)
            })
            self.button = button.last_rect
        })
    })
}

fn strip_at(ptr<tk.harness_t> h, ptr<strip_t> app):u32 {
    var x = (app.button.x + app.button.w / 2.0) as u32
    var y = app.button.y as u32
    return image_at(h, x, y)
}

// Whether focusing the button changes the first row of its fill, where an inside ring draws.
fn ring_inside(f32 pad):bool {
    var app = strip_t{pad: pad}
    var h = tk.sized(core.app_runner_app_for(&app), 200.0, 100.0)
    var before = strip_at(&h, &app)
    h.key(core.KEY_TAB)
    return strip_at(&h, &app) != before
}

fn a_focus_ring_a_scroll_area_would_cut_goes_inside() {
    tk.check(ring_inside(0.0), 'scroll area ring: the area\'s edge would cut it')
    tk.check(!ring_inside(4.0), 'scroll area ring: room around the button keeps it outside')
}

// ---- Told ----

// A field and a button as one widget of the app's own, returning the button's response.
fn search(ptr<core.ui_core_t> ui, ptr<string> query, ptr<vec<string>> lost):core.ui_core_response_t {
    ui.text_input(query).show()
    var go_button = ui.button('搜索').response()
    if go_button.focused || go_button.lost_focus {
        (*lost).push('search')
    }
    return go_button
}

type told_t:core.app_t = struct {
    string name
    int fruit
    f64 low
    f64 high
    string query
    vec<string> lost
    vec<string> released
    vec<core.select_option_t> fruits
}

fn told_new():told_t {
    var fruits = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    fruits.push(core.select_option(0, '苹果'))
    fruits.push(core.select_option(1, '香蕉'))
    return told_t{fruits: fruits, lost: vec<string>.alloc(&ac.heap, '', 0), released: vec<string>.alloc(&ac.heap, '', 0)}
}

fn told_t.note(*self, string widget, core.ui_core_response_t response) {
    if response.lost_focus { self.lost.push(widget) }
    if response.released { self.released.push(widget) }
}

pub fn told_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var name = ui.text_input(&self.name).response()
    var fruit = ui.combobox(&self.fruit, self.fruits).response()
    var volume = ui.range_slider(&self.low, &self.high, 0.0, 10.0, false).aria_label('音量').response()
    search(ui, &self.query, &self.lost)
    self.note('name', name)
    self.note('fruit', fruit)
    self.note('volume', volume)
}

fn widgets_are_told_when_the_keyboard_leaves_and_when_a_press_ends() {
    var app = told_new()
    var h = tk.window(core.app_runner_app_for(&app))
    // Into the name, then through its edit menu and out of it again.
    h.key(core.KEY_TAB)
    var at = h.all(core.ACCESS_ROLE_TEXT_INPUT)[0].center()
    h.secondary_click_at(at[0], at[1])
    h.key(core.KEY_DOWN)
    h.key(core.KEY_ESCAPE)
    h.frame()
    tk.check(app.lost.len() == 0, 'told: the menu is the name\'s own')
    // On to the combobox, down its list and choosing there, then on.
    var keys = vec<int>.alloc(&ac.heap, 0, 0)
    keys.push(core.KEY_TAB)
    keys.push(core.KEY_DOWN)
    keys.push(core.KEY_DOWN)
    keys.push(core.KEY_ENTER)
    keys.push(core.KEY_TAB)
    var i = 0
    for i < keys.len() {
        h.key(keys[i])
        h.frame()
        i += 1
    }
    tk.check(join(app.lost) == 'name,fruit', tk.cat('told: once each, on leaving: ', join(app.lost)))
    // From one thumb to the other is not leaving.
    h.key(core.KEY_TAB)
    h.frame()
    tk.check(join(app.lost) == 'name,fruit', tk.cat('told: thumb to thumb: ', join(app.lost)))
    // Typing in the app's own widget says nothing of the button beside the field.
    h.key(core.KEY_TAB)
    h.type_text('a')
    tk.check(app.query == 'a', 'told: the app\'s widget takes text')
    tk.check(join(app.lost) == 'name,fruit,volume', tk.cat('told: leaving the slider: ', join(app.lost)))
    // Dragged and let go far from the slider.
    var slider = h.get(core.ACCESS_ROLE_GROUP, '音量').center()
    h.press_at(slider[0], slider[1])
    h.move_to(390.0, 290.0)
    tk.check(app.released.len() == 0, 'told: still held')
    h.release()
    h.frame()
    tk.check(join(app.released) == 'volume', tk.cat('told: released: ', join(app.released)))
}

// ---- Deep ----

type deep_t:core.app_t = struct {
    int which
    core.time_t at
    int fruit
    core.tree_option_t row
    bool opened
    bool ask
    f32 scrolled
    bool has_asked
    core.ui_core_response_t asked
    vec<core.select_option_t> options
}

pub fn deep_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if !self.opened {
        self.opened = true
        ui.open_dialog('d')
    }
    ui.dialog('d').title('Deep').children(fn(ptr<core.ui_core_t> ui) {
        var area = ui.scroll().h_px(100.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
            ui.column().h_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
            })
            if self.which == 0 {
                self.asked = ui.time_input(&self.at).response()
            } else if self.which == 1 {
                self.asked = ui.combobox(&self.fruit, self.options).response()
            } else if self.which == 2 {
                ui.radio(&self.fruit, 0, 'Apple').show()
                self.asked = ui.radio(&self.fruit, 1, 'Pear').response()
            } else {
                ui.tree_view(&self.row).children(fn(ptr<core.tree_ui_t> tree) {
                    tree.item(0, 'one').show()
                    self.asked = tree.item(1, 'two').show()
                })
            }
        })
        self.has_asked = true
        self.scrolled = ui.scroll_offset(area.id)
        if self.ask {
            self.ask = false
            ui.focus(self.asked)
        }
    })
}

fn focus_asked_of_a_widget_reaches_its_part_or_item_and_scrolls_to_it() {
    var which = 0
    for which < 4 {
        var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
        options.push(core.select_option(0, 'Apple'))
        options.push(core.select_option(1, 'Pear'))
        var app = deep_t{which: which, options: options}
        var h = tk.window(core.app_runner_app_for(&app))
        app.ask = true
        var i = 0
        for i < 3 {
            h.frame()
            i += 1
        }
        tk.check(app.has_asked && app.asked.focused, tk.cat('focus asked: focused, widget ', tk.itoa(which)))
        // The 100 pixel area reaches past the 200 above the widget.
        tk.check(app.scrolled > 120.0, tk.cat('focus asked: scrolled to it, widget ', tk.itoa(which)))
        which += 1
    }
}

// ---- Page: Tab reveals widgets in scroll areas ----

type page_t:core.app_t = struct {
    bool nested
    bool clicked
    bool has_offset
    f32 offset
}

fn page_t.end(*self, ptr<core.ui_core_t> ui) {
    ui.button('Disabled').disabled(true).show()
    ui.button('Not a Tab stop').tab_stop(false).show()
    ui.column().w_fill().h_px(24.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().h_px(48.0).children(fn(ptr<core.ui_core_t> ui) {
        })
        ui.button('Permanently clipped').show()
    })
    if ui.button('B').clicked() { self.clicked = true }
    ui.column().h_px(180.0).children(fn(ptr<core.ui_core_t> ui) {
    })
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().fill().children(fn(ptr<core.ui_core_t> ui) {
        var area = ui.scroll().w_fill().h_px(150.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
            ui.button('A').show()
            ui.column().h_px(220.0).children(fn(ptr<core.ui_core_t> ui) {
            })
            if self.nested {
                ui.scroll().w_fill().h_px(80.0).children(fn(ptr<core.ui_core_t> ui) {
                    self.end(ui)
                })
            } else {
                self.end(ui)
            }
        })
        if self.has_offset {
            ui.set_scroll_offset(area.id, self.offset)
        }
        ui.button('Outside').show()
    })
}

fn tab_reveals_widgets_in_vertical_scroll_areas_without_reaching_hidden_stops() {
    var k = 0
    for k < 3 {
        var nested = k == 0
        var scale = 1.0 as f32
        if nested { scale = 1.25 }
        var has_requested = k > 0
        var requested_y = 290.0 as f32
        if k == 2 { requested_y = 42.0 }
        var app = page_t{nested: nested}
        var h = tk.harness_with(tk.setup_new().size(400.0, 350.0).scale(scale), core.app_runner_app_for(&app))
        h.key(core.KEY_TAB)
        var before = h.get(core.ACCESS_ROLE_BUTTON, 'B').rect()
        var label = tk.cat('tab reveals, case ', tk.itoa(k))
        tk.check(before.y >= 150.0, tk.cat(label, ': B starts below the viewport'))
        tk.check(focused_name(&h) == 'A', tk.cat(label, ': tab focuses A'))
        app.has_offset = has_requested
        app.offset = before.y - requested_y
        h.key(core.KEY_TAB)
        var b = h.focused()
        tk.check(b[0] && b[1].name() == 'B', tk.cat(label, ': tab reaches B'))
        var br = b[1].rect()
        tk.check(br.y >= 0.0 && br.y + br.h <= 150.0, tk.cat(label, ': B is revealed'))
        if has_requested && requested_y == 42.0 {
            tk.check(br.y == 42.0, tk.cat(label, ': the app\'s offset already reveals B'))
        }
        if nested {
            // The center must be reachable through both clips, not just inside the outer bounds.
            h.click(core.ACCESS_ROLE_BUTTON, 'B')
            tk.check(app.clicked, tk.cat(label, ': B takes a click'))
            var a_rect = h.get(core.ACCESS_ROLE_BUTTON, 'A').rect()
            tk.check(a_rect.y + a_rect.h <= 0.0, tk.cat(label, ': A scrolled away'))
            h.hold_shift(true)
            h.key(core.KEY_TAB)
            var a = h.focused()
            tk.check(a[0] && a[1].name() == 'A', tk.cat(label, ': shift tab back to A'))
            var ar = a[1].rect()
            tk.check(ar.y >= 0.0 && ar.y + ar.h <= 150.0, tk.cat(label, ': A is revealed'))
            h.hold_shift(false)
        }
        k += 1
    }
}

// ---- Clipped chart ----

type chart_page_t:core.app_t = struct {
    bool clicked
}

pub fn chart_page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().w_fill().h_px(150.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('A').show()
        ui.column().h_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        })
        ui.column().w_fill().h_px(24.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
            ui.container(core.style_column().offset(0.0, -300.0)).children(fn(ptr<core.ui_core_t> ui) {
                var chart = ui.canvas(core.sizing_fixed(80.0), core.sizing_fixed(320.0)).focusable().aria_label('Chart').paint(fn(ptr<core.painter_t> p) {
                })
                if chart.clicked { self.clicked = true }
            })
        })
    })
    ui.button('Outside').show()
}

fn tab_reveals_the_part_of_a_widget_that_survives_an_inner_clip() {
    var app = chart_page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    tk.check(focused_name(&h) == 'A', 'inner clip: tab focuses A')
    h.key(core.KEY_TAB)
    var chart = h.focused()
    tk.check(chart[0] && chart[1].name() == 'Chart', 'inner clip: tab reaches the chart')
    // Only the bottom 20 pixels of the chart are inside the inner clip.
    var cr = chart[1].rect()
    var bottom = cr.y + cr.h
    tk.check(bottom >= 20.0 && bottom <= 150.0, 'inner clip: its visible part is revealed')
    h.click_at(10.0, bottom - 10.0)
    tk.check(app.clicked, 'inner clip: the visible part takes a click')
}

// ---- Switch track ----

type track_page_t:core.app_t = struct {
    bool on
}

pub fn track_page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().w_px(125.0).h_px(40.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().h_px(110.0).children(fn(ptr<core.ui_core_t> ui) {
        })
        ui.switch_mut(&self.on, '').min_w(72.0).min_h(100.0).aria_label('Sync').show()
        ui.column().h_px(160.0).children(fn(ptr<core.ui_core_t> ui) {
        })
    })
    ui.button('Next').show()
}

fn tab_reveals_the_switch_track_rather_than_its_padding() {
    var app = track_page_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 180.0, 160.0)
    var sw = h.get(core.ACCESS_ROLE_SWITCH, 'Sync')
    tk.check(sw.rect().y >= 40.0, 'switch track: starts below the viewport')
    h.key(core.KEY_TAB)
    var focused = h.focused()
    tk.check(focused[0] && focused[1].id == sw.id, 'switch track: tab focuses it')
    var c = focused[1].center()
    tk.check(c[1] >= 10.0 && c[1] <= 30.0, tk.cat('switch track: track center in the 40 px viewport at ', tk.itoa(c[1] as int)))
    var image = h.snapshot()
    tk.check(image.pixels[((c[1] as u32) * image.width + (c[0] as u32)) as int] != image.pixels[0], 'switch track: the track is drawn there')
    h.key(core.KEY_TAB)
    tk.check(focused_name(&h) == 'Next', 'switch track: tab goes on')
}

// ---- Month ----

type month_t:core.app_t = struct {
    core.date_t date
    r.rect_t rect
    bool pressed
}

pub fn month_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var calendar = ui.calendar(&self.date).response()
    self.rect = calendar.last_rect
    if calendar.secondary_clicked { self.pressed = true }
}

fn a_secondary_press_on_a_part_is_one_on_the_widget() {
    var app = month_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var c = tk.rect_center(app.rect)
    h.secondary_click_at(c[0], c[1])
    tk.check(app.pressed, 'secondary on a part: the calendar is told')
}

// ---- Disabled focus requests ----

const REQUEST_NONE = 0
const REQUEST_PREVIOUS = 1
const REQUEST_CURRENT = 2
const REQUEST_BOTH = 3

type requests_page_t:core.app_t = struct {
    bool disabled
    int ask
    bool has_targets
    core.ui_core_response_t first
    core.ui_core_response_t target
}

pub fn requests_page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var ask = self.ask
    self.ask = REQUEST_NONE
    if self.has_targets {
        if ask == REQUEST_PREVIOUS {
            ui.focus(self.target)
        } else if ask == REQUEST_BOTH {
            ui.focus(self.first)
            ui.focus(self.target)
        }
    }
    var first = ui.button('A').response()
    var target = ui.button('D').disabled(self.disabled).response()
    if ask == REQUEST_CURRENT {
        ui.focus(target)
    }
    self.first = first
    self.target = target
    self.has_targets = true
}

fn a_disabled_focus_request_neither_steals_focus_nor_waits_for_enable() {
    var app = requests_page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    tk.check(focused_name(&h) == 'A', 'disabled request: tab focuses A')
    var k = 0
    for k < 2 {
        var ask = REQUEST_PREVIOUS
        if k == 1 { ask = REQUEST_CURRENT }
        app.disabled = true
        app.ask = ask
        h.frame()
        tk.check(focused_name(&h) == 'A', tk.cat('disabled request: not taken, request ', tk.itoa(ask)))
        app.disabled = false
        h.frame()
        tk.check(focused_name(&h) == 'A', tk.cat('disabled request: not kept for enable, request ', tk.itoa(ask)))
        k += 1
    }
    app.ask = REQUEST_CURRENT
    h.frame()
    tk.check(focused_name(&h) == 'D', 'disabled request: enabled, it takes focus')
    // Both requests precede declaration: dropping D must not also discard the queued A.
    app.disabled = true
    app.ask = REQUEST_BOTH
    h.frame()
    tk.check(focused_name(&h) == 'A', 'disabled request: the queued A survives')
}

// ---- Unavailable button ----

type stop_page_t:core.app_t = struct {
    bool disabled
    bool below_fold
    bool skip_disabled
    core.ui_core_response_t stop
    int clicks
}

pub fn stop_page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Before').show()
    ui.button('Ordinary').disabled(true).show()
    ui.button('Skip').disabled(true).focusable_when_disabled(true).tab_stop(false).show()
    var area = ui.scroll().w_fill().h_px(96.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        if self.below_fold {
            ui.column().h_px(180.0).children(fn(ptr<core.ui_core_t> ui) {
            })
        }
        self.stop = ui.button('Stop').disabled(self.disabled).focusable_when_disabled(!self.skip_disabled).tab_stop(!self.below_fold).tooltip('Nothing is playing').response()
    })
    if self.below_fold {
        ui.set_scroll_offset(area.id, 0.0)
    }
    if self.stop.clicked { self.clicks += 1 }
    ui.button('After').show()
}

fn request(ptr<tk.harness_t> h, u64 id, int action):bool {
    return h.ctx().accessibility_action(id, action, core.ACCESS_DATA_NONE, '', 0.0)
}

fn an_unavailable_button_can_keep_focus_but_cannot_be_activated() {
    var app = stop_page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    tk.check(focused_name(&h) == 'Before', 'unavailable: tab focuses Before')
    h.key(core.KEY_TAB)
    tk.check(app.stop.focused, 'unavailable: tab reaches Stop')
    var id = h.get(core.ACCESS_ROLE_BUTTON, 'Stop').id
    // A click accepted by the previous accessibility tree must not activate the now-disabled button.
    tk.check(request(&h, id, core.ACCESS_ACTION_CLICK), 'unavailable: the click is accepted')
    app.disabled = true
    h.frame()
    var stop = h.get(core.ACCESS_ROLE_BUTTON, 'Stop')
    tk.check(app.stop.focused && !app.stop.lost_focus, 'unavailable: keeps focus once disabled')
    tk.check(stop.node.disabled, 'unavailable: reported disabled')
    tk.check(stop.node.has_description && stop.node.description == 'Nothing is playing', 'unavailable: keeps its tooltip text')
    tk.check((stop.node.action_mask & (core.ACCESS_ACTION_FOCUS as u32)) != 0, 'unavailable: can be focused')
    tk.check((stop.node.action_mask & (core.ACCESS_ACTION_CLICK as u32)) == 0, 'unavailable: cannot be clicked')
    tk.check(h.all(core.ACCESS_ROLE_TOOLTIP).len() == 1, 'unavailable: focus shows its tooltip')
    tk.check(!request(&h, id, core.ACCESS_ACTION_CLICK), 'unavailable: a click is refused')
    h.key(core.KEY_ENTER)
    h.key(core.KEY_SPACE)
    tk.check(focused_id(&h) == id, 'unavailable: keys leave the focus there')
    h.key(core.KEY_TAB)
    tk.check(focused_name(&h) == 'After', 'unavailable: tab goes on to After')
    h.hold_shift(true)
    h.key(core.KEY_TAB)
    h.hold_shift(false)
    tk.check(focused_id(&h) == id, 'unavailable: shift tab comes back')
    // The pointer cannot focus or activate the disabled button.
    h.key(core.KEY_TAB)
    h.click(core.ACCESS_ROLE_BUTTON, 'Stop')
    tk.check(focused_id(&h) != id, 'unavailable: the pointer cannot focus it')
    tk.check(app.clicks == 0, 'unavailable: nor activate it')

    // A request accepted from the old tree must not focus a target that just opted out.
    tk.check(request(&h, id, core.ACCESS_ACTION_FOCUS), 'unavailable: focus request accepted')
    app.skip_disabled = true
    h.frame()
    tk.check(focused_id(&h) != id, 'unavailable: an opted-out target is not focused')

    // Assistive focus reveals a target beyond the viewport, even if Tab skips it.
    app.skip_disabled = false
    app.below_fold = true
    h.frame()
    var bottom = h.get(core.ACCESS_ROLE_BUTTON, 'After').rect().y
    tk.check(h.get(core.ACCESS_ROLE_BUTTON, 'Stop').rect().y >= bottom, 'unavailable: below the fold')
    tk.check(request(&h, id, core.ACCESS_ACTION_FOCUS), 'unavailable: assistive focus accepted')
    h.frame()
    var focused = h.focused()
    tk.check(focused[0] && focused[1].id == id, 'unavailable: assistive focus reaches it')
    var rect = focused[1].rect()
    tk.check(rect.y >= bottom - 96.0 && rect.y + rect.h <= bottom, 'unavailable: and reveals it')
    app.disabled = false
    h.frame()
    h.key(core.KEY_ENTER)
    tk.check(app.clicks == 1, 'unavailable: enabled again, enter clicks')
}

fn main() {
    tab_moves_focus_in_order_and_space_activates()
    tabbing_into_an_input_selects_its_text()
    arrows_adjust_the_focused_slider_tabs_and_select()
    dialogs_keep_focus_inside()
    shortcuts_are_reported_to_the_ui()
    clear_focus_takes_the_keyboard_from_widgets_but_not_from_an_open_menu()
    tab_passes_over_a_widget_that_is_no_tab_stop()
    a_focus_ring_the_window_edge_would_cut_goes_inside()
    a_focus_ring_a_scroll_area_would_cut_goes_inside()
    widgets_are_told_when_the_keyboard_leaves_and_when_a_press_ends()
    focus_asked_of_a_widget_reaches_its_part_or_item_and_scrolls_to_it()
    tab_reveals_widgets_in_vertical_scroll_areas_without_reaching_hidden_stops()
    tab_reveals_the_part_of_a_widget_that_survives_an_inner_clip()
    tab_reveals_the_switch_track_rather_than_its_padding()
    a_secondary_press_on_a_part_is_one_on_the_widget()
    a_disabled_focus_request_neither_steals_focus_nor_waits_for_enable()
    an_unavailable_button_can_keep_focus_but_cannot_be_activated()
    tk.report('focus')
}
