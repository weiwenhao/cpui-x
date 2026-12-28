import cpui.core as core
import cpui.render as r
import cpui.icons as icons
import cpui.testkit as tk
import allocator as ac

// tests/integration/variants.rs: an indeterminate checkbox, line tabs, the range slider, sidebar
// items and an unframed input.

// ---- Boxes ----

type boxes_t:core.app_t = struct {
    [bool; 3] items
    int changes
}

// The names of the three items.
fn item_name(int i):string {
    if i == 0 { return 'Item 0' }
    if i == 1 { return 'Item 1' }
    return 'Item 2'
}

pub fn boxes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var count = 0
    var i = 0
    for i < 3 {
        if self.items[i] { count += 1 }
        i += 1
    }
    var all = count == 3
    var some = count > 0 && !all
    if ui.checkbox_mut(&all, 'All').indeterminate(some).changed() {
        self.items[0] = all
        self.items[1] = all
        self.items[2] = all
        self.changes += 1
    }
    i = 0
    for i < 3 {
        ui.checkbox_mut(&self.items[i], item_name(i)).show()
        i += 1
    }
}

// The checkbox's state: 0 off, 1 on, 2 mixed, -1 none.
fn checked(ptr<tk.harness_t> h, string name):int {
    var node = h.get(core.ACCESS_ROLE_CHECK_BOX, name).node
    if node.mixed { return 2 }
    if !node.has_toggled { return -1 }
    if node.toggled { return 1 }
    return 0
}

fn an_indeterminate_checkbox_reports_mixed_and_checks_when_clicked() {
    var app = boxes_t{items: [true, false, false]}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(checked(&h, 'All') == 2, 'boxes: all is mixed')
    h.click(core.ACCESS_ROLE_CHECK_BOX, 'All')
    h.frame()
    tk.check(app.items[0] && app.items[1] && app.items[2] && app.changes == 1, 'boxes: a click checks every item')
    tk.check(checked(&h, 'All') == 1, 'boxes: all is checked')
    h.click(core.ACCESS_ROLE_CHECK_BOX, 'All')
    h.frame()
    tk.check(!app.items[0] && !app.items[1] && !app.items[2], 'boxes: a second click clears every item')
    tk.check(checked(&h, 'All') == 0, 'boxes: all is clear')
    h.click(core.ACCESS_ROLE_CHECK_BOX, 'Item 1')
    h.frame()
    tk.check(checked(&h, 'All') == 2, 'boxes: one item makes all mixed')
}

// ---- Pages ----

type pages_t:core.app_t = struct {
    int page
    bool line
}

pub fn pages_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    tabs.push(core.ui_tab(0, 'One'))
    tabs.push(core.ui_tab(1, 'Two'))
    tabs.push(core.ui_tab(2, 'Three'))
    var t = ui.tabs(&self.page, tabs)
    if self.line { t = t.line() }
    t.show()
}

fn tab_list_height(ptr<tk.harness_t> h):f32 {
    return h.only(core.ACCESS_ROLE_TAB_LIST).rect().h
}

fn tab_middle(ptr<tk.harness_t> h):f32 {
    return h.get(core.ACCESS_ROLE_TAB, 'Two').center()[1]
}

fn switch_pages(ptr<tk.harness_t> h, ptr<pages_t> app) {
    h.click(core.ACCESS_ROLE_TAB, 'Three')
    tk.check(app.page == 2, 'tabs: a click selects the tab')
    h.key(core.KEY_TAB)
    h.key(core.KEY_LEFT)
    tk.check(app.page == 1, 'tabs: left selects the one before')
    var two = h.get(core.ACCESS_ROLE_TAB, 'Two').node
    tk.check(two.has_selected && two.selected, 'tabs: the tab reports selected')
}

fn line_tabs_switch_like_the_default_ones_and_are_as_tall() {
    var plain_app = pages_t{}
    var plain = tk.window(core.app_runner_app_for(&plain_app))
    var line_app = pages_t{line: true}
    var line = tk.window(core.app_runner_app_for(&line_app))
    tk.check(tab_list_height(&line) == tab_list_height(&plain), 'tabs: line tabs are as tall')
    switch_pages(&plain, &plain_app)
    switch_pages(&line, &line_app)
    var d = tab_middle(&line) - tab_middle(&plain)
    if d < 0.0 { d = -d }
    tk.check(d <= 1.0, 'tabs: the labels sit at the same height')
}

// ---- Range ----

type range_t:core.app_t = struct {
    f64 low
    f64 high
    int changes
    bool has_min_height
    f32 min_height
    bool disabled
    int row_clicks
    bool changed
}

