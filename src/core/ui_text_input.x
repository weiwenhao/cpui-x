mod core

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{font_mono, font_ui, text_metrics_t}
import cpui.src.icons
import cpui.src.render

// Port of crates/cpui/src/ui/text_input.rs: single-line and multiline text inputs with
// selection, clipboard, caret placement and IME. `text_input` and `textarea` are one widget; a
// multiline input has rows. The application owns the text (`ptr<string>`, Rust's
// `&mut String`); what an input keeps between frames lives in the context, keyed by its id, as
// Rust's Context keeps it: the carets, the undo histories, the wrapped lines of multiline inputs,
// the edits the application asked for, the caret blink and the composition last followed.

// ---------------------------------------------------------------------------
// The context's text input state (Context fields of context.rs)
// ---------------------------------------------------------------------------

// Caret: where a text input left its caret, for the next frame and Ui::text_selection.
pub type ui_text_input_caret_t = struct {
    u64 id
    cursor_t cursor
    // In window logical pixels, one line high, as of the last layout.
    render.rect_t rect
    // The column a run of Up and Down keys keeps, with the cursor that run left.
    bool has_goal
    cursor_t goal_at
    f32 goal_x
    u64 seen
}

// Context::histories entry
pub type ui_text_input_history_t = struct {
    u64 id
    edit_history_t history
    u64 seen
}

// Context::wraps entry (KeptLines): what a multiline input's lines were wrapped from, and them.
pub type ui_text_input_kept_t = struct {
    u64 id
    text_wrap_wrapped_t wrapped
    text_wrap_rows_t lines
    u64 seen
}

// TextRequest: an edit the application asked a text input for.
pub type ui_text_input_request_t = struct {
    u64 id
    // Select, else Replace
    bool is_select
    int start
    int end
    string text
}

// Context::input_highlights entry: bytes of an input's value highlighted in a color.
pub type ui_text_input_highlight_t = struct {
    u32 start
    u32 end
    render.color_t color
}

// element.rs Content::Input: what an input draws. ui_core_content_t.payload is its index in
// Context::text_inputs.contents; the ranges are in Context::strings, input_lines and
// input_highlights.
pub type ui_text_input_content_t = struct {
    ui_core_range_t text
    // The input method's composition in the text, and its segment being converted.
    ui_core_range_t preedit
    ui_core_range_t converting
    // Selected bytes of `text`; empty without a selection.
    ui_core_range_t selection
    // Lines in input_lines: all of them, one for a single-line input. With a `revision` those in view alone, from
    // `first_row` of `rows` on, put there after the layout from the lines kept for the input `kept` (show_input_lines).
    ui_core_range_t lines
    u32 first_row
    u32 rows
    u64 kept
    // Another one for each text and way it is split into lines; 0 when text and lines tell themselves.
    u64 revision
    // Highlights in input_highlights, drawn behind the text.
    ui_core_range_t highlights
    // Caret top left in the text area, after scrolling.
    f32 caret_x
    f32 caret_y
    // Left and up scroll, in logical pixels.
    f32 scroll_x
    f32 scroll_y
    // Baseline distance between lines.
    f32 advance
    f32 size
    bool placeholder
    bool focused
    // Whether the caret shows in this frame: it blinks while the input keeps focus.
    bool caret
    // In the monospace font.
    bool mono
}

// Context's text input fields.
pub type ui_text_inputs_t = struct {
    vec<ui_text_input_caret_t> carets
    vec<ui_text_input_history_t> histories
    vec<ui_text_input_kept_t> wraps
    vec<ui_text_input_request_t> requests
    // The frame the requests were made in: they expire with it.
    u64 requests_frame
    // Byte ranges of input lines in Context::strings, see Content::Input.
    vec<ui_core_range_t> lines
    vec<ui_text_input_highlight_t> highlights
    // The lines of a single-line input, kept to reuse their memory.
    text_wrap_rows_t scratch_lines
    vec<ui_text_input_content_t> contents
    // The inputs a touch long press may select in (Context::editables).
    vec<u64> editables
    // The text shown while an input method composes.
    string composed
    // Followed: the focused input whose caret was last brought into view, and the composition
    // it showed.
    bool followed_set
    u64 followed_input
    string followed_preedit
    int followed_at
    // caret_blink: Blink{id, since}
    bool blink_set
    u64 blink_id
    f64 blink_since
    // reveal_caret: the caret a growing input took out of view, for the area around it.
    bool reveal_set
    u64 reveal_id
    render.rect_t reveal_rect
    // ime: ImeTarget{id, node, caret}
    bool ime_set
    u64 ime_id
    u32 ime_node
    render.rect_t ime_caret
    // The input that showed a composition in the last frame, 0 for none, and whether that was given up in this one.
    u64 ime_composed
    bool ime_abandoned
    // after_layout's ime_area: the caret in the window, while any of it shows.
    bool ime_area_set
    render.rect_t ime_area
    // Context::window_focused, negated so that the zero value is a focused window.
    bool window_unfocused
}

pub fn ui_text_inputs_new():ui_text_inputs_t {
    return ui_text_inputs_t{
        carets: vec<ui_text_input_caret_t>.alloc(&ac.heap, ui_text_input_caret_t{}, 0),
        histories: vec<ui_text_input_history_t>.alloc(&ac.heap, ui_text_input_history_t{}, 0),
        wraps: vec<ui_text_input_kept_t>.alloc(&ac.heap, ui_text_input_kept_t{}, 0),
        requests: vec<ui_text_input_request_t>.alloc(&ac.heap, ui_text_input_request_t{}, 0),
        lines: vec<ui_core_range_t>.alloc(&ac.heap, ui_core_range_t{}, 0),
        highlights: vec<ui_text_input_highlight_t>.alloc(&ac.heap, ui_text_input_highlight_t{}, 0),
        scratch_lines: text_wrap_rows_new(),
        contents: vec<ui_text_input_content_t>.alloc(&ac.heap, ui_text_input_content_t{}, 0),
        editables: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        composed: '',
        followed_preedit: '',
    }
}

// Context::build's clears of input_lines, input_highlights, editables and the inputs' contents.
pub fn ui_text_inputs_t.clear_build(*self):void {
    frame_vec_clear(&self.lines)
    frame_vec_clear(&self.highlights)
    frame_vec_clear(&self.contents)
    frame_vec_clear(&self.editables)
    // Context::reset_pass: the IME target is found anew.
    self.ime_set = false
}

fn context_core_t.ime_abandon(*self):void {
    self.input.set_preedit('')
    self.input.has_preedit_cursor = false
    self.text_inputs.ime_abandoned = true
}

// Whether the input method is to begin anew: what it composes was given up, or is not of the input that has the focus now.
// Not all systems end a composition when the pointer goes down, and it would go on in the other input.
pub fn context_core_t.ime_restarts(*self):bool {
    var st = &self.text_inputs
    if st.ime_set && self.input.preedit.len() > 0 && st.ime_composed != 0 && st.ime_composed != st.ime_id { self.ime_abandon() }
    var restarts = st.ime_set && st.ime_abandoned
    st.ime_abandoned = false
    st.ime_composed = 0
    if st.ime_set && self.input.preedit.len() > 0 { st.ime_composed = st.ime_id }
    return restarts
}

