mod core

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.src.icons
import cpui.src.render

// Port of crates/cpui/src/ui/combobox.rs: a select whose field is a text input that filters the
// options. Options are select.rs's (value, text) pairs, select_option_t; a single combobox binds a
// ptr<int> as Rust binds &mut V, a multiple one a ptr<vec<int>> as Rust binds &mut Vec<V>.

// Maximum list height in logical pixels at a text scale of 1; more scrolls.
pub const UI_COMBOBOX_LIST_MAX = 240.0
// Padding around the list, in logical pixels.
pub const UI_COMBOBOX_PAD = 4.0
// Space between chosen options, and around them in the field, in logical pixels.
pub const UI_COMBOBOX_CHIP_GAP = 4.0
// The least width the text takes beside the chosen options before it wraps under them.
pub const UI_COMBOBOX_INPUT_MIN = 48.0
// Width of a field of several options, unless set.
pub const UI_COMBOBOX_MULTI_WIDTH = 240.0

// Row: no row, and the row creating the typed text; an option's row is its index.
const UI_COMBOBOX_ROW_NONE = -1
const UI_COMBOBOX_ROW_CREATE = -2

// Combobox, as Ui::combobox or Ui::multi_combobox and its Element set it up.
pub type ui_combobox_t = struct {
    ptr<ui_core_t> ui
    // Chosen::One
    ptr<int> one
    // Chosen::Many
    ptr<vec<int>> many
    bool multiple
    vec<select_option_t> options
    // Element::placeholder, in Context::strings.
    ui_core_range_t placeholder_text
    sizing_t width
    bool has_width
    int size
    // The run of Context::disabled_items noted by disabled_options.
    u32 off_start
    u32 off_end
    // creatable: where the created text goes; Rust's Option<String> is a string, empty for None.
    ptr<string> created
    ui_element_t el
}

// combobox.rs State, kept under (id, "combobox").
type ui_combobox_state_t = struct {
    // The buffers below are allocated.
    bool ready
    // The text in the field: what the user typed, or the chosen option until they type.
    string query
    // The user typed since the list opened, and the text filters the options.
    bool typed
    // Highlighted index among the matches.
    int active
    // Last pointer position: the highlight follows the pointer only when it moves.
    bool has_pointer
    f32 pointer_x
    f32 pointer_y
    // The highlight still needs scrolling into view.
    bool reveal
    // Which options match, and the lowercase query and option text they are found with: kept
    // between frames so that filtering does not allocate.
    vec<int> matches
    vec<u8> needle
    vec<u8> lower
    // Some option's text is the typed text, ignoring case and the spaces around it.
    bool exact
    // The text of the row that creates the typed text, while there is one.
    bool has_create
    ui_core_range_t create
    // List keys that came with text the input has yet to take: the next pass handles them,
    // with the options the text leaves.
    vec<int> later
    // std::mem::take(&mut state.later)'s other half, kept for its allocation.
    vec<int> replay
}

// Ui::combobox: a select you can type in. The field shows the option whose value equals
// `*value`; clicking it, or typing in it, lists the options under it, and what is typed filters
// them, ignoring case. Up and Down move through the matches, Enter chooses one, and Escape closes
// the list and puts the chosen option back in the field. When no option equals `*value`, the
// placeholder is shown. Place it with .show(), .response() or .changed().
pub fn ui_core_t.combobox(*self, ptr<int> value, vec<select_option_t> options):ui_combobox_t {
    return ui_combobox_t{ui: self, one: value, options: options, size: UI_SIZE_MEDIUM}
}

// Ui::multi_combobox: a combobox for several options. The chosen ones are shown in the field,
// each with a button that removes it, and `*values` holds their values in the order they were
// chosen. Choosing an option again removes it, the list stays open, and Backspace in the empty
// field removes the last one. The field is 240 wide unless you set a width, and grows taller as
// the options wrap.
pub fn ui_core_t.multi_combobox(*self, ptr<vec<int>> values, vec<select_option_t> options):ui_combobox_t {
    return ui_combobox_t{ui: self, many: values, multiple: true, options: options, size: UI_SIZE_MEDIUM}
}

// Lets the user create an option from the text they typed. While the text is not the text of an
// option, ignoring case and the spaces around it, the list ends with a row that creates it: Enter
// on that row, or a click on it, writes the text without those spaces to `*created`, empties the
// field, and for a single choice closes the list. It stays in `*created` until the app takes it
// (sets it back to empty). The combobox changes neither its options nor its values.
pub fn ui_combobox_t.creatable(self, ptr<string> created):ui_combobox_t {
    var c = self
    c.created = created
    return c
}

// Disables the options of these values: they are dimmed, cannot be chosen, and the arrow keys
// pass over them. A multiple combobox keeps one the app has chosen: it cannot be removed.
pub fn ui_combobox_t.disabled_options(self, vec<int> values):ui_combobox_t {
    var c = self
    var off = c.ui.note_off_records(select_options_data(&c.options), @sizeof(select_option_t), @offsetof(select_option_t, value), c.options.len(), values)
    c.off_start = off[0]
    c.off_end = off[1]
    return c
}

