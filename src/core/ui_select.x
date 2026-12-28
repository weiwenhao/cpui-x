mod core

import libc
import reflect.{vec_t}
import cpui.src.font.{font_ui}
import cpui.src.simd

// Port of crates/cpui/src/ui/select.rs: a button that lists its options under it to choose one.
// Rust's value type V is generic; here an option is an int value and its text, as Rust's
// (V, T) pair, and the select binds a ptr<int> as Rust binds &mut V.

// select.rs CHEVRON: size of the arrow at the end of the field.
pub const UI_SELECT_CHEVRON_W = 10.0
pub const UI_SELECT_CHEVRON_H = 6.0

// An option of a select or combobox: Rust's (V, T) pair.
pub type select_option_t = struct {
    int value
    string label
}

pub fn select_option(int value, string label):select_option_t {
    return select_option_t{value: value, label: label}
}

// select.rs Select, as Ui::select's Element sets it up.
pub type ui_select_t = struct {
    ptr<ui_core_t> ui
    ptr<int> value
    vec<select_option_t> options
    sizing_t width
    bool has_width
    int size
    // The run of Context::disabled_items noted by disabled_options.
    u32 off_start
    u32 off_end
    ui_element_t el
}

// Ui::select (`select` is a keyword in nax, so the method is select_box): a select showing the option whose value equals `*value`. Pressing it lists the
// options to choose from, and letting go on one, with the button held down since the press,
// chooses it, while a click leaves the list open. While focused, Up and Down change the choice.
// The default width fits the longest option. Place it with .show(), .response() or .changed().
pub fn ui_core_t.select_box(*self, ptr<int> value, vec<select_option_t> options):ui_select_t {
    return ui_select_t{ui: self, value: value, options: options, size: UI_SIZE_MEDIUM}
}

// Disables the options of these values: they are dimmed, cannot be chosen, and the arrow keys
// pass over them. The app may still choose one of them.
pub fn ui_select_t.disabled_options(self, vec<int> values):ui_select_t {
    var s = self
    var off = s.ui.note_off_records(select_options_data(&s.options), @sizeof(select_option_t), @offsetof(select_option_t, value), s.options.len(), values)
    s.off_start = off[0]
    s.off_end = off[1]
    return s
}

// The width; a fixed sizing is a fixed width.
pub fn ui_select_t.w(self, sizing_t width):ui_select_t {
    var s = self
    s.width = width
    s.has_width = true
    return s
}

// Takes the remaining width.
pub fn ui_select_t.w_fill(self):ui_select_t {
    return self.w(sizing_fill())
}

// The theme's small control height and note font size.
pub fn ui_select_t.small(self):ui_select_t {
    var s = self
    s.size = UI_SIZE_SMALL
    return s
}

// The theme's large control height.
pub fn ui_select_t.large(self):ui_select_t {
    var s = self
    s.size = UI_SIZE_LARGE
    return s
}

@ui_element(ui_select_t, self, select_show)