fn ui_text_inputs_t.caret_index(*self, u64 id):int {
    for var i = 0; i < self.carets.len(); i += 1 {
        if self.carets[i].id == id { return i }
    }
    return -1
}

fn ui_text_inputs_t.history_index(*self, u64 id):int {
    for var i = 0; i < self.histories.len(); i += 1 {
        if self.histories[i].id == id { return i }
    }
    return -1
}

fn ui_text_inputs_t.wrap_index(*self, u64 id):int {
    for var i = 0; i < self.wraps.len(); i += 1 {
        if self.wraps[i].id == id { return i }
    }
    return -1
}

// Context::after_layout's retain of carets, histories and wraps not seen in `frame`, and of the
// input followed, gone or without the focus.
pub fn ui_text_inputs_t.retain(*self, u64 frame, bool has_focus, u64 focus):void {
    var kept = 0
    for var i = 0; i < self.carets.len(); i += 1 {
        if self.carets[i].seen == frame {
            if kept != i { self.carets[kept] = self.carets[i] }
            kept += 1
        }
    }
    frame_vec_truncate(&self.carets, kept)
    // Gone or without the focus, an input shows its caret again when it next has it.
    if self.followed_set && !(has_focus && focus == self.followed_input && self.caret_index(focus) >= 0) {
        self.followed_set = false
    }
    kept = 0
    for var i = 0; i < self.histories.len(); i += 1 {
        if self.histories[i].seen == frame {
            if kept != i { self.histories[kept] = self.histories[i] }
            kept += 1
        } else {
            self.histories[i].history.deinit()
        }
    }
    frame_vec_truncate(&self.histories, kept)
    kept = 0
    for var i = 0; i < self.wraps.len(); i += 1 {
        if self.wraps[i].seen == frame {
            if kept != i { self.wraps[kept] = self.wraps[i] }
            kept += 1
        } else {
            self.wraps[i].wrapped.deinit()
            self.wraps[i].lines.deinit()
        }
    }
    frame_vec_truncate(&self.wraps, kept)
}

// after_layout's text input part: the caret a growing input took out of view is revealed in the
// scroll areas around it, and the input method gets the focused input's caret in the window,
// while what contains the input shows any of it.
pub fn ui_core_t.ui_text_input_after_layout(*self):void {
    var st = &self.ctx.text_inputs
    if st.reveal_set {
        st.reveal_set = false
        for var wi = 0; wi < self.widgets.len(); wi += 1 {
            if self.widgets[wi].id == st.reveal_id {
                self.ctx.reveal_rect(self.widgets[wi].node, st.reveal_rect, false)
                break
            }
        }
    }
    st.ime_area_set = false
    if !st.ime_set { return }
    var i = st.ime_node as int
    if i >= self.tree.nodes.len() || i >= self.layout_clips.len() { return }
    var node = &self.tree.nodes[i]
    var x = node.rect.x + node.style.padding.left + st.ime_caret.x
    var y = node.rect.y + node.style.padding.top + st.ime_caret.y
    var caret = render.rect_new(x, y, st.ime_caret.w, st.ime_caret.h)
    if self.tree.transforms.len() > 0 { caret = self.tree.transforms[i].rect(caret) }
    var visible = self.layout_clips[i].intersect(caret)
    if visible.w > (0.0 as f32) && visible.h > (0.0 as f32) {
        st.ime_area_set = true
        st.ime_area = caret
    }
}

// The lines in view of the inputs that keep theirs, once it is known where the inputs are: a long text has many more.
fn ui_core_t.show_input_lines(*self):void {
    var st = &self.ctx.text_inputs
    var i = 0
    var shown = 0
    for i < st.contents.len() {
        if st.contents[i].revision != 0 { shown += 1 }
        i += 1
    }
    i = 0
    for shown > 0 && i < self.elements.len() {
        var el = &self.elements[i]
        i += 1
        if el.kind != UI_CORE_CONTENT_INPUT { continue }
        var c = &st.contents[el.payload as int]
        if c.revision == 0 { continue }
        shown -= 1
        var at = st.wrap_index(c.kept)
        if at < 0 { continue }
        var lines = &st.wraps[at].lines
        var node = &self.tree.nodes[i - 1]
        var inner = node.content_in(node.rect)
        var from = 0
        var to = lines.len()
        if self.tree.transforms.len() == 0 && c.advance > 0.0 as f32 {
            var area = self.layout_clips[i - 1].intersect(inner)
            var first = (area.y - inner.y + c.scroll_y) / c.advance
            var last = (area.y + area.h - inner.y + c.scroll_y) / c.advance
            // One more at each end for the part of a line, and one for rounding.
            if first > 2.0 as f32 { from = first as int - 2 }
            if last + 3.0 as f32 < to as f32 { to = last as int + 3 }
            if to < 0 { to = 0 }
            if from > to { from = to }
        }
        var start = c.text.start
        c.lines.start = st.lines.len() as u32
        c.first_row = from as u32
        for from < to {
            var line = lines.at(from)
            st.lines.push(ui_core_range_t{start: start + (line.start as u32), end: start + (line.end as u32)})
            from += 1
        }
        c.lines.end = st.lines.len() as u32
    }
}

// The end of a frame: the requests that did not arrive expire with it.
pub fn ui_text_inputs_t.end_frame(*self):void {
    for var i = 0; i < self.requests.len(); i += 1 {
        self.requests[i].text.deinit()
    }
    frame_vec_clear(&self.requests)
}

// Context::histories.entry(id).or_insert_with(|| (History::default(), frame)).
fn ui_core_t.ui_text_input_history(*self, u64 id):ptr<edit_history_t> {
    var st = &self.ctx.text_inputs
    var at = st.history_index(id)
    if at < 0 {
        st.histories.push(ui_text_input_history_t{id: id, history: edit_history_new(), seen: self.ctx.frames})
        at = st.histories.len() - 1
    }
    return &st.histories[at].history
}

fn ui_core_t.ui_text_input_history_index(*self, u64 id):int {
    return self.ctx.text_inputs.history_index(id)
}

// Context::set_window_focused: whether the window has the keyboard. A window in the back shows no
// caret, and keeps no press it never saw the end of (Context::cancel_pointer, its press state).
pub fn context_core_t.set_window_focused(*self, bool focused):void {
    self.text_inputs.window_unfocused = !focused
    if !focused {
        self.input.pressed = false
        self.input.released = false
        self.input.down = false
        self.has_active = false
        self.active = 0
        self.has_touched = false
        self.touched = 0
    }
}

pub fn context_core_t.window_focused(*self):bool { return !self.text_inputs.window_unfocused }

// BLINK: how long the caret shows, and then hides, while the input keeps focus (seconds).
const UI_TEXT_INPUT_BLINK_MS = 530

// Context::blink_caret: keeps the caret of the focused input `id` blinking, showing it from the
// start when another input's caret blinked before.
pub fn context_core_t.blink_caret(*self, u64 id):void {
    if !self.text_inputs.blink_set || self.text_inputs.blink_id != id { self.restart_caret(id) }
}

// Context::restart_caret: shows the caret of `id` again from the start of its shown half.
pub fn context_core_t.restart_caret(*self, u64 id):void {
    self.text_inputs.blink_set = true
    self.text_inputs.blink_id = id
    self.text_inputs.blink_since = self.last_time
}