// The text shown while nothing is chosen and nothing is typed.
pub fn ui_combobox_t.placeholder(self, string text):ui_combobox_t {
    var c = self
    c.placeholder_text = c.ui.push_text(text)
    return c
}

// The width; a fixed sizing is a fixed width. By default a combobox for one option is as wide as
// its longest option.
pub fn ui_combobox_t.w(self, sizing_t width):ui_combobox_t {
    var c = self
    c.width = width
    c.has_width = true
    return c
}

// Takes the remaining width.
pub fn ui_combobox_t.w_fill(self):ui_combobox_t {
    return self.w(sizing_fill())
}

pub fn ui_combobox_t.small(self):ui_combobox_t {
    var c = self
    c.size = UI_SIZE_SMALL
    return c
}

pub fn ui_combobox_t.large(self):ui_combobox_t {
    var c = self
    c.size = UI_SIZE_LARGE
    return c
}

@ui_element(ui_combobox_t, self, combobox_show)

// Drop for State: its buffers.
fn ui_combobox_state_drop(anyptr p):void {
    var state = p as ptr<ui_combobox_state_t>
    if !state.ready { return }
    state.query.deinit()
    state.matches.deinit()
    state.needle.deinit()
    state.lower.deinit()
    state.later.deinit()
    state.replay.deinit()
}

// The State under (id, "combobox"), its buffers allocated the first time.
fn ui_core_t.combobox_state(*self, u64 id):ptr<ui_combobox_state_t> {
    var state = self.local_mut_pair_drop(id, 'combobox', ui_combobox_state_t{}, ui_combobox_state_drop)
    if !state.ready {
        state.ready = true
        // An allocated string, which the input's edits free when they replace it.
        [u8; 1] zero = [0]
        state.query = string.alloc(&ac.heap, &zero[0] as anyptr, 0)
        state.matches = vec<int>.alloc(&ac.heap, 0, 0)
        state.needle = vec<u8>.alloc(&ac.heap, 0, 0)
        state.lower = vec<u8>.alloc(&ac.heap, 0, 0)
        state.later = vec<int>.alloc(&ac.heap, 0, 0)
        state.replay = vec<int>.alloc(&ac.heap, 0, 0)
    }
    return state
}

// State::filters: whether the typed text filters the options.
fn ui_combobox_state_t.filters(*self):bool {
    return self.typed && self.query.len() > 0
}

// The row after the options that creates the typed text.
fn ui_combobox_state_t.creates(*self, bool creatable, bool filtered):bool {
    if !creatable || !filtered || self.exact { return false }
    var q = self.query
    var trimmed = ui_combobox_trim((&q as anyptr as ptr<vec_t>).data, q.len())
    return trimmed[1] > trimmed[0]
}

// Whether the row `n` can be chosen: every option but a disabled one, and the creating row.
fn ui_core_t.combobox_on(*self, ptr<ui_combobox_state_t> state, int options, bool filtered, u32 off_start, u32 off_end, int n):bool {
    var len = options
    if filtered { len = state.matches.len() }
    if n >= len { return true }
    var i = n
    if filtered { i = state.matches[n] }
    return !self.is_off(off_start, off_end, i)
}

// The button removing the `n`th chosen option of the combobox `id`: id.with(("chip", n)).
fn ui_combobox_chip_id(u64 id, int n):u64 {
    return id_add(ui_core_with_str(id, 'chip'), n as u64)
}

// Whether `hot` is the field, its chosen options' box, its input or a chosen option's button.
fn ui_combobox_on_field(u64 hot, u64 id, u64 chosen_box, u64 input, int chips):bool {
    if hot == id || hot == chosen_box || hot == input { return true }
    var n = 0
    for n < chips {
        if hot == ui_combobox_chip_id(id, n) { return true }
        n += 1
    }
    return false
}