pub fn range_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var row = ui.column().w_fill().children_with_response(fn(ptr<core.ui_core_t> ui) {
        var slider = ui.range_slider(&self.low, &self.high, 0.0, 100.0, true).w(core.sizing_fixed(216.0))
        if self.has_min_height { slider = slider.min_h(self.min_height) }
        self.changed = slider.disabled(self.disabled).changed()
    })
    if self.changed { self.changes += 1 }
    if row.clicked { self.row_clicks += 1 }
}

// Each thumb's (value, min, max).
fn thumb_is(core.access_tree_node_t n, f64 value, f64 min, f64 max):bool {
    return n.has_numeric && n.numeric_value == value && n.numeric_min == min && n.numeric_max == max
}

fn drag(ptr<tk.harness_t> h, f32 value, f32 to) {
    var b = h.get(core.ACCESS_ROLE_SLIDER, 'Minimum').rect()
    var y = b.y + b.h / 2.0
    h.press_at(b.x + 8.0 + 2.0 * value, b.y + 2.0)
    h.move_to(b.x + 8.0 + 2.0 * to, y)
    h.release()
}

fn range_is(ptr<range_t> app, f64 low, f64 high):bool {
    return app.low == low && app.high == high
}

fn a_range_slider_moves_the_nearer_thumb_and_keeps_them_in_order() {
    var app = range_t{low: 20.0, high: 80.0, has_min_height: true, min_height: 40.0, disabled: true}
    var h = tk.window(core.app_runner_app_for(&app))
    var thumbs = h.all(core.ACCESS_ROLE_SLIDER)
    tk.check(thumbs.len() == 2 && thumb_is(thumbs[0].node, 20.0, 0.0, 80.0) && thumb_is(thumbs[1].node, 80.0, 20.0, 100.0), 'range: thumbs bound each other')
    var band = h.get(core.ACCESS_ROLE_SLIDER, 'Minimum').rect()
    tk.check(band.h == 40.0 && h.only(core.ACCESS_ROLE_GROUP).rect().h == 40.0, 'range: min height')
    tk.check(thumbs[0].node.disabled && thumbs[1].node.disabled, 'range: both thumbs disabled')
    h.click_at(band.x + 68.0, band.y + 2.0)
    tk.check(range_is(&app, 20.0, 80.0) && app.row_clicks == 1, 'range: a disabled slider leaves the click to the row')
    app.disabled = false
    h.frame()
    drag(&h, 30.0, 40.0)
    tk.check(range_is(&app, 40.0, 80.0), 'range: the nearer thumb moves (low)')
    drag(&h, 70.0, 90.0)
    tk.check(range_is(&app, 40.0, 90.0), 'range: the nearer thumb moves (high)')
    drag(&h, 90.0, 10.0)
    tk.check(range_is(&app, 40.0, 40.0), 'range: the high thumb stops at the low one')
    drag(&h, 45.0, 60.0)
    tk.check(range_is(&app, 40.0, 60.0), 'range: from where they meet, the side moved to')
    drag(&h, 35.0, 30.0)
    tk.check(range_is(&app, 30.0, 60.0), 'range: the low thumb moves down')
    var changes = app.changes
    h.frame()
    tk.check(app.changes == changes, 'range: no change reported when idle')
    tk.check(app.row_clicks == 1, 'range: enabled drags belong to the slider')
}

fn each_thumb_of_a_range_slider_takes_the_keyboard() {
    var app = range_t{low: 20.0, high: 22.0}
    var h = tk.window(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    h.key(core.KEY_RIGHT)
    h.key(core.KEY_RIGHT)
    h.key(core.KEY_RIGHT)
    tk.check(range_is(&app, 22.0, 22.0), 'range keys: stops at the other thumb')
    h.key(core.KEY_HOME)
    tk.check(app.low == 0.0, 'range keys: home')
    h.key(core.KEY_TAB)
    h.key(core.KEY_RIGHT)
    tk.check(range_is(&app, 0.0, 23.0), 'range keys: the high thumb takes the keys after tab')
    h.key(core.KEY_END)
    tk.check(app.high == 100.0, 'range keys: end')
    h.key(core.KEY_HOME)
    tk.check(range_is(&app, 0.0, 0.0), 'range keys: home stops at the low thumb')
}

type priced_t:core.app_t = struct {
    int unused
}

pub fn priced_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var low = 1.0 as f64
    var high = 9.0 as f64
    ui.field('Price').children(fn(ptr<core.ui_core_t> ui) {
        ui.range_slider(&low, &high, 0.0, 10.0, true).show()
    })
}

fn a_range_slider_names_its_thumbs_and_takes_its_own_name_as_a_whole() {
    var app = priced_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var whole = h.get(core.ACCESS_ROLE_GROUP, 'Price').node
    var low = h.get(core.ACCESS_ROLE_SLIDER, 'Minimum').id
    var high = h.get(core.ACCESS_ROLE_SLIDER, 'Maximum').id
    tk.check(whole.children.len() == 2 && whole.children[0] == low && whole.children[1] == high, 'priced: the group holds the two thumbs')
}