// Context::end_caret: stops the caret of `id` blinking.
pub fn context_core_t.end_caret(*self, u64 id):void {
    if self.text_inputs.blink_set && self.text_inputs.blink_id == id { self.text_inputs.blink_set = false }
}

fn context_core_t.caret_elapsed_ms(*self):i64 {
    var elapsed = self.last_time - self.text_inputs.blink_since
    if elapsed < 0.0 { elapsed = 0.0 }
    return (elapsed * 1000.0) as i64
}

// Context::caret_shown: whether the focused input shows its caret now.
pub fn context_core_t.caret_shown(*self):bool {
    if !self.text_inputs.blink_set { return false }
    return (self.caret_elapsed_ms() / UI_TEXT_INPUT_BLINK_MS) % 2 == 0
}

// Context::caret_next: when the focused input's caret next shows or hides.
pub fn context_core_t.caret_next(*self):(bool, f64) {
    if !self.text_inputs.blink_set { return (false, 0.0) }
    var left = UI_TEXT_INPUT_BLINK_MS - self.caret_elapsed_ms() % UI_TEXT_INPUT_BLINK_MS
    return (true, self.last_time + (left as f64) / 1000.0)
}

// Id::with(&str): the string's bytes, then 0xff, as str's Hash writes them.
fn ui_text_input_id_with(u64 id, string part):u64 {
    var hasher = render.fx_hasher_t{hash: id}
    hasher.write(part.ref(), part.len())
    hasher.write_u8(0xff as u8)
    return hasher.finish()
}

// ---------------------------------------------------------------------------
// TextSelection, replace_text, select_text (Ui methods)
// ---------------------------------------------------------------------------

// TextSelection: a text input's caret and selection, in bytes of its value.
pub type text_selection_t = struct {
    // Where the caret is.
    int caret
    // The other end of the selection; the caret when nothing is selected.
    int anchor
    // The caret's rectangle in window logical pixels, one line high, as of the last layout.
    render.rect_t caret_rect
}

// TextSelection::range: the selected bytes, from the start.
pub fn text_selection_t.range(self):(int, int) {
    if self.caret < self.anchor { return (self.caret, self.anchor) }
    return (self.anchor, self.caret)
}

// Ui::text_selection: the caret and selection of the text input of `input`, as it left them this
// pass or the last; (false, ..) for another widget or one not built yet.
pub fn ui_core_t.text_selection(*self, ui_core_response_t input):(bool, text_selection_t) {
    var st = &self.ctx.text_inputs
    var at = st.caret_index(input.id)
    if at < 0 { return (false, text_selection_t{}) }
    var caret = st.carets[at]
    return (true, text_selection_t{caret: caret.cursor.caret, anchor: caret.cursor.anchor, caret_rect: caret.rect})
}

// Ui::replace_text: replaces the bytes `start..end` of the text input of `input` with `text`, and
// puts the caret after it, as typing does. Each replacement is an undo step of its own, and does
// not focus the input. It takes effect this frame, also on an input already built this pass.
pub fn ui_core_t.replace_text(*self, ui_core_response_t input, int start, int end, string text):void {
    self.ui_text_input_request(ui_text_input_request_t{id: input.id, start: start, end: end, text: string.alloc(&ac.heap, text.ref(), text.len())})
}

// Ui::select_text: selects the bytes `start..end` of the text input of `input`, with the caret at
// its end; an empty range puts the caret there. It does not focus the input.
pub fn ui_core_t.select_text(*self, ui_core_response_t input, int start, int end):void {
    self.ui_text_input_request(ui_text_input_request_t{id: input.id, is_select: true, start: start, end: end, text: ''})
}

// Ui::request_text
fn ui_core_t.ui_text_input_request(*self, ui_text_input_request_t request):void {
    var st = &self.ctx.text_inputs
    // Requests that did not arrive expired with their frame (Context::run_passes' clear).
    if st.requests.len() > 0 && st.requests_frame != self.ui_text_input_frame_mark() { st.end_frame() }
    st.requests_frame = self.ui_text_input_frame_mark()
    st.requests.push(request)
    // The input may be built already: build again to apply it this frame.
    self.ctx.focus.settle = true
}

// What tells one frame from the next: the time it began at, and the passes before it.
fn ui_core_t.ui_text_input_frame_mark(*self):u64 {
    var t = self.ctx.last_time
    return *(&t as anyptr as ptr<u64>)
}

// ---------------------------------------------------------------------------
// The builder (Ui::text_input, Ui::textarea and Element<TextInput>)
// ---------------------------------------------------------------------------

// TextInput, with Element's own settings: placed by .show(), .response(), .changed() or
// .submitted().
pub type ui_text_input_t = struct {
    ptr<ui_core_t> ui
    ptr<string> value
    ui_core_range_t placeholder_text
    sizing_t width
    bool has_height
    sizing_t height
    bool has_rows
    int rows
    bool has_max_rows
    int max_rows_value
    bool is_mono
    bool is_no_wrap
    bool is_autofocus
    // The editable part of a combobox, which draws the frame: described as the combobox.
    bool is_bare
    // No frame or padding, which the application draws around the input.
    bool is_unframed
    bool is_password
    bool is_revealable
    bool is_read_only
    bool has_max_length
    int max_length_value
    bool has_icon
    icon_source_t icon_value
    bool has_icon_end
    icon_source_t icon_end_value
    bool is_clearable
    int size
    // The narrowest the text may be, in logical pixels.
    f32 min_text
    // In Context::input_highlights.
    u32 highlights_start
    u32 highlights_end
    ui_element_t el
}

// Ui::text_input: a text input editing `value`. It fills the width by default and takes focus on
// click, then typing, IME input and editing keys. Enter in a single line sets `submitted`.
pub fn ui_core_t.text_input(*self, ptr<string> value):ui_text_input_t {
    var at = self.ctx.text_inputs.highlights.len() as u32
    return ui_text_input_t{ui: self, value: value, width: sizing_fill(), size: UI_SIZE_MEDIUM, highlights_start: at, highlights_end: at}
}

// Ui::textarea: three rows of wrapping text, in which Enter starts a new line.
pub fn ui_core_t.textarea(*self, ptr<string> value):ui_text_input_t {
    return self.text_input(value).multiline(3)
}