// Widget::show for Combobox.
fn ui_core_t.combobox_show(*self, ptr<ui_combobox_t> c):ui_core_response_t {
    self.ctx.composite = true
    var options = c.options
    var multiple = c.multiple
    var off_start = c.off_start
    var off_end = c.off_end
    var id = self.next_id(UI_KIND_SELECT)
    var t = &self.theme
    var disabled = self.disabled
    var response = self.respond(id, !disabled)
    // The chosen options, measured apart from the field, whose height eases after theirs.
    var chosen_box = ui_core_with_str(id, 'chosen')
    var inside = self.respond(chosen_box, !disabled)
    response.merge_clicks(inside)
    response.hovered = response.hovered || inside.hovered
    var anchor = response.last_rect
    self.nested_enter(id)
    var input = self.peek_id(UI_KIND_INPUT)
    self.nested_leave()
    var overlay = self.peek_id(UI_KIND_OVERLAY)
    var state = self.combobox_state(id)
    if disabled { self.popup_remove(id) }
    var open = self.popup_is_open(id)

    // A press on the field or the list keeps the text focused: the list stays open, and typing
    // goes on. The widget pressed decides, not the field's rect, which may be covered or
    // scrolled out of view.
    var chips = 0
    if multiple { chips = c.many.len() }
    var pressed = self.ctx.input.pressed && !disabled
    if pressed {
        var on_field = self.ctx.has_hot && ui_combobox_on_field(self.ctx.hot, id, chosen_box, input, chips)
        if on_field || (open && self.ctx.pointer_inside(overlay)) {
            self.ctx.focus.focus_set = true
            self.ctx.focus.focus = input
            self.ctx.focus_claimed = true
        }
    }
    var focused = self.ctx.focus.focus_set && self.ctx.focus.focus == input && !disabled

    // The field outside the text shows and hides the list; the text and typing show it.
    var opened = false
    if !disabled && response.clicked {
        opened = !open
        open = !open
    } else if !disabled && !open && self.respond(input, !disabled).clicked {
        open = true
        opened = true
    }
    if open && !opened && (self.dismissed(overlay, anchor) || !focused) { open = false }

    frame_vec_clear(&state.matches)
    var matches_built = open || focused
    var filtered = matches_built && state.filters()
    if filtered { state.collect(options) }
    var count = state.matches.len()
    if matches_built && !filtered { count = options.len() }
    var creatable = c.created != null
    var create = state.creates(creatable, filtered)
    var rows = count
    if create { rows += 1 }
    var most = rows - 1
    if most < 0 { most = 0 }
    if state.active > most { state.active = most }

    // Arrows and Enter are handled here: the input would move its caret on Up and Down.
    var chosen = UI_COMBOBOX_ROW_NONE
    if !focused {
        // Keys held for a pass that did not come are stale once focus is gone.
        frame_vec_clear(&state.later)
    }
    if focused {
        var taken = input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN)
        var keys = taken | input_keyset_of(KEY_ENTER)
        if open { taken = keys }
        // The list stays as it is while an input method composes. Keys that came with text
        // wait for the input to take it, so they act on the options it leaves.
        var composing = self.ctx.input.preedit.len() > 0
        var pending = self.ctx.input.widget_text().len() > 0 || self.ctx.input.widget_pasted()
        // let replay = std::mem::take(&mut state.later)
        var spare = state.replay
        state.replay = state.later
        state.later = spare
        frame_vec_clear(&state.later)
        var held = state.replay.len()
        var fresh = self.ctx.input.widget_keys()
        var k = 0
        for !composing && k < held + fresh.len() {
            var replayed = k < held
            var key = 0
            if replayed { key = state.replay[k] } else { key = fresh[k - held] }
            k += 1
            if pending && !replayed && keyset_contains(keys, key) {
                state.later.push(key)
                self.ctx.relayout = true
                continue
            }
            if (key == KEY_UP || key == KEY_DOWN) && !open {
                open = true
                opened = true
            } else if key == KEY_DOWN {
                var rows_now = count
                if create { rows_now += 1 }
                var n = state.active + 1
                for n < rows_now {
                    if self.combobox_on(state, options.len(), filtered, off_start, off_end, n) {
                        state.active = n
                        break
                    }
                    n += 1
                }
            } else if key == KEY_UP {
                var n = state.active - 1
                for n >= 0 {
                    if self.combobox_on(state, options.len(), filtered, off_start, off_end, n) {
                        state.active = n
                        break
                    }
                    n -= 1
                }
            } else if key == KEY_ENTER && open {
                var i = -1
                if filtered {
                    if state.active < state.matches.len() { i = state.matches[state.active] }
                } else if state.active < options.len() {
                    i = state.active
                }
                chosen = UI_COMBOBOX_ROW_NONE
                if i >= 0 && !self.is_off(off_start, off_end, i) { chosen = i }
                if create && state.active == count { chosen = UI_COMBOBOX_ROW_CREATE }
            } else if key == KEY_BACKSPACE && state.query.len() == 0 && !pending {
                // Backspace with nothing typed removes the last chosen option that can be.
                if multiple {
                    var at = self.combobox_last_removable(*c.many, options, off_start, off_end)
                    if at >= 0 {
                        ui_combobox_remove(c.many, at)
                        response.changed = true
                    }
                }
                continue
            } else {
                continue
            }
            state.reveal = true
        }
        // A key held for the next pass leaves the input as the list would have taken it, so the
        // text field under it does not also act on it.
        var take = taken
        if pending { take = keys }
        var widget_keys = self.ctx.input.widget_keys_mut()
        var kept = 0
        var j = 0
        for j < widget_keys.len() {
            var wk = (*widget_keys)[j]
            if !keyset_contains(take, wk) {
                (*widget_keys)[kept] = wk
                kept += 1
            }
            j += 1
        }
        frame_vec_truncate(widget_keys, kept)
        self.ctx.claim_keys(take)
    }
    if opened {
        var first = -1
        if multiple {
            first = ui_combobox_first_chosen(options, *c.many)
        } else {
            first = select_position(options, *c.one)
        }
        if first < 0 { first = 0 }
        state.active = first
        state.reveal = true
        state.typed = false
        // Typing replaces the chosen option's text.
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = input
        self.ctx.has_tabbed = true
        self.ctx.tabbed = input
    }

    // The field.
    var px = ui_size_padding(c.size, *t) * 12.0 / 14.0
    var gap = 8.0 as f32
    var font = ui_size_font(c.size, *t)
    var height = ui_size_height(c.size, *t)
    var width = c.width
    if !c.has_width {
        if multiple {
            width = sizing_fixed(UI_COMBOBOX_MULTI_WIDTH as f32)
        } else {
            var widest = self.widest(id, options, font)
            var placeholder = self.measure(c.placeholder_text, font)
            if placeholder > widest { widest = placeholder }
            // The caret, the gap, the arrow and a 1 px border on each side.
            width = sizing_fixed(widest + 2.0 * px + gap + (UI_SELECT_CHEVRON_W as f32) + 4.0)
        }
    }
    // Chosen options sit as close to the border on the left as above and below.
    var chips_shown = multiple && c.many.len() > 0
    var hovered = response.hovered || self.respond(input, !disabled).hovered
    var hover_to = 0.0 as f32
    if hovered { hover_to = 1.0 }
    var hover = self.animate(id, 0, hover_to)
    var ring_to = 0.0 as f32
    if focused { ring_to = 1.0 }
    var ring = self.animate(id, 1, ring_to)
    // As the chosen options wrap onto another line the field grows smoothly, not at once.
    // Always the eased height once it is known: the frame an option is added draws the old
    // height, and the next ones ease to the new.
    var style = style_row().min_h(height)
    var laid = self.ctx.local_rect_of(chosen_box)
    if laid[0] {
        var natural = laid[1].h
        if height > natural { natural = height }
        var eased = self.animate_length_effect(id, 2, natural, ui_collapsible_reveal(), MOTION_EFFECT_POPUP)
        if eased != natural {
            style = style_row().h_px(eased).overflow_hidden()
        } else {
            style = style_row().h_px(natural)
        }
    }
    var left = px
    if chips_shown { left = UI_COMBOBOX_CHIP_GAP as f32 }
    style = style.w(width).with_gap(gap).pl(left).pr(px).bg(t.surface).field_frame(*t, hover, ring, ring, self.invalid).rounded(t.radius).dimmed(*t, disabled)
    var node = self.open_plain(style)
    if !disabled { self.widget_add(id, node) }
    // Until the user types, the field of one option shows the chosen one.
    if !state.typed || !open {
        state.typed = false
        var shown = ui_core_range_t{}
        if !multiple {
            var at = select_position(options, *c.one)
            if at >= 0 { shown = self.push_text(options[at].label) }
        }
        var arena = (&self.strings as anyptr as ptr<vec_t>).data
        ui_combobox_set_text(&state.query, (arena as int + shown.start as int) as anyptr, (shown.end - shown.start) as int)
    }
    var removed = -1
    self.nested_enter(id)
    var field = false
    if multiple {
        // Chosen options and the text wrap together, a little inside the border.
        var chip = height - 2.0 - 2.0 * (UI_COMBOBOX_CHIP_GAP as f32)
        var wrap = style_row().flex_wrap().w_fill().with_gap(UI_COMBOBOX_CHIP_GAP as f32).py(UI_COMBOBOX_CHIP_GAP as f32)
        var wrap_node = self.open_plain(wrap)
        if !self.disabled { self.widget_add(chosen_box, wrap_node) }
        var values = *c.many
        var n = 0
        for n < values.len() {
            var i = select_position(options, values[n])
            if i >= 0 {
                var label = self.push_text(options[i].label)
                var locked = self.is_off(off_start, off_end, i) && !self.disabled
                if self.combobox_chip(ui_combobox_chip_id(id, n), label, chip, font, locked) { removed = n }
            }
            n += 1
        }
        // Text being typed has room of its own; an empty field at rest takes no line.
        var resting = !focused && state.query.len() == 0 && values.len() > 0
        var room = UI_COMBOBOX_INPUT_MIN as f32
        if resting { room = 1.0 }
        self.open_plain(style_row().w_fill().min_w(room).h_px(chip))
        field = true
    }
    var text = self.text_input(&state.query).bare().w_fill()
    if c.size == UI_SIZE_SMALL {
        text = text.small()
    } else if c.size == UI_SIZE_LARGE {
        text = text.large()
    }
    var none = true
    if multiple { none = c.many.len() == 0 }
    if none { text = text.placeholder_range(c.placeholder_text) }
    var typed = text.changed()
    if field {
        self.tree.close()
        self.tree.close()
    }
    self.select_chevron()
    self.nested_leave()
    self.tree.close()
    if removed >= 0 && multiple {
        ui_combobox_remove(c.many, removed)
        response.changed = true
    }
    if typed {
        // The matches changed: show them, from the first.
        state.typed = true
        state.active = 0
        state.reveal = true
        open = true
    }

    var shown_by = self.float_shown(input, open)
    if shown_by > 0.0 {
        // The text field can open the popup while it is being built.
        if !matches_built && state.filters() {
            state.collect(options)
            filtered = true
            create = state.creates(creatable, filtered)
        }
        var input_now = &self.ctx.input
        var moved = input_now.has_pointer != state.has_pointer || (input_now.has_pointer && (input_now.pointer_x != state.pointer_x || input_now.pointer_y != state.pointer_y))
        state.has_pointer = input_now.has_pointer
        state.pointer_x = input_now.pointer_x
        state.pointer_y = input_now.pointer_y
        // The highlight rests on an option that can be chosen.
        var listed = options.len()
        if filtered { listed = state.matches.len() }
        var all = listed
        if create { all += 1 }
        if state.active < all && !self.combobox_on(state, options.len(), filtered, off_start, off_end, state.active) {
            var next = -1
            var n = state.active
            for n < all {
                if self.combobox_on(state, options.len(), filtered, off_start, off_end, n) {
                    next = n
                    break
                }
                n += 1
            }
            if next < 0 {
                n = 0
                for n < state.active {
                    if self.combobox_on(state, options.len(), filtered, off_start, off_end, n) {
                        next = n
                        break
                    }
                    n += 1
                }
            }
            if next >= 0 { state.active = next }
        }
        // The text of the creating row: only a list that is shown needs it.
        state.has_create = create
        if create { state.create = self.combobox_create_text(state) }
        var clicked = self.combobox_panel(response, filtered, c, state, moved, open, shown_by)
        if chosen == UI_COMBOBOX_ROW_NONE { chosen = clicked }
    }
    if chosen == UI_COMBOBOX_ROW_CREATE {
        if c.created != null {
            var q = state.query
            var data = (&q as anyptr as ptr<vec_t>).data
            var trimmed = ui_combobox_trim(data, q.len())
            *c.created = string.alloc(&ac.heap, (data as int + trimmed[0]) as anyptr, trimmed[1] - trimmed[0])
        }
        // The app adds the option; the field waits, empty, for it.
        ui_combobox_set_text(&state.query, null, 0)
        state.typed = false
        state.active = 0
        if !multiple {
            open = false
            self.ctx.has_tabbed = true
            self.ctx.tabbed = input
        }
        self.ctx.relayout = true
    } else if chosen >= 0 {
        var option = options[chosen].value
        if !multiple {
            response.changed = response.changed || *c.one != option
            *c.one = option
            // The list closes, and the field shows the choice.
            open = false
            self.ctx.has_tabbed = true
            self.ctx.tabbed = input
        } else {
            // Choosing again removes it; the list stays for the next one.
            var at = ui_combobox_index_of(*c.many, option)
            if at >= 0 {
                ui_combobox_remove(c.many, at)
            } else {
                (*c.many).push(option)
            }
            response.changed = true
            ui_combobox_set_text(&state.query, null, 0)
        }
        state.typed = false
        self.ctx.relayout = true
    }
    if open {
        self.popup_insert(id)
    } else {
        self.popup_remove(id)
    }
    // The input is the combobox to assistive technology.
    var a = self.ctx.access.len() - 1
    for a >= 0 {
        var access = &self.ctx.access[a]
        if access.id == input {
            access.set_expanded(open)
            access.set_owner(id)
            break
        }
        a -= 1
    }
    return response
}