// Widget::show for Select.
fn ui_core_t.select_show(*self, ptr<ui_select_t> s):ui_core_response_t {
    self.ctx.composite = true
    var options = s.options
    var len = options.len()
    var arrows = input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN)
    var button = self.popup_button(keyset_activate() | arrows, true)
    var t = &self.theme
    var current = select_position(options, *s.value)
    // Closed, the arrows step through the options.
    if button.focused && !button.open && len > 0 {
        var choice = self.arrow_choice(KEY_UP, KEY_DOWN, false, 0, 0, current, len, s.off_start, s.off_end)
        current = choice[0]
        button.response.changed = button.response.changed || choice[1]
        if current >= 0 && choice[1] { *s.value = options[current].value }
    }

    var px = ui_size_padding(s.size, *t) * 12.0 / 14.0
    var gap = 8.0 as f32
    var font = ui_size_font(s.size, *t)
    var width = s.width
    if !s.has_width {
        var widest = self.widest(button.response.id, options, font)
        // Two gaps around the flexible space, plus 1 px of border per side.
        width = sizing_fixed(widest + 2.0 * px + 2.0 * gap + (UI_SELECT_CHEVRON_W as f32) + 2.0)
    }
    var node = self.popup_button_box_begin(&button, popup_button_box_t{width: width, height: ui_size_height(s.size, *t), px: px, gap: gap})
    var shown_node = 0 as u32
    if current >= 0 {
        shown_node = self.select_text_node(self.widget_text(options[current].label).text_px(font).text_color(t.foreground).truncate())
    } else {
        shown_node = self.select_text_node(self.widget_text('').text_px(font).truncate())
    }
    self.spacer()
    self.select_chevron()
    self.popup_button_box_end()
    var shown = self.text_of(shown_node)

    if button.open { self.ctx.claim_keys(arrows) }
    // The arrows move focus into the list, so Escape brings it back.
    self.popup_dismiss(&button, true)
    var list = ui_core_with_str(button.response.id, 'options')
    var open = button.open
    var shown_by = self.float_shown(list, open)
    if shown_by > 0.0 {
        var anchor = button.response.last_rect
        var width_px = anchor.w
        var laid = self.ctx.local_rect_of(button.id)
        if laid[0] { width_px = laid[1].w }
        var chosen = -1
        var place = place_below(anchor).following(button.response.id)
        var style = self.menu_panel_style().w_px(width_px).with_opacity(shown_by)
        // The arrows move focus among the options built, wrapping from the first to the last:
        // those, the chosen one, and the focused one with its neighbours are kept.
        var near = *self.local_mut_pair(list, 'focused', -1)
        var focused = -1
        // An option is a row tall, or its text's line if taller.
        var height = t.row_height
        var glyph = self.glyph_height(t.font_size)
        if glyph > height { height = glyph }
        var inert = self.inert_begin(open)
        var panel = self.menu_panel_begin(place, style, ACCESS_ROLE_LIST_BOX)
        var rows = self.begin_culled(list, height)
        // The first and last the arrows reach, the ones beside the focused one, and the chosen
        // one, in ascending order for the scan.
        [int; 6] kept = [-1, -1, -1, -1, -1, -1]
        kept[0] = self.arrow_first(0, len, s.off_start, s.off_end)
        kept[1] = self.arrow_last(0, len, s.off_start, s.off_end)
        if near >= 0 {
            kept[2] = near
            kept[3] = self.arrow_last(0, near, s.off_start, s.off_end)
            kept[4] = self.arrow_first(near + 1, len, s.off_start, s.off_end)
        }
        kept[5] = current
        var i = 0
        for i < len {
            // Ui::culled_row for each option: the rows neither kept nor near view are skipped
            // in one scan.
            var stop = select_kept_from(&kept, i, len)
            var n = select_cull_next_asm(i, stop, height, rows.window_top, rows.window_bottom)
            rows.skipped += n - i
            rows.next = n
            if n >= len { break }
            i = n
            if !self.culled_row(&rows, n == stop) {
                i += 1
                continue
            }
            var text = self.push_text(options[i].label)
            var row = menu_row(text)
            row.has_checked = true
            row.checked = i == current
            var outer = self.disabled
            self.disabled = self.disabled || self.is_off(s.off_start, s.off_end, i)
            self.key_enter(i as u64)
            var r = self.menu_row(row)
            self.key_leave()
            self.disabled = outer
            self.set_position(i)
            if r.clicked { chosen = i }
            if r.focused { focused = i }
            i += 1
        }
        self.end_culled(rows)
        self.menu_panel_end(&panel)
        self.inert_end(&inert)
        if open {
            self.set_size(len)
            *self.local_mut_pair(list, 'focused', -1) = focused
        }
        if chosen >= 0 && open {
            button.response.changed = chosen != current
            *s.value = options[chosen].value
            self.popup_close(&button)
        }
    }
    self.popup_describe(&button, node, shown, false, ui_core_range_t{})
    return button.response
}

// Text::node: places the text and returns its node.
fn ui_core_t.select_text_node(*self, ui_core_text_t text):u32 {
    var node = self.tree.nodes.len() as u32
    self.text_place(text)
    return node
}

// What select.rs widest keeps under (id, "widest"): the key of the labels it measured, and
// their widest width.
type ui_select_widest_t = struct {
    bool has
    u64 key
    f32 width
}