// Text shown while empty.
pub fn ui_text_input_t.placeholder(self, string text):ui_text_input_t { var b = self; b.placeholder_text = b.ui.push_text(text); return b }
// The width; a plain length is a fixed width.
pub fn ui_text_input_t.w(self, sizing_t width):ui_text_input_t { var b = self; b.width = width; return b }
pub fn ui_text_input_t.w_px(self, f32 width):ui_text_input_t { return self.w(sizing_fixed(width)) }
// Takes the remaining width (the default).
pub fn ui_text_input_t.w_fill(self):ui_text_input_t { return self.w(sizing_fill()) }
// The height of a multiline input, instead of its rows; max_rows no longer applies.
pub fn ui_text_input_t.h(self, sizing_t height):ui_text_input_t { var b = self; b.has_height = true; b.height = height; return b }
pub fn ui_text_input_t.h_px(self, f32 height):ui_text_input_t { return self.h(sizing_fixed(height)) }
// Makes a multiline input take the remaining height.
pub fn ui_text_input_t.h_fill(self):ui_text_input_t { return self.h(sizing_fill()) }
// The theme's small control height and note font size.
pub fn ui_text_input_t.small(self):ui_text_input_t { var b = self; b.size = UI_SIZE_SMALL; return b }
pub fn ui_text_input_t.large(self):ui_text_input_t { var b = self; b.size = UI_SIZE_LARGE; return b }
// pub(crate): the size of the control around it.
pub fn ui_text_input_t.control_size(self, int size):ui_text_input_t { var b = self; b.size = size; return b }
// pub(crate): the narrowest the text may be, as Element::min_text_width.
pub fn ui_text_input_t.min_text_width(self, f32 width):ui_text_input_t { var b = self; b.min_text = width; return b }
// Wraps its text over `rows` rows at least, and Enter starts a new line.
pub fn ui_text_input_t.multiline(self, int rows):ui_text_input_t {
    var b = self
    b.has_rows = true
    b.rows = rows
    if b.rows < 1 { b.rows = 1 }
    return b
}
// A multiline input grows with its text up to `rows` rows, then scrolls.
pub fn ui_text_input_t.max_rows(self, int rows):ui_text_input_t { var b = self; b.has_max_rows = true; b.max_rows_value = rows; return b }
pub fn ui_text_input_t.mono(self):ui_text_input_t { var b = self; b.is_mono = true; return b }
// Keeps lines whole, scrolling across.
pub fn ui_text_input_t.no_wrap(self):ui_text_input_t { var b = self; b.is_no_wrap = true; return b }
// Takes focus when it first appears.
pub fn ui_text_input_t.autofocus(self):ui_text_input_t { var b = self; b.is_autofocus = true; return b }
// pub(super): a placeholder already in Context::strings.
pub fn ui_text_input_t.placeholder_range(self, ui_core_range_t text):ui_text_input_t { var b = self; b.placeholder_text = text; return b }
// pub(super): the editable part of a combobox.
pub fn ui_text_input_t.bare(self):ui_text_input_t { var b = self; b.is_bare = true; b.is_unframed = true; return b }
pub fn ui_text_input_t.unframed(self):ui_text_input_t { var b = self; b.is_unframed = true; return b }
// Shows a dot for each character; never multiline.
pub fn ui_text_input_t.password(self):ui_text_input_t { var b = self; b.is_password = true; return b }
// A password with a button that shows what was typed.
pub fn ui_text_input_t.revealable(self):ui_text_input_t { var b = self; b.is_revealable = true; return b }
pub fn ui_text_input_t.read_only(self):ui_text_input_t { var b = self; b.is_read_only = true; return b }
// At most `length` characters can be typed or pasted.
pub fn ui_text_input_t.max_length(self, int length):ui_text_input_t { var b = self; b.has_max_length = true; b.max_length_value = length; return b }
// An icon before the text: icon_named(icons.ICON_*) or icon_bitmap(bitmap) (impl Into<IconSource>).
pub fn ui_text_input_t.icon(self, icon_source_t icon):ui_text_input_t { var b = self; b.has_icon = true; b.icon_value = icon; return b }
// An icon after the text.
pub fn ui_text_input_t.icon_end(self, icon_source_t icon):ui_text_input_t { var b = self; b.has_icon_end = true; b.icon_end_value = icon; return b }
// A button that clears the text, while there is some.
pub fn ui_text_input_t.clearable(self):ui_text_input_t { var b = self; b.is_clearable = true; return b }
// Highlights the bytes `start..end` of the value in `color`, behind the text.
pub fn ui_text_input_t.highlight(self, int start, int end, render.color_t color):ui_text_input_t {
    var b = self
    var highlights = &b.ui.ctx.text_inputs.highlights
    highlights.push(ui_text_input_highlight_t{start: start as u32, end: end as u32, color: color})
    b.highlights_end = highlights.len() as u32
    return b
}

@ui_element(ui_text_input_t, self, text_input_show)

// TextInput::show, inside Element::place (ui_element.x).
fn ui_core_t.text_input_show(*self, ptr<ui_text_input_t> b):ui_core_response_t {
    return self.ui_text_input_show(*b)
}

// moves_caret: whether `key` moves the caret, which shows it even where the key leaves it.
fn ui_text_input_moves_caret(int key):bool {
    return key == KEY_LEFT || key == KEY_RIGHT || key == KEY_UP || key == KEY_DOWN || key == KEY_WORD_LEFT || key == KEY_WORD_RIGHT || key == KEY_HOME || key == KEY_END
}

// Followed::update: records what `id` shows, and returns whether that calls for bringing its
// caret into view: the focus arrived other than by a press, or the composition changed.
fn context_core_t.ui_text_input_follow(*self, u64 id, string preedit, int at, bool pressed):bool {
    var st = &self.text_inputs
    var arrived = !(st.followed_set && st.followed_input == id) && !pressed
    var same = st.followed_preedit.len() == preedit.len() && ui_text_input_common_prefix(st.followed_preedit.ref(), preedit.ref(), preedit.len()) == preedit.len()
    var composed = !same || st.followed_at != at
    st.followed_set = true
    st.followed_input = id
    st.followed_at = at
    if !same { edit_string_set(&st.followed_preedit, preedit.ref(), preedit.len()) }
    return arrived || composed
}

// ---------------------------------------------------------------------------
// TextInput::show
// ---------------------------------------------------------------------------