// The index of the last chosen value that can be removed: one with no option, or whose option is
// not disabled; -1 for none.
fn ui_core_t.combobox_last_removable(*self, vec<int> values, vec<select_option_t> options, u32 off_start, u32 off_end):int {
    var at = values.len() - 1
    for at >= 0 {
        var i = select_position(options, values[at])
        if i < 0 || !self.is_off(off_start, off_end, i) { return at }
        at -= 1
    }
    return -1
}

// The first option whose value is chosen, -1 for none.
fn ui_combobox_first_chosen(vec<select_option_t> options, vec<int> values):int {
    var i = 0
    for i < options.len() {
        if ui_combobox_index_of(values, options[i].value) >= 0 { return i }
        i += 1
    }
    return -1
}

fn ui_combobox_index_of(vec<int> values, int value):int {
    var i = 0
    for i < values.len() {
        if values[i] == value { return i }
        i += 1
    }
    return -1
}

// Vec::remove
fn ui_combobox_remove(ptr<vec<int>> values, int at):void {
    var n = values.len()
    var i = at
    for i + 1 < n {
        (*values)[i] = (*values)[i + 1]
        i += 1
    }
    frame_vec_truncate(values, n - 1)
}

// query.clear(); query.push_str(text): writes `n` bytes at `bytes` over `*s` unless it holds them
// already, in its own allocation while that is large enough.
fn ui_combobox_set_text(ptr<string> s, anyptr bytes, int n):void {
    var header = s as anyptr as ptr<vec_t>
    if header.length == n && (n == 0 || libc.memcmp(header.data, bytes, n as u64) == 0) { return }
    if header.data != null && header.capacity > n {
        if n > 0 { libc.memmove(header.data, bytes, n as u64) }
        header.length = n
        var terminator = (header.data as int + n) as anyptr as ptr<u8>
        *terminator = 0
        return
    }
    [u8; 1] zero = [0]
    var from = bytes
    if n == 0 { from = &zero[0] as anyptr }
    var old = *s
    *s = string.alloc(&ac.heap, from, n)
    old.deinit()
}

