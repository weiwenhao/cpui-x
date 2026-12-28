mod core

import cpui.icons as icons

// Port of crates/cpui/src/ui/pagination.rs: page controls for data shown a page at a time.
//
//   if ui.pagination(&page, 10).changed() { load(page) }
//   ui.pagination(&page, pages).simple().show()

// The most pages shown either side of the current one.
const PAGINATION_MAX_SIBLINGS = 5
// page_items' Item::Gap.
pub const PAGINATION_GAP = -1

// Pagination: the page (the app's, zero-based) and the count of pages.
pub type ui_pagination_t = struct {
    ptr<ui_core_t> ui
    ptr<int> page
    int pages
    int sibling_count
    bool is_simple
    ui_element_t el
}

// Page controls bound to `page`, which a pick changes; `changed` says when.
pub fn ui_core_t.pagination(*self, ptr<int> page, int pages):ui_pagination_t {
    return ui_pagination_t{ui: self, page: page, pages: pages, sibling_count: 1}
}

// How many pages are shown either side of the current one, up to 5.
pub fn ui_pagination_t.siblings(self, int siblings):ui_pagination_t {
    var p = self
    p.sibling_count = siblings
    if p.sibling_count > PAGINATION_MAX_SIBLINGS { p.sibling_count = PAGINATION_MAX_SIBLINGS }
    if p.sibling_count < 0 { p.sibling_count = 0 }
    return p
}

// Only the previous and next buttons around "page / pages".
pub fn ui_pagination_t.simple(self):ui_pagination_t {
    var p = self
    p.is_simple = true
    return p
}

@ui_element_own(ui_pagination_t, self)

// Pagination::show.
fn ui_pagination_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var page = self.page
    var pages = self.pages
    var siblings = self.sibling_count
    var id = ui.next_id(UI_KIND_PAGINATION)
    var response = ui.respond(id, false)
    if pages <= 1 { return response }
    // A page past the end shows as the last; the app keeps its own value in range.
    var current = *page
    if current > pages - 1 { current = pages - 1 }
    var t = ui.theme
    var style = style_row().items_center().with_gap(t.spacing * (0.5 as f32))
    var node = ui.open_plain(style)
    ui.widget_add(id, node)
    ui.ctx.register_decoration(id, node)
    ui.nested_enter(id)
    if self.is_simple {
        var first = current == 0
        var last = current + 1 >= pages
        var before = pagination_previous(ui, first)
        var mark = ui.text_mark()
        ui.write_int(current + 1)
        ui.write_str(' / ')
        ui.write_int(pages)
        ui.text_written(mark).text_sm().show()
        var after = pagination_next(ui, last)
        // Transfer only once the new page has built the enabled destination.
        var focus = &ui.ctx.focus
        if first && focus.focus_set && focus.focus == before.id {
            pagination_focus(ui, after)
        } else if last && focus.focus_set && focus.focus == after.id {
            pagination_focus(ui, before)
        }
        if before.clicked {
            *page = current - 1
            if *page < 0 { *page = 0 }
            response.changed = true
        }
        if after.clicked {
            *page = current + 1
            response.changed = true
        }
    } else {
        // Each button stands under a key of its own, so that its id and focus stay as the
        // pages shown change.
        var before = pagination_previous(ui, current == 0).clicked
        var has_first = false
        var first_page = ui_core_response_t{}
        var has_last = false
        var last_page = ui_core_response_t{}
        var slots = siblings * 2 + 5
        var shown = pages
        if slots < shown { shown = slots }
        var slot = 0
        for slot < shown {
            var number = pagination_item(current, pages, siblings, slot)
            if number == PAGINATION_GAP {
                ui.text('…').text_color(ui.theme.muted_foreground).show()
            } else {
                var is_current = number == current
                var pattern = ui.locale.page
                if is_current { pattern = ui.locale.current_page }
                ui.key_enter(number as u64)
                var mark = ui.text_mark()
                ui.write_int(number + 1)
                var button = ui_core_button_t{ui: ui, state: button_state_new(), text: ui_core_range_t{start: mark, end: ui.text_mark()}}
                button = button.ghost().small()
                // Element::aria_label
                var label = pagination_label(ui, pattern, number)
                if is_current { button = button.primary() }
                var described = ui.ctx.access.len()
                var first_node = ui.tree.nodes.len()
                var placed = button.response()
                ui.describe_element(placed.id, described, first_node, access_element_t{has_label: true, label: label})
                ui.key_leave()
                if number == 0 {
                    has_first = true
                    first_page = placed
                }
                if number == pages - 1 {
                    has_last = true
                    last_page = placed
                }
                if placed.clicked && !is_current {
                    *page = number
                    response.changed = true
                }
            }
            slot += 1
        }
        if before {
            *page = current - 1
            if *page < 0 { *page = 0 }
            response.changed = true
            // The previous button is disabled now: keep the keyboard on the first page.
            if *page == 0 && has_first { pagination_focus(ui, first_page) }
        }
        var after = pagination_next(ui, current + 1 >= pages).clicked
        if after {
            *page = current + 1
            response.changed = true
            // The next button is disabled now: keep the keyboard on the last page.
            if *page == pages - 1 && has_last { pagination_focus(ui, last_page) }
        }
    }
    ui.nested_leave()
    ui.tree.close()
    var label = ui.push_text(ui.locale.pagination)
    var value = pagination_label(ui, ui.locale.page, current)
    var disabled = ui.disabled
    var access = ui.describe(id, node, ACCESS_ROLE_GROUP)
    access.label = label
    access.value = value
    access.set_size_of_set(pages)
    access.disabled = disabled
    return response
}