fn ui_core_t.ui_text_input_show(*self, ui_text_input_t b):ui_core_response_t {
    self.ctx.composite = true
    var multiline = b.has_rows && !b.is_password
    var id = self.next_id(UI_KIND_INPUT)
    var disabled = self.disabled
    if b.is_autofocus && !disabled {
        var known = self.ctx.full_rect_of(id)
        if !known[0] { self.ctx.request_autofocus(id) }
    }
    var response = self.respond(id, true)
    var theme = &self.theme
    var size = ui_size_font_ref(b.size, theme)
    var face = font_ui(size)
    if b.is_mono { face = font_mono(size) }
    var measured = ui_core_measure_metrics_ref(&self.measure_model, face)
    var metrics = measured[1]
    if !self.has_measure || !measured[0] {
        metrics = text_metrics_t{}
        metrics.ascent = size
    }
    var line = libc.ceilf(metrics.ascent + metrics.descent)
    var pad_x = ui_size_padding_ref(b.size, theme) * (10.0 as f32) / (14.0 as f32)
    var pad_y = (ui_size_height_ref(b.size, theme) - line) / (2.0 as f32)
    if pad_y < 2.0 { pad_y = 2.0 }
    if b.is_unframed {
        pad_x = 0.0
        pad_y = 0.0
    }
    // A height set by the app replaces the growing; a single line has none to set.
    var has_tall = b.has_height && multiline
    var has_max_rows = b.has_max_rows && !has_tall
    // Icons or a clear button move the border to the outer row and drop the side padding.
    var revealable = b.is_password && b.is_revealable
    var grouped = !multiline && (b.has_icon || b.has_icon_end || b.is_clearable || revealable)
    var inset = pad_x
    if grouped { inset = 0.0 }
    var group = ui_text_input_id_with(id, 'group')
    var clear = ui_text_input_id_with(id, 'clear')
    var clear_response = self.respond(clear, false)
    var cleared = b.is_clearable && !b.is_read_only && clear_response.clicked
    var focus_group = false
    if grouped { focus_group = cleared || self.respond(group, false).clicked }
    var clear_hover = grouped && clear_response.hovered
    // Shown as typed while its button is on; hidden again when the input goes away.
    var reveal = ui_text_input_id_with(id, 'reveal')
    var revealed = false
    if revealable {
        var t = self.ctx.toggle(reveal)
        revealed = t[0] && t[1]
    }
    var reveal_clicked = false
    var reveal_hover = false
    if revealable {
        var rr = self.respond(reveal, false)
        reveal_clicked = rr.clicked
        reveal_hover = rr.hovered
    }
    if reveal_clicked { revealed = !revealed }
    if revealable { self.ctx.set_toggle(reveal, revealed, self.frame) }
    focus_group = focus_group || reveal_clicked
    var transform = self.ctx.widget_transform(id)
    var last = self.ctx.local_rect_or(id, response.last_rect)
    var view_w = last.w - (2.0 as f32) * inset
    var view_h = last.h - (2.0 as f32) * pad_y
    // Without a width, a multiline input cannot wrap, nor a focused one show its caret; rebuild
    // after layout.
    if (multiline || b.is_autofocus) && last.w <= 0.0 { self.ctx.relayout = true }

    // Its text scrolls as a scroll area does, down a multiline input, across another, and both
    // ways where lines are kept whole, following the caret when it moves.
    var sideways = multiline && b.is_no_wrap
    var across_id = context_across(id)
    var corner = sideways && self.has_corner(id)
    var state = self.scroll_state(id, corner)
    var x_state = scroll_state_new()
    if sideways { x_state = self.scroll_state(across_id, corner) }
    var offset = state.metrics().offset
    var scroll_x = offset
    var scroll_y = 0.0 as f32
    if multiline {
        scroll_x = 0.0
        if sideways { scroll_x = x_state.metrics().offset }
        scroll_y = offset
    }

    // The text and its caret, as the pointer, touch and keys change them this frame.
    var st = &self.ctx.text_inputs
    var ci = st.caret_index(id)
    var kept = ci >= 0
    var kept_cursor = cursor_t{}
    var stored_goal = false
    var goal_at = cursor_t{}
    var goal_x = 0.0 as f32
    if kept {
        kept_cursor = st.carets[ci].cursor
        stored_goal = st.carets[ci].has_goal
        goal_at = st.carets[ci].goal_at
        goal_x = st.carets[ci].goal_x
    }
    // A single line takes the lines kept for single lines (mem::take: they come back with the
    // element, and nothing else uses them meanwhile).
    var lines = st.scratch_lines
    var wrapped = text_wrap_wrapped_t{}
    if multiline {
        var wi = st.wrap_index(id)
        if wi >= 0 {
            wrapped = st.wraps[wi].wrapped
            lines = st.wraps[wi].lines
            // ctx.wraps.remove(&id): the entry goes back with the element.
            var n = st.wraps.len()
            if wi != n - 1 { st.wraps[wi] = st.wraps[n - 1] }
            frame_vec_truncate(&st.wraps, n - 1)
        } else {
            wrapped = text_wrap_wrapped_new()
            lines = text_wrap_rows_new()
        }
    }
    var value = b.value
    var cursor = cursor_at((*value).len())
    if kept { cursor = kept_cursor.clamp(*value) }
    // A vertical run keeps its column only while the caret stays where that run left it.
    var has_goal = stored_goal && goal_at.same(cursor)
    var before = cursor
    // The text shown while an input method composes.
    var composed = st.composed
    st.composed = ''
    var advance = line
    if multiline { advance = line_advance(line, size) }
    var wrap = ui_text_input_inf()
    if last.w > 0.0 && !b.is_no_wrap {
        wrap = view_w
        if wrap < 1.0 { wrap = 1.0 }
    }
    var editor = ui_text_input_editor_t{
        id: id,
        value: value,
        cursor: cursor,
        has_goal: has_goal,
        goal: goal_x,
        lines: lines,
        wrapped: wrapped,
        layout: ui_text_input_layout_t{ui: self, size: size, advance: advance, area_width: view_w, password: b.is_password && !revealed, mono: b.is_mono},
        has_wrap: multiline,
        wrap: wrap,
        multiline: multiline,
        across: !multiline || b.is_no_wrap,
        read_only: b.is_read_only,
        has_max_length: b.has_max_length,
        max_length: b.max_length_value,
    }
    var hi = st.history_index(id)
    if hi >= 0 { st.histories[hi].seen = self.ctx.frames }
    var (is_set, given) = self.ctx.take_access_value(id)
    if is_set && !b.is_read_only {
        if editor.set(self, given) { response.changed = true }
    }
    given.deinit()
    if cleared && (*editor.value).len() > 0 {
        editor.replace(self, 0, (*editor.value).len(), null, 0, EDIT_JOIN_NEVER)
        response.changed = true
    }
    // Edits the app asked for, in order, each replacement an undo step of its own.
    st = &self.ctx.text_inputs
    if st.requests.len() > 0 && st.requests_frame != self.ui_text_input_frame_mark() { st.end_frame() }
    var ri = 0
    for ri < st.requests.len() {
        if st.requests[ri].id != id {
            ri += 1
            continue
        }
        var request = st.requests[ri]
        var rn = st.requests.len()
        var rk = ri
        for rk + 1 < rn {
            st.requests[rk] = st.requests[rk + 1]
            rk += 1
        }
        frame_vec_truncate(&st.requests, rn - 1)
        // Inside the text, and on its characters' boundaries.
        var within = cursor_span(request.start, request.end).clamp(*editor.value)
        if request.is_select {
            editor.cursor = within
            editor.has_goal = false
        } else {
            var range = within.selection()
            editor.replace(self, range[0], range[1], request.text.ref(), request.text.len(), EDIT_JOIN_NEVER)
            response.changed = true
        }
        request.text.deinit()
        st = &self.ctx.text_inputs
    }
    if focus_group && !disabled {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = id
        self.ctx.focus_claimed = true
    }
    editor.relayout()
    var has_pointer = self.ctx.input.has_pointer
    var at_text = transform.inverse_point(self.ctx.input.pointer_x, self.ctx.input.pointer_y)
    var text_x = at_text[0] - last.x - inset + scroll_x
    var text_y = at_text[1] - last.y - pad_y + scroll_y
    if has_pointer && !disabled {
        // A click in an input abandons what is composed, in this one or in another: it was for the old caret.
        if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == id && self.ctx.input.preedit.len() > 0 { self.ctx.ime_abandon() }
        editor.pointer(self, id, text_x, text_y)
    }
    if has_pointer && response.secondary_clicked { editor.secondary(self, id, text_x, text_y) }
    // Text dropped from another program goes in where it is dropped, as one undo step.
    if !disabled && !b.is_read_only && response.hovered && has_pointer && self.ctx.input.has_dropped_text {
        if editor.drop_text(self, id, text_x, text_y, self.ctx.input.dropped_text) { response.changed = true }
    }
    st = &self.ctx.text_inputs
    if !disabled { st.editables.push(id) }
    var touch = &self.ctx.touch
    if touch.has_long_press && touch.long_press == id && has_pointer { editor.long_press(self, id, text_x, text_y) }
    var focused = self.ctx.focus.focus_set && self.ctx.focus.focus == id && !disabled
    if focused && touch.has_owner && touch.owner == id {
        editor.touch(self, touch.drag_x - last.x - inset + scroll_x, touch.drag_y - last.y - pad_y + scroll_y)
    }
    var command = self.take_edit_command(id)
    if command >= 0 { editor.command(self, command, &response) }
    if focused { self.ctx.claim_keys(keyset_editing()) }
    if self.ctx.has_tabbed && self.ctx.tabbed == id {
        self.ctx.has_tabbed = false
        // Tabbed into, one line is replaced by what is typed next; many keep their caret.
        if !multiline {
            editor.cursor = cursor_all(*editor.value)
            editor.has_goal = false
        }
    }
    if focused {
        // No key runs while the OS IME has an active composition: the IME consumes them.
        if self.ctx.input.preedit.len() > 0 { frame_vec_clear(self.ctx.input.widget_keys_mut()) }
        editor.keys(self, &response)
    }
    if (self.ctx.has_secondary && self.ctx.secondary == id) || (self.popup.has_text_menu && self.popup.text_menu.target == id) {
        self.popup.has_text_menu = true
        self.popup.text_menu = text_menu_input(id, editor.commands(), self.theme)
    }

    var caret_cursor = editor.cursor
    var filled = (*editor.value).len() > 0
    // Assistive technology reads what is committed, not the composition.
    var has_committed = false
    var committed = ui_core_range_t{}
    var composing = false
    var composition = ui_text_input_composition_t{}
    if focused && !b.is_read_only && self.ctx.input.preedit.len() > 0 {
        var from = self.text_mark()
        if editor.layout.password {
            var header = vec_t{}
            var dots = ui_text_input_masked(&header, *editor.value)
            self.write_bytes(dots[0].ref(), dots[0].len())
            if dots[1] { dots[0].deinit() }
        } else {
            self.write_bytes((*editor.value).ref(), (*editor.value).len())
        }
        has_committed = true
        committed = ui_core_range_t{start: from, end: self.text_mark()}
        var preedit = self.ctx.input.preedit
        composition = editor.compose(&composed, preedit, self.ctx.input.has_preedit_cursor, self.ctx.input.preedit_start, self.ctx.input.preedit_end, &self.ctx.text_inputs.highlights, b.highlights_start as int, b.highlights_end as int)
        composing = true
    }
    // The caret blinks while focus stays, and shows at once when it moves, the input is pressed,
    // its text changes or a composition starts or ends.
    st = &self.ctx.text_inputs
    var blinking = focused && !st.window_unfocused
    // A composition shows the caret throughout: the input method sends the frames.
    var was_composing = st.followed_preedit.len() > 0
    if blinking {
        var again = composing != was_composing || response.pressed || response.changed || (kept && !kept_cursor.same(caret_cursor))
        if again { self.ctx.restart_caret(id) } else { self.ctx.blink_caret(id) }
        if !composing {
            var next = self.ctx.caret_next()
            if next[0] { self.ctx.wake_at(next[1]) }
        }
    } else {
        self.ctx.end_caret(id)
    }
    var caret_shown = blinking && (composing || self.ctx.caret_shown())
    var caret_point = editor.caret_point()
    // A growing input is as tall as its text, up to its limit, and does not scroll until then.
    var rows = 1
    if multiline { rows = b.rows }
    var fits = false
    if multiline && has_max_rows {
        var count = editor.lines.len()
        var most = b.max_rows_value
        if most < b.rows { most = b.rows }
        var shown_rows = count
        if shown_rows < b.rows { shown_rows = b.rows }
        if shown_rows > most { shown_rows = most }
        rows = shown_rows
        view_h = line + advance * ((shown_rows - 1) as f32)
        fits = count <= shown_rows
    }
    // The caret comes into view when it moves, its keys are pressed, the text or a composition
    // changes, or the focus arrives by other than a press.
    var steered = false
    if focused {
        var keys = self.ctx.input.widget_keys()
        for var ki = 0; ki < keys.len(); ki += 1 {
            if ui_text_input_moves_caret(keys[ki]) { steered = true }
        }
    }
    var shown_preedit = ''
    var shown_at = 0
    if composing {
        shown_preedit = self.ctx.input.preedit
        shown_at = composition.converting_end
    }
    var pressing = self.ctx.input.pressed || self.ctx.input.down || self.ctx.input.released
    var pressed = pressing || self.ctx.input.secondary
    var followed = focused && last.w > 0.0 && self.ctx.ui_text_input_follow(id, shown_preedit, shown_at, pressed)
    var moved = response.changed || steered || followed || (kept && !caret_cursor.same(before))
    if moved {
        var to = editor.scroll_to(caret_point[0], caret_point[1], scroll_x, scroll_y, view_w, view_h, line)
        scroll_x = to[0]
        scroll_y = to[1]
    }
    if fits { scroll_y = 0.0 }
    if moved || fits {
        var kept_offset = scroll_x
        if multiline { kept_offset = scroll_y }
        var entry = self.ctx.scroll_entry(id)
        entry.offset = kept_offset
    }
    if sideways && moved {
        var across_entry = self.ctx.scroll_entry(across_id)
        across_entry.offset = scroll_x
    }
    var local_caret_rect = render.rect_new(last.x + inset - scroll_x + caret_point[0], last.y + pad_y - scroll_y + caret_point[1], ui_text_input_caret_room(), line)
    var keep_goal = editor.has_goal && focused && self.ctx.focus.focus_set && self.ctx.focus.focus == id
    st = &self.ctx.text_inputs
    var at = st.caret_index(id)
    if at < 0 {
        st.carets.push(ui_text_input_caret_t{id: id})
        at = st.carets.len() - 1
    }
    st.carets[at] = ui_text_input_caret_t{id: id, cursor: caret_cursor, rect: transform.rect(local_caret_rect), has_goal: keep_goal, goal_at: caret_cursor, goal_x: editor.goal, seen: self.ctx.frames}
    // Growing, it may take the caret out of view in the area around it, which follows.
    var keyed = self.ctx.input.widget_keys().len() > 0 && !caret_cursor.same(before)
    var composed_on = followed && composing
    if multiline && has_max_rows && (response.changed || keyed || composed_on) {
        st.reveal_set = true
        st.reveal_id = id
        st.reveal_rect = local_caret_rect
    }
    // Report the selection's ends for touch handles, omitting an end scrolled out of view. A long
    // press on no text leaves only a caret, until typing or a key press.
    var typed = self.ctx.input.widget_text().len() > 0 || self.ctx.input.widget_keys().len() > 0
    var collapsed = !caret_cursor.has_selection()
    var keep = !collapsed || (!typed && ((touch.has_long_press && touch.long_press == id) || touch.collapsed))
    if focused && touch.has_owner && touch.owner == id && keep && !composing {
        var ox = last.x + inset - scroll_x
        var oy = last.y + pad_y - scroll_y
        var range = caret_cursor.selection()
        [touch_end_t; 2] ends = [touch_end_t{}, touch_end_t{}]
        for var e = 0; e < 2; e += 1 {
            var pos = range[0]
            if e == 1 { pos = range[1] }
            // The caret's handle stays with the caret, on the side it is drawn against.
            var p = editor.point(pos)
            if pos == caret_cursor.caret { p = editor.caret_point() }
            var x = ox + p[0]
            var y = oy + p[1]
            var inside = x >= last.x - 1.0 && x <= last.x + last.w + 1.0 && y >= last.y - 1.0 && y + line <= last.y + last.h + 1.0
            if inside { ends[e] = touch_end(transform.x + x * transform.scale, transform.y + y * transform.scale, transform.y + (y + line) * transform.scale) }
        }
        touch.write(self.theme, true, ends[0], ends[1], collapsed)
    }

    // The frame: its border follows hover and focus, and icons sit in an outer row.
    if response.hovered || response.pressed { self.ctx.cursor = CURSOR_TEXT }
    var over_bar = !disabled && self.ctx.has_hot && (self.ctx.hot == context_scroll_thumb(id) || (sideways && self.ctx.hot == context_scroll_thumb(across_id)))
    var hover_target = 0.0 as f32
    if response.hovered || over_bar { hover_target = 1.0 }
    var hover = self.animate(id, 0, hover_target)
    var ring_target = 0.0 as f32
    if focused { ring_target = 1.0 }
    var ring = self.animate(id, 1, ring_target)
    var invalid = self.invalid
    var height = line + advance * ((rows - 1) as f32)
    // With the caret after the text.
    var min_width = 0.0 as f32
    if b.min_text > 0.0 { min_width = b.min_text + (2.0 as f32) * pad_x + (2.0 as f32) }
    var tall = sizing_fixed(height + (2.0 as f32) * pad_y)
    if has_tall { tall = b.height }
    var style = style_default()
    if b.is_bare {
        style = style_default().w(b.width).h(sizing_fixed(height))
    } else if grouped {
        style = style_default().w(sizing_fill()).h(sizing_fixed(height + (2.0 as f32) * pad_y)).py(pad_y)
    } else {
        ui_text_input_frame_into(&style, theme, b.width, min_width, pad_x, tall, b.is_unframed, hover, ring, invalid, disabled)
        style.padding.top = pad_y
        style.padding.bottom = pad_y
    }
    // Drawn by whole physical pixels, as scroll areas are.
    var scale = self.effective_scale()
    var px_x = context_scroll_px(scroll_x, scale)
    var px_y = context_scroll_px(scroll_y, scale)
    scroll_x = (px_x as f32) / scale
    scroll_y = (px_y as f32) / scale
    // Before the lines go back to the context with the element.
    var extent = editor.extent()
    // Candidates open where the composition starts, not along with its caret.
    var start_point = (0.0 as f32, 0.0 as f32)
    if composing { start_point = editor.point(composition.start) }
    var placed = self.ui_text_input_element(&editor, b.placeholder_text, b.highlights_start, b.highlights_end, focused, caret_shown, composing, composition, caret_point[0], caret_point[1], scroll_x, scroll_y)
    var element = placed[0]
    var text = placed[1]
    var placeholder_shown = placed[2]
    var caret = placed[3]
    if composing {
        var sx = start_point[0] - scroll_x
        if sx < 0.0 { sx = 0.0 }
        var sy = start_point[1] - scroll_y
        if sy < 0.0 { sy = 0.0 }
        caret = render.rect_new(sx, sy, caret.w, caret.h)
    }
    self.ctx.text_inputs.composed = composed
    var muted = theme.muted_foreground
    var glyph = size + (2.0 as f32)
    if grouped {
        var outer = self.open_plain(ui_text_input_framed(style_row().with_gap(theme.spacing * (0.75 as f32)), theme, b.width, min_width, pad_x, tall, b.is_unframed, hover, ring, invalid, disabled))
        if !disabled { self.widget_add(group, outer) }
        if b.has_icon { self.icon_slot(&b.icon_value, glyph, muted) }
    }
    // Its baseline is set after its scrollbars.
    self.tree.late = true
    var node = self.open(style, element)
    var nd = &self.tree.nodes[node as int]
    nd.extent_w = extent[0]
    nd.extent_h = extent[1]
    nd.scroll_x = px_x
    nd.scroll_y = px_y
    self.scroll_areas.push(ui_core_scroll_area_t{id: id, node: node, horizontal: !multiline, show_bar: SCROLLBAR_HOVER})
    if sideways { self.scroll_areas.push(ui_core_scroll_area_t{id: across_id, node: node, horizontal: true, show_bar: SCROLLBAR_HOVER}) }
    // Before its scrollbars, which lie over it and take their own presses.
    self.interactive(id, node)
    if multiline { self.scrollbar(id, state, corner, SCROLLBAR_HOVER) }
    if sideways { self.scrollbar(across_id, x_state, corner, SCROLLBAR_HOVER) }
    self.tree.close()
    // Only an editable input asks for the IME and soft keyboard.
    if focused && !b.is_read_only {
        st = &self.ctx.text_inputs
        st.ime_set = true
        st.ime_id = id
        st.ime_node = node
        st.ime_caret = caret
    }
    // Sets the first baseline so the text aligns with labels in a row.
    self.tree.set_baseline(node, paint_baseline_in(metrics, line))
    if grouped {
        if b.is_clearable && !b.is_read_only && filled {
            var color = muted
            if clear_hover { color = theme.foreground }
            var button = self.icon_leaf(icons.ICON_CLOSE, glyph, color)
            if !disabled {
                self.widget_add(clear, button)
                if clear_hover { self.ctx.cursor = CURSOR_POINTER }
            }
            var label = self.push_text(self.locale.clear)
            var access = self.describe(clear, button, ACCESS_ROLE_BUTTON)
            access.label = label
            access.disabled = disabled
        }
        if revealable {
            var eye_color = muted
            if reveal_hover { eye_color = theme.foreground }
            var eye = icons.ICON_EYE
            if revealed { eye = icons.ICON_EYE_OFF }
            var eye_button = self.icon_leaf(eye, glyph, eye_color)
            if !disabled {
                self.widget_add(reveal, eye_button)
                if reveal_hover { self.ctx.cursor = CURSOR_POINTER }
            }
            var eye_label = self.locale.show_password
            if revealed { eye_label = self.locale.hide_password }
            var eye_range = self.push_text(eye_label)
            var eye_access = self.describe(reveal, eye_button, ACCESS_ROLE_BUTTON)
            eye_access.label = eye_range
            eye_access.disabled = disabled
            eye_access.set_toggled(revealed)
        }
        if b.has_icon_end { self.icon_slot(&b.icon_end_value, glyph, muted) }
        self.tree.close()
    }
    var role = ACCESS_ROLE_TEXT_INPUT
    if b.is_bare {
        role = ACCESS_ROLE_COMBO_BOX
    } else if b.is_password {
        role = ACCESS_ROLE_PASSWORD_INPUT
    } else if multiline {
        role = ACCESS_ROLE_MULTILINE_TEXT_INPUT
    }
    var described = self.describe(id, node, role)
    if placeholder_shown {
        described.placeholder = text
    } else if has_committed {
        described.value = committed
    } else {
        described.value = text
    }
    described.disabled = disabled
    described.read_only = b.is_read_only
    return response
}