// Where the `m` bytes at `what` come first in the `n` bytes at `text`, null when they do not: memmem, which Windows has not.
fn ui_combobox_find(anyptr text, int n, anyptr what, int m):anyptr {
    if m == 0 { return text }
    var first = *(what as ptr<u8>) as i32
    var end = text as int + n - m + 1
    var at = text
    for (at as int) < end {
        at = libc.memchr(at, first, (end - at as int) as u64)
        if at == null || libc.memcmp(at, what, m as u64) == 0 { return at }
        at = (at as int + 1) as anyptr
    }
    return null
}

// State::collect_matches: collects the options whose text contains the typed text, ignoring case.
fn ui_combobox_state_t.collect(*self, vec<select_option_t> options):void {
    var q = self.query
    ui_combobox_lowercase_into(&self.needle, (&q as anyptr as ptr<vec_t>).data, q.len())
    self.exact = false
    var needle = (&self.needle as anyptr as ptr<vec_t>).data
    var needle_len = self.needle.len()
    var han = ui_combobox_han_run(needle, needle_len)
    // Text of Han characters alone matches as it is.
    var han_only = han[1] > han[0] && han[1] - han[0] == needle_len
    var bounds = ui_combobox_trim(needle, needle_len)
    var trimmed = (needle as int + bounds[0]) as anyptr
    var trimmed_len = bounds[1] - bounds[0]
    var i = 0
    for i < options.len() {
        var label = &options[i].label
        var text = label.ref()
        var len = label.len()
        if han[1] > han[0] && ui_combobox_find(text, len, (needle as int + han[0]) as anyptr, han[1] - han[0]) == null {
            i += 1
            continue
        }
        if !han_only {
            ui_combobox_lowercase_into(&self.lower, text, len)
            var lower = (&self.lower as anyptr as ptr<vec_t>).data
            var lower_len = self.lower.len()
            if lower_len == trimmed_len && (trimmed_len == 0 || libc.memcmp(lower, trimmed, trimmed_len as u64) == 0) { self.exact = true }
            if needle_len > 0 && ui_combobox_find(lower, lower_len, needle, needle_len) == null {
                i += 1
                continue
            }
        } else if len == trimmed_len && libc.memcmp(text, trimmed, len as u64) == 0 {
            self.exact = true
        }
        self.matches.push(i)
        i += 1
    }
}

