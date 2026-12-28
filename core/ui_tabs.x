mod core

import reflect.{vec_t}
import cpui.icons as icons

// Port of crates/cpui/src/ui/tabs.rs: a bar of tabs over one mark that slides to the selected
// one, scrolling across where they do not fit, and closable. Tabs carry int values (Rust's
// V: PartialEq + Clone) and string labels. The styles are the ui_tabs_* helpers of
// ui_widget_data_forms.x (LINE, CLOSE and CLOSE_GAP among them).

// A tab: its value and its label, Rust's (V, T).
pub type ui_tab_t = struct {
    int value
    string label
}

pub fn ui_tab(int value, string label):ui_tab_t {
    return ui_tab_t{value: value, label: label}
}

// Where a closable bar puts the tab asked to close (Rust's &mut Option<V>).
pub type ui_tabs_closed_t = struct {
    bool has
    int value
}

// Tabs: a bar being set up; Element::show places it.
pub type ui_tabs_t = struct {
    ptr<ui_core_t> ui
    ptr<int> value
    vec<ui_tab_t> tabs
    bool is_line
    u32 off_start
    u32 off_end
    // Set by `closable`; null for a bar whose tabs do not close.
    ptr<ui_tabs_closed_t> closed
    ui_element_t el
}

// Ui::tabs: a tab per (value, label), with the one equal to `value` selected.
pub fn ui_core_t.tabs(*self, ptr<int> value, vec<ui_tab_t> tabs):ui_tabs_t {
    return ui_tabs_t{ui: self, value: value, tabs: tabs, closed: null}
}

// Tabs::closable: each tab has a close button, and Delete closes the selected one. The tab asked
// to close goes in `closed`; the app removes it when it likes.
pub fn ui_tabs_t.closable(self, ptr<ui_tabs_closed_t> closed):ui_tabs_t {
    var t = self
    t.closed = closed
    return t
}

// Tabs::disabled_tabs: the tabs with these values are shown dimmed and passed over.
pub fn ui_tabs_t.disabled_tabs(self, vec<int> values):ui_tabs_t {
    var t = self
    var ui = t.ui
    var tabs = (&t.tabs as anyptr as ptr<vec_t>).data
    var off = ui.note_off_records(tabs, @sizeof(ui_tab_t), @offsetof(ui_tab_t, value), t.tabs.len(), values)
    t.off_start = off[0]
    t.off_end = off[1]
    return t
}

// Tabs::line: tabs over an underline, instead of in a muted bar.
pub fn ui_tabs_t.line(self):ui_tabs_t {
    var t = self
    t.is_line = true
    return t
}

@ui_element(ui_tabs_t, self, tabs_show)

// CLOSE_KEYS: Delete, and on Apple systems Backspace too.
fn ui_core_t.tabs_close_key(*self, int key):bool {
    return key == KEY_DELETE || (self.is_apple && key == KEY_BACKSPACE)
}