// The `framed` closure of TextInput::show: the width, the side padding, the height, and unless
// unframed the surface, radius and field frame, dimmed when disabled.
fn ui_text_input_framed(style_t base_in, ptr<theme_t> theme, sizing_t width, f32 min_width, f32 pad_x, sizing_t tall, bool unframed, f32 hover, f32 ring, bool invalid, bool disabled):style_t {
    var base = base_in
    ui_text_input_frame_into(&base, theme, width, min_width, pad_x, tall, unframed, hover, ring, invalid, disabled)
    return base
}

// base.w(width).min_w(min_width).px(pad_x).h(tall), then unless unframed
// .rounded(radius).bg(surface).field_frame(theme, hover, ring, ring, invalid), then .dimmed(theme,
// disabled), written into `s`: each builder call copied the 280-byte style.
fn ui_text_input_frame_into(ptr<style_t> s, ptr<theme_t> theme, sizing_t width, f32 min_width, f32 pad_x, sizing_t tall, bool unframed, f32 hover, f32 ring, bool invalid, bool disabled) {
    s.width = width
    s.min_width = min_width
    s.padding.left = pad_x
    s.padding.right = pad_x
    s.height = tall
    if !unframed {
        s.radius = render.corners_all(theme.radius)
        s.has_background = true
        s.background = theme.surface
        s.has_border = true
        s.border_width = 1.0
        if !invalid {
            s.border_color = theme.border.mix(theme.border_strong, hover).mix(theme.accent, ring)
            // focus_ring: none at 0.
            if !(ring <= 0.0) {
                s.has_ring = true
                s.ring_width = 3.0
                s.ring_color = theme.ring.alpha(theme.ring.a * ring)
            }
        } else {
            s.border_color = theme.danger
            if ring > 0.0 {
                s.has_ring = true
                s.ring_width = 3.0
                s.ring_color = theme.danger.alpha(theme.ring.a * ring)
            }
        }
    }
    if disabled {
        // with_opacity
        var o = theme.disabled_opacity
        if o < 0.0 { o = 0.0 }
        if o > 1.0 { o = 1.0 }
        s.opacity = o
    }
}