// lowercase_into: writes the `n` bytes of text at `text` in lowercase to `out`, the leading ASCII
// in one step.
fn ui_combobox_lowercase_into(ptr<vec<u8>> out, anyptr text, int n):void {
    var head = frame_vec_overwrite(out, n)
    var ascii = ui_combobox_ascii_lower_asm(text, n, head)
    frame_vec_truncate(out, ascii)
    var at = ascii
    for at < n {
        var cp = ui_combobox_decode(text, at, n)
        if !text_edit_emit_lower_cp(cp[0], out) { text_edit_push_cp(out, cp[0]) }
        at += cp[1]
    }
}

// The code point at byte `at` of the `n` bytes at `text`, and its length; U+FFFD for a bad byte.
fn ui_combobox_decode(anyptr text, int at, int n):(int, int) {
    var p = (text as int + at) as anyptr as ptr<u8>
    var b0 = *p as int
    if b0 < 128 { return (b0, 1) }
    var len = 0
    var cp = 0
    if b0 >= 194 && b0 <= 223 {
        len = 2
        cp = b0 & 31
    } else if b0 >= 224 && b0 <= 239 {
        len = 3
        cp = b0 & 15
    } else if b0 >= 240 && b0 <= 244 {
        len = 4
        cp = b0 & 7
    } else {
        return (65533, 1)
    }
    if at + len > n { return (65533, 1) }
    var k = 1
    for k < len {
        var b = *((text as int + at + k) as anyptr as ptr<u8>) as int
        if (b & 192) != 128 { return (65533, 1) }
        cp = (cp << 6) | (b & 63)
        k += 1
    }
    return (cp, len)
}

// han_anchor: the byte range of the first run of CJK Unified Ideographs in the `n` bytes at
// `needle`, (0, 0) for none. Lowercasing keeps these characters and makes none from others, so
// text whose lowercase contains the run contains it as it is.
fn ui_combobox_han_run(anyptr needle, int n):(int, int) {
    var at = 0
    var start = -1
    for at < n {
        var cp = ui_combobox_decode(needle, at, n)
        if ui_combobox_is_han(cp[0]) {
            if start < 0 { start = at }
        } else if start >= 0 {
            return (start, at)
        }
        at += cp[1]
    }
    if start < 0 { return (0, 0) }
    return (start, n)
}

// char::is_whitespace
fn ui_combobox_is_space(int cp):bool {
    if cp == 32 || (cp >= 9 && cp <= 13) { return true }
    if cp < 128 { return false }
    return cp == 0x85 || cp == 0xa0 || cp == 0x1680 || (cp >= 0x2000 && cp <= 0x200a) || cp == 0x2028 || cp == 0x2029 || cp == 0x202f || cp == 0x205f || cp == 0x3000
}

// str::trim: the byte range of the `n` bytes at `text` without the whitespace around it.
fn ui_combobox_trim(anyptr text, int n):(int, int) {
    var start = 0
    for start < n {
        var cp = ui_combobox_decode(text, start, n)
        if !ui_combobox_is_space(cp[0]) { break }
        start += cp[1]
    }
    var end = n
    for end > start {
        // The start of the last character.
        var back = end - 1
        for back > start && (*((text as int + back) as anyptr as ptr<u8>) as int & 192) == 128 {
            back -= 1
        }
        var cp = ui_combobox_decode(text, back, n)
        if !ui_combobox_is_space(cp[0]) { break }
        end = back
    }
    return (start, end)
}