// ---- Nav ----

type nav_t:core.app_t = struct {
    int page
    int changes
}

pub fn nav_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(200.0).gap(2.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.sidebar_label('Mail')
        if ui.sidebar_item(&self.page, 0, 'Inbox').icon(core.icon_named(icons.ICON_MAIL)).badge('12').changed() { self.changes += 1 }
        if ui.sidebar_item(&self.page, 1, 'Archive').changed() { self.changes += 1 }
        if ui.sidebar_item(&self.page, 2, 'Spam').disabled(true).changed() { self.changes += 1 }
    })
}

fn current(ptr<tk.harness_t> h, string name):int {
    var node = h.get(core.ACCESS_ROLE_LINK, name).node
    if !node.has_current { return -1 }
    return node.current
}

fn sidebar_items_select_their_value_and_fill_the_width() {
    var app = nav_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var inbox = h.get(core.ACCESS_ROLE_LINK, 'Inbox').node
    tk.check(inbox.has_current && inbox.current == core.ACCESS_ARIA_CURRENT_PAGE, 'nav: the current page')
    tk.check(!inbox.has_selected, 'nav: links are current, not selected')
    tk.check(inbox.has_description && inbox.description == '12', 'nav: the count is the description')
    tk.check(inbox.bounds.w == 200.0, 'nav: the item fills the width')
    h.click(core.ACCESS_ROLE_LINK, 'Archive')
    tk.check(app.page == 1 && app.changes == 1, 'nav: a click selects the item')
    tk.check(current(&h, 'Archive') == core.ACCESS_ARIA_CURRENT_PAGE, 'nav: archive is current')
    tk.check(current(&h, 'Inbox') == -1, 'nav: inbox is no longer current')
    h.click(core.ACCESS_ROLE_LINK, 'Archive')
    tk.check(app.changes == 1, 'nav: clicking the selected item again is not a change')
    h.click(core.ACCESS_ROLE_LINK, 'Spam')
    tk.check(app.page == 1, 'nav: a disabled item cannot be chosen')
    h.key(core.KEY_TAB)
    h.key(core.KEY_ENTER)
    tk.check(app.page == 0 && app.changes == 2, 'nav: tab and enter choose the first item')
}

fn supports(core.access_tree_node_t node, int action):bool {
    return (node.action_mask & (action as u32)) != 0
}

fn sidebar_items_are_links_not_tabs() {
    var app = nav_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(h.all(core.ACCESS_ROLE_TAB).len() == 0, 'nav: no tab outside a tab list')
    var inbox = h.get(core.ACCESS_ROLE_LINK, 'Inbox').node
    tk.check(supports(inbox, core.ACCESS_ACTION_CLICK) && supports(inbox, core.ACCESS_ACTION_FOCUS), 'nav: a link can be clicked and focused')
    tk.check(inbox.children.len() == 0, 'nav: the link speaks for its text')
    tk.check(!supports(h.get(core.ACCESS_ROLE_LINK, 'Spam').node, core.ACCESS_ACTION_CLICK), 'nav: a disabled link cannot be clicked')
}

// ---- Composer ----

type composer_t:core.app_t = struct {
    string message
    r.rect_t input
    bool has_caret
    r.rect_t caret
}

pub fn composer_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(200.0).p(8.0).bordered().children(fn(ptr<core.ui_core_t> ui) {
        var input = ui.textarea(&self.message).multiline(2).w_fill().unframed().response()
        self.input = input.rect()
        var sel = ui.text_selection(input)
        self.has_caret = sel[0]
        self.caret = sel[1].caret_rect
    })
}

fn an_unframed_input_puts_its_text_at_its_edge_and_stays_an_input() {
    var app = composer_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    var at = h.only(core.ACCESS_ROLE_MULTILINE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])
    tk.check(app.has_caret && app.caret.x == app.input.x && app.caret.y == app.input.y, 'composer: no padding')
    h.type_text('Hi')
    tk.check(app.message == 'Hi', 'composer: still an input')
}

fn main() {
    an_indeterminate_checkbox_reports_mixed_and_checks_when_clicked()
    line_tabs_switch_like_the_default_ones_and_are_as_tall()
    a_range_slider_moves_the_nearer_thumb_and_keeps_them_in_order()
    each_thumb_of_a_range_slider_takes_the_keyboard()
    a_range_slider_names_its_thumbs_and_takes_its_own_name_as_a_whole()
    sidebar_items_select_their_value_and_fill_the_width()
    sidebar_items_are_links_not_tabs()
    an_unframed_input_puts_its_text_at_its_edge_and_stays_an_input()
    tk.report('variants')
}