// Widget::show for Tabs.
fn ui_core_t.tabs_show(*self, ptr<ui_tabs_t> b):ui_core_response_t {
    self.ctx.composite = true
    var line = b.is_line
    var n = b.tabs.len()
    var id = self.next_id(UI_KIND_TABS)
    var disabled = self.disabled
    var response = self.respond(id, !self.disabled)
    var keys = input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END)
    var closes = b.closed != null
    if closes {
        keys = keys | input_keyset_of(KEY_DELETE)
        if self.is_apple { keys = keys | input_keyset_of(KEY_BACKSPACE) }
    }
    var fr = self.take_focus(id, keys)
    var focused = fr[0]
    var ring = fr[1]
    var current = -1
    var want = *b.value
    var i = 0
    for i < n {
        if b.tabs[i].value == want {
            current = i
            break
        }
        i += 1
    }
    // The selected tab of a closable bar is gone: the one in its place takes over.
    if closes && current < 0 {
        var kept_at = self.local_mut_pair(id, 'at', -1)
        var at = *kept_at
        if at >= 0 {
            if at > n { at = n }
            current = self.arrow_first(at, n, b.off_start, b.off_end)
            if current < 0 { current = self.arrow_last(0, at, b.off_start, b.off_end) }
            response.changed = response.changed || current >= 0
        }
    }
    if focused && n > 0 {
        var choice = self.arrow_choice(KEY_LEFT, KEY_RIGHT, true, KEY_HOME, KEY_END, current, n, b.off_start, b.off_end)
        current = choice[0]
        response.changed = response.changed || choice[1]
    }
    var closing = -1
    if focused && closes {
        var wk = self.ctx.input.widget_keys()
        var k = 0
        for k < wk.len() {
            if self.tabs_close_key(wk[k]) {
                closing = current
                break
            }
            k += 1
        }
    }
    // The tabs lie over one mark, which slides to the selected tab.
    var pad = ui_tabs_pad(line)
    var style = ui_tabs_strip_style(self.theme, line, ring, disabled)
    var strip = ui_core_with_str(id, 'strip')
    var has_selected = current >= 0
    var selected = 0 as u64
    if has_selected {
        selected = ui_core_with_kind_count(ui_core_key_id_u64(id, current as u64), UI_KIND_BUTTON, 0 as u32)
    }
    self.tabs_show_tab(strip, id, has_selected, selected, pad)
    var at_scroll = self.ctx.find_scroll_index(strip)
    var overflows = false
    if at_scroll >= 0 { overflows = self.ctx.scrolls[at_scroll].state.overflows() }
    var node = self.open_plain(style)
    self.interactive(id, node)
    // The tabs scroll across inside the bar where they do not fit, and are clipped only then, so
    // that the selected one's shadow is otherwise whole. A column, so that clipping it does not
    // keep the tabs from sizing it.
    var view_style = ui_tabs_view_style(self.theme, line, overflows)
    var view = self.open_own(&view_style)
    // ctx.scrollers.push((strip, view, true)): the layout scrolls it by the strip's offset.
    self.scroll_areas.push(ui_core_scroll_area_t{id: strip, node: view, horizontal: true, show_bar: SCROLLBAR_NEVER})
    self.pan(view)
    var chosen = -1
    self.nested_enter(id)
    var inset = ui_tabs_inset(self.theme, line)
    // The mark and the tabs, which scroll together.
    var row = self.open_plain(style_stack().h_fill())
    self.widget(strip, row, true)
    // A disabled tab draws its own mark, dimmed with it.
    var on = !disabled && current >= 0 && !self.is_off(b.off_start, b.off_end, current)
    var slides = false
    if has_selected && on {
        var at = self.tabs_slide(strip, selected, 0.0, inset)
        if at[0] {
            slides = true
            var x = at[1]
            var w = at[2]
            var h = at[3]
            if line {
                var lw = ui_tabs_line()
                var mark = style_default().w_px(w).h_px(lw).offset(x, h - lw).bg(self.theme.foreground).rounded(lw / 2.0)
                self.leaf(mark, 0.0, 0.0, ui_core_content_rule())
            } else {
                self.leaf_plain(ui_tabs_card_mark_style(self.theme, w, h).offset(x, 0.0))
            }
        }
    }
    self.open_plain(style_row().h_fill().with_gap(4.0).items_stretch())
    i = 0
    for i < n {
        var text = self.push_text(b.tabs[i].label)
        var outer = self.disabled
        var locked = self.is_off(b.off_start, b.off_end, i)
        self.disabled = self.disabled || locked
        // Dimmed on its own only where the whole list is not.
        var closable = closes && !locked
        self.key_enter(i as u64)
        var tr = self.tabs_tab(text, i == current, line, slides, locked && !outer, closable)
        self.key_leave()
        var tab = tr[0]
        if tab.clicked { chosen = i }
        if closable && (tr[1] || tab.middle_clicked) { closing = i }
        self.disabled = outer
        i += 1
    }
    self.tree.close()
    self.tree.close()
    self.nested_leave()
    self.tree.close()
    self.tree.close()
    if chosen >= 0 {
        response.changed = response.changed || chosen != current
        current = chosen
    }
    if closes && closing >= 0 && !self.is_off(b.off_start, b.off_end, closing) {
        b.closed.has = true
        b.closed.value = b.tabs[closing].value
        // The tabs may be declared again without it.
        self.ctx.relayout = true
    }
    if closes && current >= 0 {
        var kept = self.local_mut_pair(id, 'at', -1)
        *kept = current
    }
    if response.changed && current >= 0 { *b.value = b.tabs[current].value }
    self.describe(id, node, ACCESS_ROLE_TAB_LIST)
    return response
}

// The selected tab shown last, kept under (list, "shown"): its id, and its place in the
// scrolled row with its width and the bar's.
type ui_tabs_shown_t = struct {
    bool has
    u64 id
    f32 x
    f32 w
    f32 bar
}