// Create's Display: the pattern with `{text}` replaced by the typed text without the spaces
// around it, or the pattern, a space and the text; written into the frame's strings.
fn ui_core_t.combobox_create_text(*self, ptr<ui_combobox_state_t> state):ui_core_range_t {
    var pattern = self.locale.create
    var q = state.query
    var data = (&q as anyptr as ptr<vec_t>).data
    var trimmed = ui_combobox_trim(data, q.len())
    var text = (data as int + trimmed[0]) as anyptr
    var text_len = trimmed[1] - trimmed[0]
    var start = (&self.strings as anyptr as ptr<vec_t>).length
    var p = (&pattern as anyptr as ptr<vec_t>).data
    var marker = '{text}'
    var at = ui_combobox_find(p, pattern.len(), (&marker as anyptr as ptr<vec_t>).data, 6)
    if at != null {
        var before = at as int - p as int
        self.write_bytes(p, before)
        self.write_bytes(text, text_len)
        self.write_bytes((at as int + 6) as anyptr, pattern.len() - before - 6)
    } else {
        [u8; 1] space = [32]
        self.write_bytes(p, pattern.len())
        self.write_bytes(&space[0] as anyptr, 1)
        self.write_bytes(text, text_len)
    }
    return ui_core_range_t{start: start as u32, end: (&self.strings as anyptr as ptr<vec_t>).length as u32}
}

// chip_of: a chosen option in the field, `height` tall, with the button `id` to remove it unless it
// is `locked`. Returns whether the button was clicked.
fn ui_core_t.combobox_chip(*self, u64 id, ui_core_range_t label, f32 height, f32 font, bool locked):bool {
    var response = self.respond(id, !self.disabled)
    var t = &self.theme
    var disabled = self.disabled
    var style = style_row().h_px(height).pl(6.0).pr(4.0).with_gap(2.0).bg(t.muted).rounded(t.radius_sm)
    if locked { style = style.pr(6.0) }
    self.open_plain(style)
    self.text_leaf_range(label, font - 1.0, t.foreground, false)
    if locked {
        self.tree.close()
        return false
    }
    var color = t.muted_foreground
    if response.hovered { color = t.foreground }
    var button = self.icon_leaf(icons.ICON_CLOSE, font - 2.0, color)
    if !disabled {
        self.widget_add(id, button)
        if response.hovered { self.ctx.cursor = CURSOR_POINTER }
    }
    self.tree.close()
    var clear = self.push_text(self.locale.clear)
    var access = self.describe(id, button, ACCESS_ROLE_BUTTON)
    access.label = clear
    access.description = label
    access.disabled = disabled
    return response.clicked && !disabled
}