// Ui::focus.
fn pagination_focus(ptr<ui_core_t> ui, ui_core_response_t response) {
    if !ui.inert { ui.ctx.request_widget_focus(response.id) }
}

fn pagination_previous(ptr<ui_core_t> ui, bool disabled):ui_core_response_t {
    ui.key_enter_str('previous')
    var label = ui.locale.previous_page
    var r = ui.button(label).icon(icon_named(icons.ICON_CHEVRON_LEFT)).icon_only().ghost().small().tooltip(label).disabled(disabled).response()
    ui.key_leave()
    return r
}

fn pagination_next(ptr<ui_core_t> ui, bool disabled):ui_core_response_t {
    ui.key_enter_str('next')
    var label = ui.locale.next_page
    var r = ui.button(label).icon(icon_named(icons.ICON_CHEVRON_RIGHT)).icon_only().ghost().small().tooltip(label).disabled(disabled).response()
    ui.key_leave()
    return r
}

// PageLabel's Display, written to Context::strings: the pattern with {page} replaced by the
// page's number, or the pattern then the number.
fn pagination_label(ptr<ui_core_t> ui, string pattern, int page):ui_core_range_t {
    var mark = ui.text_mark()
    var number = page + 1
    var at = pagination_find(pattern, '{page}')
    if at < 0 {
        ui.write_str(pattern)
        ui.write_str(' ')
        ui.write_int(number)
    } else {
        ui.write_bytes(pattern.ref(), at)
        ui.write_int(number)
        ui.write_bytes((pattern.ref() as int + at + 6) as anyptr, pattern.len() - at - 6)
    }
    return ui_core_range_t{start: mark, end: ui.text_mark()}
}

// Where `needle` first starts in `text`, or -1 (str::split_once).
fn pagination_find(string text, string needle):int {
    var n = needle.len()
    var at = 0
    for at + n <= text.len() {
        var i = 0
        for i < n && text[at + i] == needle[i] {
            i += 1
        }
        if i == n { return at }
        at += 1
    }
    return -1
}

// page_items: what the pagination shows at `slot` of its min(pages, siblings * 2 + 5): a page
// (zero-based) or PAGINATION_GAP. The first and last pages are always shown, the current one
// with `siblings` either side, and a gap stands for two pages or more.
pub fn pagination_item(int current, int pages, int siblings, int slot):int {
    var slots = siblings * 2 + 5
    var last = pages - 1
    if last < 0 { last = 0 }
    // The window would touch the first page, or the last, and the end takes its place.
    var near_start = current < siblings + 3
    var near_end = current + siblings + 3 >= pages
    if pages <= slots { return slot }
    if near_start {
        // The first pages, a gap, the last page.
        if slot < slots - 2 { return slot }
        if slot == slots - 2 { return PAGINATION_GAP }
        return last
    }
    if slot == 0 { return 0 }
    if slot == 1 { return PAGINATION_GAP }
    // The first page, a gap, the last pages.
    if near_end { return pages - slots + slot }
    if slot == slots - 2 { return PAGINATION_GAP }
    if slot == slots - 1 { return last }
    return current - siblings + slot - 2
}