// select.rs widest: the width of the widest of the labels at `font`, kept under `id` until a
// label or the fonts change: measuring many labels every frame would shape them again once they
// outnumber the line cache. Rust's takes any labels that Display; Nax's takes the options' labels
// (select, combobox), and widest_ends the two ends of a number input.
pub fn ui_core_t.widest(*self, u64 id, vec<select_option_t> options, f32 font):f32 {
    var hash = 0 as u64
    hash = id_add(hash, label_f32_bits(font) as u64)
    hash = select_labels_hash_asm(hash, select_options_data(&options), options.len())
    hash = id_add(hash, self.font_revision())
    var kept = self.local_mut_pair(id, 'widest', ui_select_widest_t{})
    if kept.has && kept.key == hash { return kept.width }
    var width = 0.0 as f32
    var i = 0
    for i < options.len() {
        var range = self.push_text(options[i].label)
        var w = self.measure(range, font)
        if w > width { width = w }
        i += 1
    }
    kept.has = true
    kept.key = hash
    kept.width = width
    return width
}

// select.rs widest over number.rs's two ends (End's Display, written out as text).
pub fn ui_core_t.widest_ends(*self, u64 id, ptr<ui_number_text_t> lo, ptr<ui_number_text_t> hi, f32 font):f32 {
    var hash = 0 as u64
    hash = id_add(hash, label_f32_bits(font) as u64)
    hash = select_bytes_hash_asm(hash, &lo.bytes[0] as anyptr, lo.len)
    hash = select_bytes_hash_asm(hash, &hi.bytes[0] as anyptr, hi.len)
    hash = id_add(hash, self.font_revision())
    var kept = self.local_mut_pair(id, 'widest', ui_select_widest_t{})
    if kept.has && kept.key == hash { return kept.width }
    var width = self.measure_bytes(&lo.bytes[0] as anyptr, lo.len, font)
    var other = self.measure_bytes(&hi.bytes[0] as anyptr, hi.len, font)
    if other > width { width = other }
    kept.has = true
    kept.key = hash
    kept.width = width
    return width
}

// push_text of `len` bytes at `bytes`, then Ui::measure.
fn ui_core_t.measure_bytes(*self, anyptr bytes, int len, f32 font):f32 {
    var start = self.text_mark()
    if len > 0 { self.write_bytes(bytes, len) }
    return self.measure(ui_core_range_t{start: start, end: self.text_mark()}, font)
}

// select.rs chevron: the arrow at the end of a select or combobox field, a part of the field.
pub fn ui_core_t.select_chevron(*self):void {
    self.canvas(sizing_fixed(UI_SELECT_CHEVRON_W as f32), sizing_fixed(UI_SELECT_CHEVRON_H as f32)).paint(fn(ptr<painter_t> p) {
        var c = p.theme().muted_foreground
        var w = UI_SELECT_CHEVRON_W as f32
        var h = UI_SELECT_CHEVRON_H as f32
        p.line(1.0, 1.0, w / 2.0, h - 1.0, 1.5, c)
        p.line(w / 2.0, h - 1.0, w - 1.0, 1.0, 1.5, c)
    })
    self.part_of_parent()
}

// Ui::measure: the width of the text `range` at `size` in the UI font, rounded up.
pub fn ui_core_t.measure(*self, ui_core_range_t range, f32 size):f32 {
    var m = self.measure_range(font_ui(size), range)
    if m.status != 1 { return 0.0 as f32 }
    return libc.ceilf(m.width)
}

// options.iter().position(|(v, _)| v == value), -1 for None.
pub fn select_position(vec<select_option_t> options, int value):int {
    return select_position_asm(select_options_data(&options), options.len(), value)
}

// The options' array, as `&options[..]`.
pub fn select_options_data(ptr<vec<select_option_t>> options):anyptr {
    return (options as anyptr as ptr<vec_t>).data
}

// The least of the kept rows at or after `from`, or `len`.
fn select_kept_from(ptr<[int; 6]> kept, int from, int len):int {
    var least = len
    var k = 0
    for k < 6 {
        var v = (*kept)[k]
        if v >= from && v < least { least = v }
        k += 1
    }
    return least
}