// panel: the options under the field: the matches when the typed text filters them, else all of
// the options, and after them the row creating the typed text if the state has its text, shown by
// `shown` and taking no input once closed. Returns the row clicked this frame.
fn ui_core_t.combobox_panel(*self, ui_core_response_t response, bool filtered, ptr<ui_combobox_t> c, ptr<ui_combobox_state_t> state, bool moved, bool open, f32 shown):int {
    var options = c.options
    var off_start = c.off_start
    var off_end = c.off_end
    var anchor = response.last_rect
    var width = anchor.w
    var laid = self.ctx.local_rect_of(response.id)
    if laid[0] { width = laid[1].w }
    var t = &self.theme
    var chosen = UI_COMBOBOX_ROW_NONE
    var count = options.len()
    if filtered { count = state.matches.len() }
    var create = state.has_create
    var rows_len = count
    if create { rows_len += 1 }
    var style = self.panel_style(0.0).with_gap(0.0).w_px(width).rounded(t.radius).with_opacity(shown)
    // An option is a row tall, or its text's line if taller.
    var height = t.row_height
    var glyph = self.glyph_height(t.font_size)
    if glyph > height { height = glyph }
    var inert = self.inert_begin(open)
    var layer = self.float_layer_begin(place_below(anchor).following(response.id), style, true)
    var list = self.peek_id(UI_KIND_SCROLL)
    if state.reveal {
        var at = self.ctx.find_scroll_index(list)
        if at >= 0 && self.ctx.scrolls[at].state.viewport > 0.0 {
            var scroll = &self.ctx.scrolls[at].state
            var top = (state.active as f32) * height
            var offset = list_reveal(scroll.offset, scroll.viewport, top, height + 2.0 * (UI_COMBOBOX_PAD as f32))
            // A fling or wheel glide would carry it off.
            if offset != scroll.offset {
                scroll.offset = offset
                self.ctx.stop_scrolling(list)
            }
            state.reveal = false
        }
    }
    var tallest = t.taller_rows(UI_COMBOBOX_LIST_MAX as f32)
    var area = self.scroll()
    area.style_value = style_column().w_fill().max_h(tallest).p(UI_COMBOBOX_PAD as f32).with_gap(0.0)
    self.container_begin_at(&area)
    if rows_len == 0 {
        self.open_plain(style_row().w_fill().py(12.0).center())
        self.widget_text(self.locale.no_results).text_sm().muted().show()
        self.tree.close()
    }
    var rows_id = ui_core_with_str(list, 'rows')
    var rows = self.begin_culled(rows_id, height)
    // The highlight follows the active row by its key, sliding between rows.
    var active = false
    var key = 0 as u64
    if state.active < count {
        var i = state.active
        if filtered { i = state.matches[state.active] }
        active = !self.is_off(off_start, off_end, i)
        key = i as u64
    } else if state.active == count && create {
        // The creating row's key, which no option's index is.
        active = true
        key = options.len() as u64
    }
    var rect = render.rect_t{}
    var placed = false
    if active {
        var column = self.ctx.full_rect_of(rows_id)
        if column[0] {
            rect = render.rect_new(0.0, (state.active as f32) * height, column[1].w, height)
            placed = true
        } else {
            // The column's width is known once it has been laid out.
            self.ctx.focus.settle = true
        }
    }
    self.indicator_show(rows_id, active && placed, key, rect)
    var n = 0
    for n < rows_len {
        // Ui::culled_row for each row: those neither active nor near view are skipped in one scan.
        var stop = rows_len
        if state.active >= n && state.active < rows_len { stop = state.active }
        var next = select_cull_next_asm(n, stop, height, rows.window_top, rows.window_bottom)
        rows.skipped += next - n
        rows.next = next
        if next >= rows_len { break }
        n = next
        if !self.culled_row(&rows, n == state.active) {
            n += 1
            continue
        }
        if n == count && create {
            // The row after the options is under a key no option has.
            self.key_enter(options.len() as u64)
            var made = self.combobox_option(state.create, false)
            self.key_leave()
            self.set_position(n)
            if made.clicked { chosen = UI_COMBOBOX_ROW_CREATE }
            if made.hovered && moved { state.active = n }
            n += 1
            continue
        }
        var i = n
        if filtered { i = state.matches[n] }
        var text = self.push_text(options[i].label)
        var outer = self.disabled
        self.disabled = self.disabled || self.is_off(off_start, off_end, i)
        self.key_enter(i as u64)
        var row = self.combobox_option(text, ui_combobox_is_chosen(c, options[i].value))
        self.key_leave()
        self.disabled = outer
        self.set_position(n)
        if row.clicked { chosen = i }
        if row.hovered && moved { state.active = n }
        n += 1
    }
    self.end_culled(rows)
    self.container_end()
    self.float_layer_end()
    self.inert_end(&inert)
    if !open { return UI_COMBOBOX_ROW_NONE }
    self.describe(layer.id, layer.node, ACCESS_ROLE_LIST_BOX)
    self.set_size(rows_len)
    return chosen
}

// Whether the option of `value` is chosen.
fn ui_combobox_is_chosen(ptr<ui_combobox_t> c, int value):bool {
    if c.multiple { return ui_combobox_index_of(*c.many, value) >= 0 }
    return *c.one == value
}

// option: a row of the list, with a check when `selected`.
fn ui_core_t.combobox_option(*self, ui_core_range_t text, bool selected):ui_core_response_t {
    var id = self.next_id(UI_KIND_BUTTON)
    var response = self.respond(id, !self.disabled)
    var t = &self.theme
    var disabled = self.disabled
    var node = self.open_plain(style_item(*t, 0.0).dimmed(*t, disabled))
    if !disabled { self.widget_add(id, node) }
    self.text_leaf_range(text, t.font_size, t.foreground, false)
    self.nested_enter(id)
    self.spacer()
    if selected { self.check_mark() }
    self.nested_leave()
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_LIST_BOX_OPTION)
    access.label = text
    access.set_selected(selected)
    access.disabled = disabled
    return response
}

// ---------------------------------------------------------------------------
// The per-label scan, in x-mode asm
// ---------------------------------------------------------------------------

// lowercase_into's ASCII head: copies the `n` bytes at `src` to `dst`, A-Z lowercased, up to the
// first byte that is not ASCII. Returns how many it copied. Words of 8 bytes first: 0x3f and 0x25 more carry a byte
// from 'A' on and one beyond 'Z' into its high bit, so that only the capitals have the two differ.
pub asm ui_combobox_ascii_lower_asm(anyptr src, int n, anyptr dst):int {
    i64 i = 0
    i64 words = SHR n, 3
    words = SHL words, 3
    u64 high = 0x8080808080808080
    u64 from_a = 0x3f3f3f3f3f3f3f3f
    u64 past_z = 0x2525252525252525
next_word:
    BGE i, words, next_byte
    u64 x = LD [src + i]
    u64 other = AND x, high
    BNE other, 0, next_byte
    u64 a = ADD x, from_a
    u64 z = ADD x, past_z
    a = XOR a, z
    a = AND a, high
    a = SHR a, 2
    x = OR x, a
    [dst + i] = ST x
    i = ADD i, 8
    JMP next_word
next_byte:
    BGE i, n, done
    u8 b = LD [src + i]
    i64 w = UEXT b
    BGE w, 128, done
    BLT w, 65, store
    BGT w, 90, store
    w = ADD w, 32
store:
    u8 o = TRUNC w
    [dst + i] = ST o
    i = ADD i, 1
    JMP next_byte
done:
    RET i
}