// Ui::show_tab: scrolls the bar to the selected tab once it is chosen, moved or resized; after
// that it stays where the user scrolls it.
fn ui_core_t.tabs_show_tab(*self, u64 strip, u64 list, bool has_selected, u64 tab, f32 pad):void {
    if !has_selected { return }
    var at_bar = self.ctx.rect_at(list)
    var at_rect = self.ctx.rect_at(tab)
    var at_row = self.ctx.rect_at(strip)
    if at_bar < 0 || at_rect < 0 || at_row < 0 {
        // Not laid out yet: the next pass shows it.
        self.ctx.relayout = true
        return
    }
    var bar = self.ctx.local_rect_or(list, self.ctx.rects[at_bar].full)
    var rect = self.ctx.local_rect_or(tab, self.ctx.rects[at_rect].full)
    var row = self.ctx.local_rect_or(strip, self.ctx.rects[at_row].full)
    // The tab's place within the scrolled row, which scrolling does not change.
    var seen = ui_tabs_shown_t{has: true, id: tab, x: rect.x - row.x, w: rect.w, bar: bar.w}
    var shown = self.local_mut_pair(list, 'shown', ui_tabs_shown_t{})
    var known = shown.has && shown.id == tab && ui_tabs_near(shown.x, seen.x) && ui_tabs_near(shown.w, seen.w) && ui_tabs_near(shown.bar, seen.bar)
    if known { return }
    *shown = seen
    var by = ui_tabs_scroll_by(bar.x, bar.w, rect.x, rect.w, pad)
    var at = self.ctx.find_scroll_index(strip)
    if at >= 0 {
        var state = &self.ctx.scrolls[at].state
        state.offset = ui_tabs_scroll_offset(state.offset, by)
    }
}

fn ui_tabs_near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.01
}

// tabs::slide: where the mark of `list` goes to sit under `item`, inset on both sides, easing
// there: (found, x, w, h).
fn ui_core_t.tabs_slide(*self, u64 list, u64 item, f32 pad, f32 inset):(bool, f32, f32, f32) {
    var at_outer = self.ctx.rect_at(list)
    var at_rect = self.ctx.rect_at(item)
    if at_outer < 0 || at_rect < 0 { return (false, 0.0, 0.0, 0.0) }
    var outer = self.ctx.local_rect_or(list, self.ctx.rects[at_outer].full)
    var rect = self.ctx.local_rect_or(item, self.ctx.rects[at_rect].full)
    if rect.w <= 0.0 { return (false, 0.0, 0.0, 0.0) }
    var x = self.animate_length(list, 2, rect.x - outer.x - pad + inset, ui_collapsible_reveal())
    var w = self.animate_length(list, 3, rect.w - 2.0 * inset, ui_collapsible_reveal())
    return (true, x, w, rect.h)
}

// tabs::tab: a tab, with its label and close button; (response, whether its close button was
// pressed).
fn ui_core_t.tabs_tab(*self, ui_core_range_t text, bool active, bool line, bool slides, bool dim, bool closable):(ui_core_response_t, bool) {
    var id = self.next_id(UI_KIND_BUTTON)
    var disabled = self.disabled
    var response = self.respond(id, !self.disabled)
    var target = 0.0 as f32
    if active { target = 1.0 as f32 }
    var on = self.animate(id, 0, target)
    var lit = 0.0 as f32
    if response.hovered { lit = 1.0 as f32 }
    var hover = self.animate(id, 1, lit)
    var style = ui_tabs_tab_style(self.theme, on, hover, line, slides, closable, dim)
    var node = self.open_plain(style)
    // A disabled tab keeps its place for the bar to show it, and takes no pointer.
    self.widget(id, node, disabled)
    var pressed = false
    var color = ui_tabs_tab_color(self.theme, on, hover)
    if line {
        self.open_plain(style_row().h_fill().center().with_gap(ui_tabs_close_gap()))
        self.text_leaf_range(text, self.theme.font_size, color, false)
        if closable { pressed = self.tabs_close_button(ui_core_with_str(id, 'close')) }
        self.tree.close()
        var shown = on
        if slides { shown = 0.0 as f32 }
        self.leaf(ui_tabs_line_mark_style(self.theme, shown), 0.0, 0.0, ui_core_content_rule())
    } else {
        self.text_leaf_range(text, self.theme.font_size, color, false)
        if closable { pressed = self.tabs_close_button(ui_core_with_str(id, 'close')) }
    }
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_TAB)
    access.label = text
    access.set_selected(active)
    access.disabled = disabled
    if closable {
        access.has_shortcut = true
        access.shortcut = shortcut_new_key(KEY_DELETE)
    }
    return (response, pressed)
}

// tabs::close_button: whether it was clicked, with the main or the middle button.
fn ui_core_t.tabs_close_button(*self, u64 id):bool {
    var response = self.respond(id, !self.disabled)
    var lit = 0.0 as f32
    if response.hovered { lit = 1.0 as f32 }
    var hover = self.animate(id, 0, lit)
    var node = self.open_plain(ui_tabs_close_style(self.theme, hover))
    if !self.disabled {
        self.widget_add(id, node)
        if response.hovered { self.ctx.cursor = CURSOR_POINTER }
    }
    self.icon_leaf(icons.ICON_CLOSE, ui_tabs_close_icon_size(self.theme), ui_tabs_close_color(self.theme, hover))
    self.tree.close()
    return response.clicked || response.middle_clicked
}