// Editor::element: what the input draws, its text or placeholder, the composition, the lines, the
// caret and the selection; also the text shown, whether it is the placeholder, and the caret in
// the text area. The lines go back to the context for the next input.
fn ui_core_t.ui_text_input_element(*self, ptr<ui_text_input_editor_t> editor, ui_core_range_t placeholder, u32 highlights_start, u32 highlights_end, bool focused, bool caret, bool composing, ui_text_input_composition_t composition, f32 caret_x, f32 caret_y, f32 scroll_x, f32 scroll_y):(ui_core_content_t, ui_core_range_t, bool, render.rect_t) {
    var value = *editor.value
    var password = editor.layout.password
    var lines = editor.lines
    var placeholder_shown = value.len() == 0
    var text = placeholder
    if !placeholder_shown {
        if password {
            var header = vec_t{}
            var dots = ui_text_input_masked(&header, value)
            text = self.push_text(dots[0])
            if dots[1] { dots[0].deinit() }
        } else {
            text = self.push_text(value)
        }
    }
    var preedit = ui_core_range_t{}
    var converting = ui_core_range_t{}
    if composing {
        preedit = ui_text_input_shown_range(value, password, composition.start, composition.end)
        converting = ui_text_input_shown_range(value, password, composition.converting_start, composition.converting_end)
    }
    var st = &self.ctx.text_inputs
    var first = st.lines.len()
    if placeholder_shown {
        st.lines.push(text)
    } else if password {
        for var li = 0; li < lines.len(); li += 1 {
            var line = lines.at(li)
            st.lines.push(ui_text_input_shown_range(value, true, line.start, line.end))
            var pushed = &st.lines[st.lines.len() - 1]
            pushed.start += text.start
            pushed.end += text.start
        }
    }
    var by_revision = !placeholder_shown && !password && editor.has_wrap
    if !by_revision && !placeholder_shown && !password {
        for var i = 0; i < lines.len(); i += 1 {
            var line = lines.at(i)
            st.lines.push(ui_core_range_t{start: text.start + (line.start as u32), end: text.start + (line.end as u32)})
        }
    }
    var kept = 0 as u64
    var revision = 0 as u64
    var rows = (st.lines.len() - first) as u32
    if by_revision {
        kept = editor.id
        revision = editor.wrapped.revision
        rows = lines.len() as u32
    }
    var line_range = ui_core_range_t{start: first as u32, end: st.lines.len() as u32}
    if editor.has_wrap {
        st.wraps.push(ui_text_input_kept_t{id: editor.id, wrapped: editor.wrapped, lines: lines, seen: self.ctx.frames})
    } else {
        st.scratch_lines = lines
    }
    var selection = ui_core_range_t{}
    if !placeholder_shown {
        var sel = editor.cursor.selection()
        selection = ui_text_input_shown_range(value, password, sel[0], sel[1])
    }
    var at_x = 0.0 as f32
    var at_y = 0.0 as f32
    if !placeholder_shown {
        at_x = caret_x - scroll_x
        at_y = caret_y - scroll_y
    }
    var caret_rect = render.rect_new(at_x, at_y, 1.0, editor.layout.advance)
    var highlights = ui_core_range_t{start: highlights_start, end: highlights_end}
    // Over a password's dots, they would tell where its characters are.
    if placeholder_shown || password { highlights = ui_core_range_t{} }
    st.contents.push(ui_text_input_content_t{
        text: text,
        preedit: preedit,
        converting: converting,
        selection: selection,
        lines: line_range,
        rows: rows,
        kept: kept,
        revision: revision,
        highlights: highlights,
        caret_x: at_x,
        caret_y: at_y,
        scroll_x: scroll_x,
        scroll_y: scroll_y,
        advance: editor.layout.advance,
        size: editor.layout.size,
        placeholder: placeholder_shown,
        focused: focused,
        caret: caret,
        mono: editor.layout.mono,
    })
    var content = ui_core_content_t{}
    content.kind = UI_CORE_CONTENT_INPUT
    content.text = text
    content.font = editor.layout.face()
    content.payload = (st.contents.len() - 1) as u32
    return (content, text, placeholder_shown, caret_rect)
}