// ---------------------------------------------------------------------------
// The per-option scans, in x-mode asm
// ---------------------------------------------------------------------------

// options.iter().position(|(v, _)| v == value) over `count` options at `options`.
asm select_position_asm(anyptr options, int count, int value):int {
    i64 stride = MOV @sizeof(select_option_t)
    anyptr p = ADD options, @offsetof(select_option_t, value)
    i64 n = 0
next_option:
    BGE n, count, none
    i64 v = LD [p]
    BEQ v, value, found
    p = ADD p, stride
    n = ADD n, 1
    JMP next_option
found:
    RET n
none:
    i64 missing = 0
    missing = SUB missing, 1
    RET missing
}

// The labels' part of widest's key: for each option, FxHasher::write of its label's bytes
// (8-byte little-endian words, then the bytes left one at a time), then write_u8(0xff).
pub asm select_labels_hash_asm(u64 hash, anyptr options, int count):u64 {
    u64 seed = 0x517cc1b727220a95
    u64 sep = 255
    i64 stride = MOV @sizeof(select_option_t)
    anyptr p = ADD options, @offsetof(select_option_t, label)
    i64 n = 0
next_label:
    BGE n, count, done
    // A string field is its header in place.
    anyptr data = LD [p + @offsetof(vec_t, data)]
    i64 len = LD [p + @offsetof(vec_t, length)]
    i64 words = SAR len, 3
    i64 w = 0
next_word:
    BGE w, words, bytes
    u64 wl = simd.ROTL64 hash, 5
    u64 word = LD [data + w * 8]
    wl = XOR wl, word
    hash = MUL wl, seed
    w = ADD w, 1
    JMP next_word
bytes:
    i64 at = SHL words, 3
next_byte:
    BGE at, len, label_done
    u64 bl = simd.ROTL64 hash, 5
    u8 octet = LD [data + at]
    u64 wide = UEXT octet
    bl = XOR bl, wide
    hash = MUL bl, seed
    at = ADD at, 1
    JMP next_byte
label_done:
    u64 el = simd.ROTL64 hash, 5
    el = XOR el, sep
    hash = MUL el, seed
    p = ADD p, stride
    n = ADD n, 1
    JMP next_label
done:
    RET hash
}

// FxHasher::write of `len` bytes at `data` (8-byte little-endian words, then the bytes left one
// at a time), then write_u8(0xff): one label's part of widest's key.
asm select_bytes_hash_asm(u64 hash, anyptr data, int len):u64 {
    u64 seed = 0x517cc1b727220a95
    u64 sep = 255
    i64 words = SAR len, 3
    i64 w = 0
next_word:
    BGE w, words, bytes
    u64 wl = simd.ROTL64 hash, 5
    u64 word = LD [data + w * 8]
    wl = XOR wl, word
    hash = MUL wl, seed
    w = ADD w, 1
    JMP next_word
bytes:
    i64 at = SHL words, 3
next_byte:
    BGE at, len, done
    u64 bl = simd.ROTL64 hash, 5
    u8 octet = LD [data + at]
    u64 wide = UEXT octet
    bl = XOR bl, wide
    hash = MUL bl, seed
    at = ADD at, 1
    JMP next_byte
done:
    u64 el = simd.ROTL64 hash, 5
    el = XOR el, sep
    hash = MUL el, seed
    RET hash
}

// Ui::culled_row over the rows from `from` up to `stop`, none of them kept: the first whose band
// [n * h, n * h + h) meets the window (top, bottom), or `stop`. The rows before it are skipped.
asm select_cull_next_asm(int from, int stop, f32 h, f32 top, f32 bottom):int {
    i64 n = from
next_row:
    BGE n, stop, done
    f32 nf = SITOF n
    f32 row_top = FMUL nf, h
    f32 row_bottom = FADD row_top, h
    FBGT row_bottom, top, under_top
    JMP skip
under_top:
    FBLT row_top, bottom, done
skip:
    n = ADD n, 1
    JMP next_row
done:
    RET n
}