// shown: a password shows a dot per character, so its positions count dots.
fn ui_text_input_shown(string value, bool password, int pos):u32 {
    if !password { return pos as u32 }
    return (ui_text_input_count_chars(value.ref(), pos) * UI_TEXT_INPUT_DOT_LEN) as u32
}

fn ui_text_input_shown_range(string value, bool password, int start, int end):ui_core_range_t {
    return ui_core_range_t{start: ui_text_input_shown(value, password, start), end: ui_text_input_shown(value, password, end)}
}

// The Content::Input of element `el`.
pub fn ui_core_t.input_of(*self, ptr<ui_core_content_t> el):ptr<ui_text_input_content_t> {
    return &self.ctx.text_inputs.contents[el.payload as int]
}

fn ui_text_inputs_t.deinit(*self):void {
    for i in 0..self.histories.len() { self.histories[i].history.deinit() }
    for i in 0..self.wraps.len() {
        self.wraps[i].wrapped.deinit()
        self.wraps[i].lines.deinit()
    }
    for i in 0..self.requests.len() { self.requests[i].text.deinit() }
    self.scratch_lines.deinit()
    self.carets.deinit()
    self.histories.deinit()
    self.wraps.deinit()
    self.requests.deinit()
    self.lines.deinit()
    self.highlights.deinit()
    self.contents.deinit()
    self.editables.deinit()
    self.composed.deinit()
    self.followed_preedit.deinit()
}
