mod core

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{
    BIDI_CLASS_AL, BIDI_CLASS_R, BIDI_CLASS_RLE, BIDI_CLASS_RLI, BIDI_CLASS_RLO, TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL,
    font_mono, font_t, font_ui, text_bidi_class, text_direction_of, text_utf8_at, text_view,
}
import cpui.src.render

// Port of crates/cpui/src/ui/text_input/editor.rs: where the characters of a text input are,
// and what the pointer, touch and keys do to its text and its caret. The text is the
// application's string (`ptr<string>`, Rust's `&mut String`), edited in place.

// CARET: the room the caret takes after its position.
pub fn ui_text_input_caret_room():f32 { return 2.0 as f32 }

// DOT: "•", three bytes.
const UI_TEXT_INPUT_DOT_LEN = 3
// masked keeps the dots of passwords up to this many bytes between calls.
const UI_TEXT_INPUT_KEPT = 4096

fn ui_text_input_inf():f32 {
    var big = 3.4028235e38 as f32
    return big * (2.0 as f32)
}

type ui_text_input_dots_t = struct {
    string dots
}

ui_text_input_dots_t g_ui_text_input_dots = ui_text_input_dots_t{}

// masked: one dot per character of `value`, borrowed from the dots kept between calls, so a value
// that stays allocates nothing, unless it is longer than any password: then they are made for
// this call and owned (the bool), freed by the caller.
fn ui_text_input_masked(ptr<vec_t> header, string value):(string, bool) {
    var len = ui_text_input_count_chars(value.ref(), value.len()) * UI_TEXT_INPUT_DOT_LEN
    if len > UI_TEXT_INPUT_KEPT {
        var made = ''
        edit_string_reserve(&made, len)
        ui_text_input_fill_dots(made.ref(), len)
        var owned = &made as anyptr as ptr<vec_t>
        owned.length = len
        *((owned.data as int + len) as anyptr as ptr<u8>) = 0
        return (made, true)
    }
    var kept = &g_ui_text_input_dots.dots
    var have = (*kept).len()
    if have < len {
        edit_string_reserve(kept, len)
        var h = kept as anyptr as ptr<vec_t>
        ui_text_input_fill_dots((h.data as int + have) as anyptr, len - have)
        h.length = len
        var term = (h.data as int + len) as anyptr as ptr<u8>
        *term = 0 as u8
    }
    return (text_view(header, (*kept).ref(), len), false)
}

fn ui_text_input_fill_dots(anyptr data, int len):void {
    var at = 0
    for at + UI_TEXT_INPUT_DOT_LEN <= len {
        var p = (data as int + at) as anyptr as ptr<u8>
        *p = 0xe2 as u8
        p = (data as int + at + 1) as anyptr as ptr<u8>
        *p = 0x80 as u8
        p = (data as int + at + 2) as anyptr as ptr<u8>
        *p = 0xa2 as u8
        at += UI_TEXT_INPUT_DOT_LEN
    }
}

fn ui_text_input_put(string s, int i, u8 b):void {
    var p = (s.ref() as int + i) as anyptr as ptr<u8>
    *p = b
}

// text[start..end] borrowed.
fn ui_text_input_view(ptr<vec_t> header, string text, int start, int end):string {
    return text_view(header, (text.ref() as int + start) as anyptr, end - start)
}

// wrap::paragraph_dir: the direction of the paragraph holding byte `at`.
pub fn ui_text_input_paragraph_dir(string text, int at_in):int {
    var at = at_in
    if at > text.len() { at = text.len() }
    var start = ui_text_input_line_start(text.ref(), at)
    var end = ui_text_input_line_end(text.ref(), at, text.len())
    if end <= start { return TEXT_DIRECTION_LTR }
    var header = vec_t{}
    return text_direction_of(ui_text_input_view(&header, text, start, end))
}

fn ui_text_input_is_rtl(int dir):bool { return dir == TEXT_DIRECTION_RTL }

// bidi: whether `text[start..end]` is drawn in bidi order, in a right-to-left paragraph or with
// right-to-left letters. Elsewhere visual and logical order agree.
fn ui_text_input_bidi(string text, int start, int end):bool {
    if ui_text_input_is_rtl(ui_text_input_paragraph_dir(text, start)) { return true }
    var i = start
    for i < end {
        if text[i] >= 128 {
            var cp = text_utf8_at(text, i)
            var class = text_bidi_class(cp[0])
            if class == BIDI_CLASS_R || class == BIDI_CLASS_AL || class == BIDI_CLASS_RLE || class == BIDI_CLASS_RLO || class == BIDI_CLASS_RLI {
                return true
            }
            i = cp[1]
        } else {
            i += 1
        }
    }
    return false
}

// A line shaped by the fonts that draw it: the system's cached layouts, as glyphs.rs keeps them.
fn ui_core_t.ui_text_input_shape(*self, font_t font, string text, int dir):render.text_pipeline_layout_t {
    var system = self.font_system()
    if system == null { return render.text_pipeline_layout_t{} }
    return render.text_system_layout_font(system, font, text, dir)
}

pub type ui_text_input_layout_t = struct {
    ptr<ui_core_t> ui
    f32 size
    f32 advance
    // Width of the text area a line is placed in, in logical pixels.
    f32 area_width
    // Measured as dots; positions remain byte positions in the real text.
    bool password
    // In the monospace font.
    bool mono
}

fn ui_text_input_layout_t.face(*self):font_t {
    if self.mono { return font_mono(self.size) }
    return font_ui(self.size)
}

// Layout::width: FontSystem::measure.
fn ui_text_input_layout_t.width(*self, string s):f32 {
    // Nothing to measure: GlyphCache::measure_in of no characters is 0.
    if s.len() == 0 { return 0.0 as f32 }
    var mr = self.ui.measure_text(self.face(), s)
    if mr.status == 1 { return mr.width }
    return 0.0 as f32
}

// row_of: the row a caret at `pos` is drawn on, where a soft wrap shares `pos` between two rows:
// the earlier one for an affinity of RowEnd, otherwise the later one as line_of.
fn text_wrap_rows_t.row_of(*self, int pos, int affinity):int {
    var row = self.line_of(pos)
    if affinity == AFFINITY_ROW_END && row > 0 && self.at(row - 1).end == pos { return row - 1 }
    return row
}

fn text_wrap_rows_t.line_of(*self, int pos):int {
    if self.len() == 0 { return 0 }
    var n = self.starting(pos, true)
    if n > 0 { return n - 1 }
    return 0
}

fn ui_text_input_layout_t.shown_width(*self, string text):f32 {
    if self.password {
        var header = vec_t{}
        var dots = ui_text_input_masked(&header, text)
        var w = self.width(dots[0])
        if dots[1] { dots[0].deinit() }
        return w
    }
    return self.width(text)
}

// measure_line: one line of a paragraph of direction `dir`, as text_line draws it.
fn ui_text_input_layout_t.measure_line(*self, string line, int dir):f32 {
    var layout = self.ui.ui_text_input_shape(self.face(), line, dir)
    if layout.status != 1 { return 0.0 as f32 }
    return layout.width
}

// align_left: how far `line`, drawn in `dir`, is inset from the text area's left edge.
fn ui_text_input_layout_t.align_left(*self, string line, int dir):f32 {
    if !ui_text_input_is_rtl(dir) { return 0.0 as f32 }
    var used = self.measure_line(line, dir)
    var free = self.area_width - used
    if free < 0.0 { free = 0.0 }
    return wrap_align_offset(ALIGN_START, free, true)
}

// FontSystem::caret_x
fn ui_text_input_layout_t.font_caret_x(*self, string line, int dir, int at):f32 {
    // needs_line is false for an empty line, whose prefix measures nothing: 0.
    if line.len() == 0 { return 0.0 as f32 }
    var layout = self.ui.ui_text_input_shape(self.face(), line, dir)
    if layout.status != 1 { return 0.0 as f32 }
    return layout.line.caret_x(line, at)
}

// FontSystem::index_at
fn ui_text_input_layout_t.font_index_at(*self, string line, int dir, f32 x):int {
    var layout = self.ui.ui_text_input_shape(self.face(), line, dir)
    if layout.status != 1 { return 0 }
    return layout.line.index_at(line, x)
}

// caret_x: the caret x at byte `at` of `line`, drawn against its `affinity` side.
fn ui_text_input_layout_t.caret_x(*self, string line, int dir, int at, int affinity):f32 {
    if affinity == AFFINITY_AFTER && at < line.len() {
        var layout = self.ui.ui_text_input_shape(self.face(), line, dir)
        if layout.status == 1 {
            var clusters = layout.line.clusters
            var i = 0
            for i < clusters.len() {
                var c = clusters[i]
                if (c.start as int) == at {
                    if c.rtl { return c.x + c.w }
                    return c.x
                }
                i += 1
            }
        }
    }
    return self.font_caret_x(line, dir, at)
}

// The graphemes of `s[a..b]`.
fn ui_text_input_grapheme_count(string s, int a, int b):int {
    var header = vec_t{}
    var part = ui_text_input_view(&header, s, a, b)
    var n = 0
    var at = 0
    for at < part.len() {
        at = text_edit_next_grapheme(part, at)
        n += 1
    }
    return n
}

// The stops of `line` for visual_neighbor: grapheme starts, or the word edges a key stops at,
// then the end; sorted, without duplicates, as Rust's sort and dedup leave them.
fn ui_text_input_stops(string line, bool right, bool word):vec<int> {
    var stops = vec<int>.alloc(&ac.heap, 0, 0)
    if word {
        stops.push(0)
        var at = 0
        for at < line.len() {
            var end = at
            var first = text_edit_decode_at(line, at)
            if first.len <= 0 { break }
            end = at + first.len
            for end < line.len() {
                if text_edit_word_boundary_at(line, end) { break }
                var nx = text_edit_decode_at(line, end)
                if nx.len <= 0 { break }
                end += nx.len
            }
            var header = vec_t{}
            var part = ui_text_input_view(&header, line, at, end)
            if text_edit_word_is_word_approx(part) {
                var stop = at
                if right != ui_text_input_is_rtl(text_direction_of(part)) { stop = end }
                // sorted insert, skipping a duplicate
                var k = stops.len()
                for k > 0 && stops[k - 1] > stop {
                    k -= 1
                }
                if !(k > 0 && stops[k - 1] == stop) {
                    stops.push(0)
                    var m = stops.len() - 1
                    for m > k {
                        stops[m] = stops[m - 1]
                        m -= 1
                    }
                    stops[k] = stop
                }
            }
            at = end
        }
    } else {
        var g = 0
        for g < line.len() {
            stops.push(g)
            g = text_edit_next_grapheme(line, g)
        }
    }
    stops.push(line.len())
    return stops
}

// visual_neighbor: the stop nearest `from` in the direction of the key, and the side its caret is
// drawn against. A stop is skipped when it is the end of a row a soft wrap shares (`shared`) or,
// entering a row (`has_from`), the caret's own offset (`own`).
fn ui_text_input_layout_t.visual_neighbor(*self, string line, int dir, f32 from, bool right, bool word, bool shared, bool has_from, int own):(bool, int, int) {
    var same = (1.0 as f32) / (1024.0 as f32)
    var all = ui_text_input_stops(line, right, word)
    // stops.retain(|&i| !skip(i))
    var stops = vec<int>.alloc(&ac.heap, 0, 0)
    var si = 0
    for si < all.len() {
        var s = all[si]
        if !((shared && s == line.len()) || (has_from && s == own)) { stops.push(s) }
        si += 1
    }
    all.deinit()
    var has_best = false
    var best_x = 0.0 as f32
    var best_far = false
    var best_i = 0
    var best_side = AFFINITY_BEFORE
    var layout = self.ui.ui_text_input_shape(self.face(), line, dir)
    if layout.status == 1 {
        var clusters = layout.line.clusters
        var ci = 0
        for ci < clusters.len() {
            var cluster = clusters[ci]
            ci += 1
            var a = cluster.start as int
            var b = cluster.end as int
            var count = ui_text_input_grapheme_count(line, a, b)
            if count < 1 { count = 1 }
            var k = 0
            for k < stops.len() {
                var i = stops[k]
                k += 1
                if i < a || i > b { continue }
                // A cluster's start is against it, its end and inner boundaries before them.
                var side = AFFINITY_BEFORE
                if i == a && a < b { side = AFFINITY_AFTER }
                var fraction = (ui_text_input_grapheme_count(line, a, i) as f32) / (count as f32)
                if cluster.rtl { fraction = (1.0 as f32) - fraction }
                var x = cluster.x + cluster.w * fraction
                var ahead = from - x
                if right { ahead = x - from }
                if ahead <= same { continue }
                var far = x <= cluster.x + same
                if right { far = x >= cluster.x + cluster.w - same }
                var better = !has_best
                if has_best {
                    var nearer = x > best_x + same
                    if right { nearer = x < best_x - same }
                    var dx = x - best_x
                    if dx < 0.0 { dx = -dx }
                    better = nearer || (dx <= same && far && !best_far)
                }
                if better {
                    has_best = true
                    best_x = x
                    best_far = far
                    best_i = i
                    best_side = side
                }
            }
        }
    }
    stops.deinit()
    return (has_best, best_i, best_side)
}

// Whether a line break, not a soft wrap, separates row `r` from the next.
fn ui_text_input_broken(string text, ptr<text_wrap_rows_t> lines, int r):bool {
    var i = lines.at(r).end
    for i < lines.at(r + 1).start {
        if text[i] == 10 || text[i] == 13 { return true }
        i += 1
    }
    return false
}

// The first and last rows of the paragraph row `r` is in.
fn ui_text_input_paragraph_rows(string text, ptr<text_wrap_rows_t> lines, int r):(int, int) {
    var first = r
    var last = r
    for first > 0 && !ui_text_input_broken(text, lines, first - 1) {
        first -= 1
    }
    for last + 1 < lines.len() && !ui_text_input_broken(text, lines, last) {
        last += 1
    }
    return (first, last)
}

// horizontal: moves to the next visual grapheme or word in the direction of the key, from `pos`
// drawn against its `affinity` side. Returns the new position and its side.
fn ui_text_input_layout_t.horizontal(*self, string text, ptr<text_wrap_rows_t> lines, int pos, int affinity, bool right, bool word):(int, int) {
    var row = lines.row_of(pos, affinity)
    // A row drawn in logical order moves logically, as long as the caret stays on it or lands on
    // another such row; otherwise it must enter that row by its painted edge.
    if self.password || !ui_text_input_bidi(text, lines.at(row).start, lines.at(row).end) {
        var next = 0
        if right && word {
            next = edit_next_word(text, pos)
        } else if word {
            next = edit_prev_word(text, pos)
        } else if right {
            next = edit_next_grapheme(text, pos)
        } else {
            next = edit_prev_grapheme(text, pos)
        }
        var landed = lines.line_of(next)
        if self.password || landed == row || !ui_text_input_bidi(text, lines.at(landed).start, lines.at(landed).end) {
            return (next, AFFINITY_BEFORE)
        }
    }
    // Right moves down the text when the text starts left to right, and up otherwise.
    var ahead = right != ui_text_input_is_rtl(ui_text_input_paragraph_dir(text, 0))
    var has_from = false
    var from = 0.0 as f32
    for true {
        var start = lines.at(row).start
        var end = lines.at(row).end
        var header = vec_t{}
        var line = ui_text_input_view(&header, text, start, end)
        var dir = ui_text_input_paragraph_dir(text, start)
        var at = pos
        if at < start { at = start }
        if at > end { at = end }
        at -= start
        var x = from
        if !has_from { x = self.caret_x(line, dir, at, affinity) }
        var shared = row + 1 < lines.len() && lines.at(row + 1).start == end
        var found = self.visual_neighbor(line, dir, x, right, word, shared, has_from, pos - start)
        if found[0] { return (start + found[1], found[2]) }
        // An empty line has no stops to compare but its start.
        if has_from && line.len() == 0 && start != pos { return (start, AFFINITY_BEFORE) }
        // Within a paragraph the key goes on to the row its direction leads to.
        var down = right != ui_text_input_is_rtl(dir)
        var within = -1
        if down {
            if row + 1 < lines.len() && !ui_text_input_broken(text, lines, row) { within = row + 1 }
        } else {
            if row > 0 && !ui_text_input_broken(text, lines, row - 1) { within = row - 1 }
        }
        if within >= 0 {
            row = within
        } else {
            // At the paragraph's end it moves to the next paragraph in the text's direction,
            // entering by the end from which the key crosses that paragraph.
            var rows = ui_text_input_paragraph_rows(text, lines, row)
            var next = rows[0] - 1
            if ahead { next = rows[1] + 1 }
            if next < 0 || next >= lines.len() { return (pos, affinity) }
            var other = ui_text_input_paragraph_rows(text, lines, next)
            var ndir = ui_text_input_paragraph_dir(text, lines.at(next).start)
            if right != ui_text_input_is_rtl(ndir) { row = other[0] } else { row = other[1] }
        }
        has_from = true
        if right { from = -ui_text_input_inf() } else { from = ui_text_input_inf() }
    }
    return (pos, affinity)
}

// point: the position of `pos`, drawn against its `affinity` side, from the text area's top left,
// before scrolling.
fn ui_text_input_layout_t.point(*self, string text, ptr<text_wrap_rows_t> lines, int pos, int affinity):(f32, f32) {
    if self.password {
        var p = pos
        if p > text.len() { p = text.len() }
        var at = ui_text_input_count_chars(text.ref(), p) * UI_TEXT_INPUT_DOT_LEN
        var header = vec_t{}
        var dots = ui_text_input_masked(&header, text)
        var x = self.font_caret_x(dots[0], ui_text_input_paragraph_dir(dots[0], 0), at)
        if dots[1] { dots[0].deinit() }
        return (x, 0.0 as f32)
    }
    var i = lines.row_of(pos, affinity)
    var start = lines.at(i).start
    var end = lines.at(i).end
    var dir = ui_text_input_paragraph_dir(text, start)
    var at = pos
    if at < start { at = start }
    if at > end { at = end }
    var header2 = vec_t{}
    var line = ui_text_input_view(&header2, text, start, end)
    var left = self.align_left(line, dir)
    return (left + self.caret_x(line, dir, at - start, affinity), (i as f32) * self.advance)
}

// offset: the byte position nearest `(x, y)` from the text area's top left, before scrolling, and
// the side whose caret is drawn nearer.
fn ui_text_input_layout_t.offset(*self, string text, ptr<text_wrap_rows_t> lines, f32 x_in, f32 y):(int, int) {
    if self.password {
        var header = vec_t{}
        var dots = ui_text_input_masked(&header, text)
        var dot = self.font_index_at(dots[0], ui_text_input_paragraph_dir(dots[0], 0), x_in) / UI_TEXT_INPUT_DOT_LEN
        if dots[1] { dots[0].deinit() }
        return (ui_text_input_char_offset(text.ref(), text.len(), dot), AFFINITY_BEFORE)
    }
    var row = libc.floorf(y / self.advance)
    if !(row > 0.0) { row = 0.0 }
    var i = row as int
    if i > lines.len() - 1 { i = lines.len() - 1 }
    var start = lines.at(i).start
    var end = lines.at(i).end
    var header2 = vec_t{}
    var line = ui_text_input_view(&header2, text, start, end)
    var dir = ui_text_input_paragraph_dir(text, start)
    // A right-to-left line is drawn inset from the left edge; measure from where it starts.
    var x = x_in - self.align_left(line, dir)
    var at = self.font_index_at(line, dir, x)
    // Past the end of a row that a soft wrap continues, the caret stays on that row.
    var wrapped = at == line.len() && i + 1 < lines.len() && lines.at(i + 1).start == end
    var side = AFFINITY_BEFORE
    if wrapped {
        side = AFFINITY_ROW_END
    } else if ui_text_input_bidi(text, start, end) {
        var before = self.caret_x(line, dir, at, AFFINITY_BEFORE)
        var after = self.caret_x(line, dir, at, AFFINITY_AFTER)
        var da = x - after
        if da < 0.0 { da = -da }
        var db = x - before
        if db < 0.0 { db = -db }
        if da < db { side = AFFINITY_AFTER }
    }
    return (start + at, side)
}

// flatten: `text` as typed or pasted into the input, line breaks becoming spaces in a single line.
// Owned (the bool) when it had to change.
pub fn ui_text_input_flatten(string text, bool multiline):(string, bool) {
    if multiline || ui_text_input_has_break(text.ref(), text.len()) == 0 { return (text, false) }
    var out = string.alloc(&ac.heap, text.ref(), text.len())
    var i = 0
    for i < out.len() {
        if out[i] == 10 || out[i] == 13 { ui_text_input_put(out, i, 32 as u8) }
        i += 1
    }
    return (out, true)
}

// Composition: an input method's composition in the text laid out with it, in bytes of that
// text; `converting` is the segment being converted, empty where there is none.
pub type ui_text_input_composition_t = struct {
    int start
    int end
    int converting_start
    int converting_end
}

// The width callback Wrapped::rewrap measures with: Layout::width of text[start..end].
type ui_text_input_wrap_ctx_t = struct {
    ptr<ui_text_input_layout_t> layout
}

fn ui_text_input_wrap_width(anyptr ctx, string text, int start, int end):f32 {
    if end <= start { return 0.0 as f32 }
    var wc = ctx as ptr<ui_text_input_wrap_ctx_t>
    var header = vec_t{}
    return wc.layout.width(ui_text_input_view(&header, text, start, end))
}

// Editor: the text of an input being edited this frame, its caret, its lines and its limits.
pub type ui_text_input_editor_t = struct {
    u64 id
    ptr<string> value
    cursor_t cursor
    // The column a run of Up and Down keys keeps; none until one is pressed and after any other
    // move or edit.
    bool has_goal
    f32 goal
    // Byte ranges of the lines; one without wrapping.
    text_wrap_rows_t lines
    // What a multiline input's lines were wrapped from, kept between frames.
    text_wrap_wrapped_t wrapped
    // How many bytes at the start and at the end of the text no edit touched since it was wrapped.
    int same_head
    int same_foot
    ui_text_input_layout_t layout
    // The width lines wrap at, for a multiline input.
    bool has_wrap
    f32 wrap
    bool multiline
    // Scrolls across: a single line, or lines that are not wrapped.
    bool across
    bool read_only
    bool has_max_length
    int max_length
}

// Editor::compose: lays out the composition `preedit` in the text as committing it would leave
// it, so that it wraps and scrolls with the rest. That text goes in `shown`, which the editor
// shows from here on instead of its value.
fn ui_text_input_editor_t.compose(*self, ptr<string> shown, string preedit, bool has_cursor, int cursor_start, int cursor_end, ptr<vec<ui_text_input_highlight_t>> highlights, int marked_start, int marked_end):ui_text_input_composition_t {
    var replaced = self.cursor.selection()
    var start = replaced[0]
    var end = replaced[1]
    var value = *self.value
    var total = start + preedit.len() + value.len() - end
    edit_string_reserve(shown, total)
    edit_string_set(shown, value.ref(), start)
    edit_string_splice(shown, start, start, preedit.ref(), preedit.len())
    edit_string_splice(shown, start + preedit.len(), start + preedit.len(), (value.ref() as int + end) as anyptr, value.len() - end)
    // Without a valid cursor of its own, the caret follows the composition.
    var from = preedit.len()
    var to = preedit.len()
    if has_cursor && cursor_start <= cursor_end && cursor_end <= preedit.len() {
        if text_edit_is_char_boundary(preedit, cursor_start) && text_edit_is_char_boundary(preedit, cursor_end) {
            from = cursor_start
            to = cursor_end
        }
    }
    // Highlights after the composition move with the text they mark.
    var k = marked_start
    for k < marked_end {
        var h = &(*highlights)[k]
        h.start = ui_text_input_moved(h.start, start, end, preedit.len())
        h.end = ui_text_input_moved(h.end, start, end, preedit.len())
        k += 1
    }
    self.value = shown
    self.same_head = 0
    self.same_foot = 0
    self.cursor = cursor_at(start + to)
    self.has_goal = false
    self.relayout()
    return ui_text_input_composition_t{start: start, end: start + preedit.len(), converting_start: start + from, converting_end: start + to}
}

fn ui_text_input_moved(u32 pos, int start, int end, int len):u32 {
    var at = pos as int
    if at <= start { return pos }
    if at >= end { return (at - end + start + len) as u32 }
    return start as u32
}

// Editor::relayout: splits the text into lines again, after it changed. A multiline input wraps
// again only the paragraphs that changed since its last frame.
fn ui_text_input_editor_t.relayout(*self):void {
    if !self.has_wrap {
        var whole = text_wrap_range_t{start: 0, end: (*self.value).len()}
        self.lines.set(&whole as anyptr, 1)
        return
    }
    // The size, which is positive, with the font in its sign.
    var size = self.layout.size
    var face = *(&size as anyptr as ptr<u32>)
    if self.layout.mono { face = face | (0x80000000 as u32) }
    var revision = self.layout.ui.font_revision()
    var wc = ui_text_input_wrap_ctx_t{layout: &self.layout}
    // The widths of words are kept, as those of labels are (ui_core_wrap_ctx_t.measure).
    var key = id_add(id_add(label_font_hash(self.layout.face()), self.layout.ui.measure_rev), revision) | (1 as u64)
    var m = text_wrap_measure_keyed(&wc as anyptr, ui_text_input_wrap_width as text_wrap_width_fn_t, key)
    self.wrapped.measured = self.across
    self.wrapped.rewrap_rows(*self.value, self.wrap, face, revision, m, &self.lines, self.same_head, self.same_foot)
    self.same_head = (*self.value).len()
    self.same_foot = self.same_head
}

// inside: keeps a position of a wrapped input at its right edge, which spaces at the end of a
// line hang past.
fn ui_text_input_editor_t.inside(*self, f32 x_in, f32 y):(f32, f32) {
    var x = x_in
    if self.has_wrap {
        var edge = self.wrap - ui_text_input_caret_room()
        if edge < 0.0 { edge = 0.0 }
        if x > edge { x = edge }
    }
    return (x, y)
}

// Editor::point: the position of `pos` from the text area's top left, before scrolling.
fn ui_text_input_editor_t.point(*self, int pos):(f32, f32) {
    var p = self.layout.point(*self.value, &self.lines, pos, AFFINITY_BEFORE)
    return self.inside(p[0], p[1])
}

// Editor::caret_point: the position of the caret, drawn against its side.
fn ui_text_input_editor_t.caret_point(*self):(f32, f32) {
    var p = self.layout.point(*self.value, &self.lines, self.cursor.caret, self.cursor.affinity)
    return self.inside(p[0], p[1])
}

fn ui_text_input_editor_t.offset(*self, f32 x, f32 y):(int, int) {
    return self.layout.offset(*self.value, &self.lines, x, y)
}

// Editor::replace: replaces `start..end` with `len` bytes at `data`, puts the caret after them and
// records the change in the input's undo history.
fn ui_text_input_editor_t.replace(*self, ptr<ui_core_t> ui, int start, int end, anyptr data, int len, int join):void {
    self.has_goal = false
    var now = ui.ctx.last_time
    var history = ui.ui_text_input_history(self.id)
    if start < self.same_head { self.same_head = start }
    var foot = (*self.value).len() - end
    if foot < self.same_foot { self.same_foot = foot }
    history.replace(self.value, &self.cursor, start, end, data, len, join, now)
}

// Editor::insert: replaces the selection with what of the text fits the length limit. Returns
// whether the text changed; pasting nothing keeps the selection.
fn ui_text_input_editor_t.insert(*self, ptr<ui_core_t> ui, anyptr data, int len, int join):bool {
    if len == 0 { return false }
    var selection = self.cursor.selection()
    var end = len
    if self.has_max_length {
        var value = *self.value
        var kept = ui_text_input_count_chars(value.ref(), value.len()) - ui_text_input_count_chars((value.ref() as int + selection[0]) as anyptr, selection[1] - selection[0])
        var room = self.max_length - kept
        if room < 0 { room = 0 }
        end = ui_text_input_char_offset(data, len, room)
    }
    var fits = end > 0 || selection[0] != selection[1]
    if fits { self.replace(ui, selection[0], selection[1], data, end, join) }
    return fits
}

// Editor::delete: deletes `start..end`. Returns whether it held any text.
fn ui_text_input_editor_t.delete(*self, ptr<ui_core_t> ui, int start, int end, int join):bool {
    var deletes = start != end
    if deletes { self.replace(ui, start, end, null, 0, join) }
    return deletes
}

// Editor::select_word: selects the word at `pos`. A password is one word.
fn ui_text_input_editor_t.select_word(*self, int pos):void {
    var word = (0, (*self.value).len())
    if !self.layout.password { word = edit_word_at(*self.value, pos) }
    self.cursor = cursor_span(word[0], word[1])
    self.has_goal = false
}

// Editor::set: replaces the text with one set by assistive technology, within the limits of
// typing and pasting. Returns whether the text changed.
fn ui_text_input_editor_t.set(*self, ptr<ui_core_t> ui, string given):bool {
    var text = string.alloc(&ac.heap, given.ref(), given.len())
    // "\r\n" and "\r" become "\n"
    var w = 0
    var r = 0
    var n = text.len()
    for r < n {
        var c = text[r]
        if c == 13 {
            ui_text_input_put(text, w, 10 as u8)
            w += 1
            r += 1
            if r < n && text[r] == 10 { r += 1 }
            continue
        }
        ui_text_input_put(text, w, c)
        w += 1
        r += 1
    }
    var th = &text as anyptr as ptr<vec_t>
    th.length = w
    if !self.multiline {
        var i = 0
        for i < text.len() {
            if text[i] == 10 { ui_text_input_put(text, i, 32 as u8) }
            i += 1
        }
    }
    if self.has_max_length {
        var cut = ui_text_input_char_offset(text.ref(), text.len(), self.max_length)
        th.length = cut
    }
    var value = *self.value
    var changed = value.len() != text.len() || ui_text_input_common_prefix(value.ref(), text.ref(), text.len()) != text.len()
    if changed { self.replace(ui, 0, value.len(), text.ref(), text.len(), EDIT_JOIN_NEVER) }
    text.deinit()
    return changed
}

fn ui_core_t.ui_text_input_focus_on(*self, u64 id):void {
    self.ctx.focus.focus_set = true
    self.ctx.focus.focus = id
    self.ctx.focus_claimed = true
    self.ctx.focus.focus_visible = false
}

// Editor::pointer: a press places the caret, a double click selects a word, a triple click
// everything, and a drag extends the selection. `(x, y)` is the pointer in the text area.
fn ui_text_input_editor_t.pointer(*self, ptr<ui_core_t> ui, u64 id, f32 x, f32 y):void {
    if ui.ctx.input.pressed && ui.ctx.has_hot && ui.ctx.hot == id {
        ui.ui_text_input_focus_on(id)
        self.has_goal = false
        var at = self.offset(x, y)
        var clicks = ui.ctx.clicks
        if clicks == 2 {
            self.select_word(at[0])
        } else if clicks >= 3 {
            self.cursor = cursor_all(*self.value)
        } else {
            self.cursor.move_to_side(at[0], at[1], ui.ctx.input.shift)
        }
    } else if ui.ctx.has_active && ui.ctx.active == id && ui.ctx.dragged() {
        self.has_goal = false
        var at2 = self.offset(x, y)
        self.cursor.move_to_side(at2[0], at2[1], true)
    }
}

// Editor::long_press: selects the word at the point and shows the touch handles.
fn ui_text_input_editor_t.long_press(*self, ptr<ui_core_t> ui, u64 id, f32 x, f32 y):void {
    var at = self.offset(x, y)
    self.select_word(at[0])
    ui.ctx.focus.focus_set = true
    ui.ctx.focus.focus = id
    ui.ctx.touch.has_owner = true
    ui.ctx.touch.owner = id
}

// Editor::secondary: a right click outside the selection selects the word there on Apple
// platforms, and puts the caret there elsewhere, for the edit menu it opens.
fn ui_text_input_editor_t.secondary(*self, ptr<ui_core_t> ui, u64 id, f32 x, f32 y):void {
    ui.ui_text_input_focus_on(id)
    var at = self.offset(x, y)
    var selection = self.cursor.selection()
    if self.cursor.has_selection() && at[0] >= selection[0] && at[0] <= selection[1] { return }
    self.has_goal = false
    if ui.is_apple {
        self.select_word(at[0])
    } else {
        self.cursor.move_to_side(at[0], at[1], false)
    }
}

// Editor::drop_text: text dropped from another program goes in at the point, as an undo step of
// its own, and the input takes focus. Returns whether the text changed.
fn ui_text_input_editor_t.drop_text(*self, ptr<ui_core_t> ui, u64 id, f32 x, f32 y, string text):bool {
    ui.ui_text_input_focus_on(id)
    var at = self.offset(x, y)
    self.cursor.move_to_side(at[0], at[1], false)
    self.has_goal = false
    var flat = ui_text_input_flatten(text, self.multiline)
    var inserted = self.insert(ui, flat[0].ref(), flat[0].len(), EDIT_JOIN_NEVER)
    if flat[1] { flat[0].deinit() }
    if inserted { self.relayout() }
    return inserted
}

// Editor::touch: follows a dragged selection handle, its point already in the text area.
fn ui_text_input_editor_t.touch(*self, ptr<ui_core_t> ui, f32 x, f32 y):void {
    var touch = &ui.ctx.touch
    if touch.has_drag {
        var at = self.offset(x, y)
        self.cursor = touch_move_end(self.cursor, touch.drag_end, at[0])
        self.has_goal = false
    }
}

// The commands of the edit menu that apply, in its order: cut, copy, paste and select all (the
// EDIT_COMMAND_* of core/ui_text_menu.x).
pub type ui_text_input_edit_commands_t = struct {
    bool cut
    bool copy
    bool paste
    bool select_all
}

pub fn ui_text_input_edit_commands_t.allows(self, int command):bool {
    if command == EDIT_COMMAND_CUT { return self.cut }
    if command == EDIT_COMMAND_COPY { return self.copy }
    if command == EDIT_COMMAND_PASTE { return self.paste }
    return self.select_all
}

// Editor::commands: which commands of the edit menu apply, in its order.
fn ui_text_input_editor_t.commands(*self):ui_text_input_edit_commands_t {
    var password = self.layout.password
    var selected = self.cursor.has_selection()
    var selection = self.cursor.selection()
    var all = selection[0] == 0 && selection[1] == (*self.value).len()
    return ui_text_input_edit_commands_t{cut: selected && !password && !self.read_only, copy: selected && !password, paste: !self.read_only, select_all: !all}
}

fn ui_text_input_editor_t.copy_selection(*self, ptr<ui_core_t> ui):void {
    var selection = self.cursor.selection()
    var value = *self.value
    var text = string.alloc(&ac.heap, (value.ref() as int + selection[0]) as anyptr, selection[1] - selection[0])
    ui.ctx.copy_text(text)
    text.deinit()
}

// Editor::command: runs a command of the edit menu, which only does what commands() allows.
fn ui_text_input_editor_t.command(*self, ptr<ui_core_t> ui, int command, ptr<ui_core_response_t> response):void {
    var allowed = self.commands()
    if !allowed.allows(command) { return }
    if command == EDIT_COMMAND_COPY || command == EDIT_COMMAND_CUT { self.copy_selection(ui) }
    var edited = false
    if command == EDIT_COMMAND_CUT {
        var selection = self.cursor.selection()
        edited = self.delete(ui, selection[0], selection[1], EDIT_JOIN_NEVER)
    } else if command == EDIT_COMMAND_PASTE {
        var clip = platform_native_clipboard_text()
        var text = ''
        if clip[0] { text = clip[1] }
        var flat = ui_text_input_flatten(text, self.multiline)
        edited = self.insert(ui, flat[0].ref(), flat[0].len(), EDIT_JOIN_NEVER)
        if flat[1] { flat[0].deinit() }
    } else if command == EDIT_COMMAND_SELECT_ALL {
        self.cursor = cursor_all(*self.value)
        self.has_goal = false
    }
    if command != EDIT_COMMAND_SELECT_ALL { ui.ctx.touch.has_owner = false }
    if edited { self.relayout() }
    if edited { response.changed = true }
    if command == EDIT_COMMAND_PASTE { response.pasted = true }
}

// Editor::keys: applies what was typed and the keys pressed this frame, and records a change or a
// submission in `response`.
fn ui_text_input_editor_t.keys(*self, ptr<ui_core_t> ui, ptr<ui_core_response_t> response):void {
    var multiline = self.multiline
    var read_only = self.read_only
    var password = self.layout.password
    var changed = false
    // Reported apart from the text, which an image on the clipboard leaves empty.
    var pasted = ui.ctx.input.widget_pasted()
    if !read_only && pasted { response.pasted = true }
    if !read_only {
        // A paste is an undo step of its own; typed text joins the typing before it.
        var join = EDIT_JOIN_TYPING
        if pasted { join = EDIT_JOIN_NEVER }
        var text = ui.ctx.input.widget_text()
        var flat = ui_text_input_flatten(text, multiline)
        if self.insert(ui, flat[0].ref(), flat[0].len(), join) {
            changed = true
            self.relayout()
        }
        if flat[1] { flat[0].deinit() }
    }
    var shift = ui.ctx.input.shift
    var keys = ui.ctx.input.widget_keys()
    var i = 0
    for i < keys.len() {
        var key = keys[i]
        i += 1
        var edited = false
        var guarded = read_only && (key == KEY_BACKSPACE || key == KEY_DELETE || key == KEY_CUT || key == KEY_UNDO || key == KEY_REDO)
        if guarded || (key == KEY_ENTER && multiline && read_only) {
            edited = false
        } else if key == KEY_BACKSPACE {
            var back = edit_backward(*self.value, self.cursor)
            edited = self.delete(ui, back[0], back[1], EDIT_JOIN_DELETING)
        } else if key == KEY_DELETE {
            var fwd = edit_forward(*self.value, self.cursor)
            edited = self.delete(ui, fwd[0], fwd[1], EDIT_JOIN_DELETING)
        } else if key == KEY_CUT && self.cursor.has_selection() && !password {
            self.copy_selection(ui)
            var selection = self.cursor.selection()
            edited = self.delete(ui, selection[0], selection[1], EDIT_JOIN_NEVER)
        } else if key == KEY_ENTER && multiline {
            [u8; 1] newline = [10]
            edited = self.insert(ui, &newline[0] as anyptr, 1, EDIT_JOIN_TYPING)
        } else if key == KEY_UNDO || key == KEY_REDO {
            var at = ui.ui_text_input_history_index(self.id)
            if at >= 0 {
                var history = &ui.ctx.text_inputs.histories[at].history
                self.same_head = 0
                self.same_foot = 0
                if key == KEY_UNDO {
                    edited = history.undo(self.value, &self.cursor)
                } else {
                    edited = history.redo(self.value, &self.cursor)
                }
            }
        }
        if edited {
            changed = true
            self.has_goal = false
            self.relayout()
            continue
        }
        self.navigate(ui, key, shift, response)
    }
    if changed { response.changed = true }
}

// Editor::navigate: moves the caret or the selection for `key`, or runs the key's command.
fn ui_text_input_editor_t.navigate(*self, ptr<ui_core_t> ui, int key, bool shift, ptr<ui_core_response_t> response):void {
    var value = *self.value
    var password = self.layout.password
    var caret = self.cursor.caret
    var row = self.lines.row_of(caret, self.cursor.affinity)
    var line = self.lines.at(row)
    // Only a vertical move keeps the preferred column; any other move sets it aside.
    var vertical = self.multiline && (key == KEY_UP || key == KEY_DOWN)
    var moving = key == KEY_LEFT || key == KEY_RIGHT || key == KEY_WORD_LEFT || key == KEY_WORD_RIGHT || key == KEY_HOME || key == KEY_END || key == KEY_UP || key == KEY_DOWN || key == KEY_SELECT_ALL
    if moving && !vertical { self.has_goal = false }
    if (key == KEY_LEFT || key == KEY_RIGHT) && self.cursor.has_selection() && !shift {
        // Each end is drawn against the selected text, at the edge of the selection.
        var range = self.cursor.selection()
        var p0 = self.layout.point(value, &self.lines, range[0], AFFINITY_AFTER)
        var p1 = self.layout.point(value, &self.lines, range[1], AFFINITY_BEFORE)
        var left_is_start = p0[0] <= p1[0]
        if p0[1] != p1[1] { left_is_start = !ui_text_input_is_rtl(ui_text_input_paragraph_dir(value, range[0])) }
        if left_is_start == (key == KEY_LEFT) {
            self.cursor.move_to_side(range[0], AFFINITY_AFTER, false)
        } else {
            self.cursor.move_to_side(range[1], AFFINITY_BEFORE, false)
        }
    } else if key == KEY_WORD_LEFT && password {
        self.cursor.move_to(0, shift)
    } else if key == KEY_WORD_RIGHT && password {
        self.cursor.move_to(value.len(), shift)
    } else if key == KEY_LEFT || key == KEY_RIGHT || key == KEY_WORD_LEFT || key == KEY_WORD_RIGHT {
        var right = key == KEY_RIGHT || key == KEY_WORD_RIGHT
        var word = key == KEY_WORD_LEFT || key == KEY_WORD_RIGHT
        var next = self.layout.horizontal(value, &self.lines, caret, self.cursor.affinity, right, word)
        self.cursor.move_to_side(next[0], next[1], shift)
    } else if key == KEY_HOME {
        self.cursor.move_to(line.start, shift)
    } else if key == KEY_END {
        // A soft wrap shares its index between two rows: stay at the end of this one.
        var wrapped = row + 1 < self.lines.len() && self.lines.at(row + 1).start == line.end
        var side = AFFINITY_BEFORE
        if wrapped { side = AFFINITY_ROW_END }
        self.cursor.move_to_side(line.end, side, shift)
    } else if (key == KEY_UP || key == KEY_DOWN) && self.multiline {
        var p = self.caret_point()
        // A short row clamps the caret, not the column the next row is entered at.
        if !self.has_goal {
            self.has_goal = true
            self.goal = p[0]
        }
        var x = self.goal
        var dy = 1.0 as f32
        if key == KEY_UP { dy = -1.0 }
        var target = p[1] + self.layout.advance * (dy + (0.5 as f32))
        var pos = 0
        var side2 = AFFINITY_BEFORE
        if target < 0.0 {
            pos = 0
        } else if target >= (self.lines.len() as f32) * self.layout.advance {
            pos = value.len()
        } else {
            var at = self.offset(x, target)
            pos = at[0]
            side2 = at[1]
        }
        self.cursor.move_to_side(pos, side2, shift)
    } else if key == KEY_UP {
        self.cursor.move_to(0, shift)
    } else if key == KEY_DOWN {
        self.cursor.move_to(value.len(), shift)
    } else if key == KEY_SELECT_ALL {
        self.cursor = cursor_all(value)
    } else if key == KEY_COPY && self.cursor.has_selection() && !password {
        self.copy_selection(ui)
    } else if key == KEY_ENTER {
        // A multiline Enter that could not insert a newline submits nothing.
        if !self.multiline { response.submitted = true }
    } else if key == KEY_ESCAPE && !ui.ctx.has_closer() {
        // With something open to close, such as a list under the text, Escape is for that.
        ui.ctx.focus.focus_set = false
        ui.ctx.focus.focus = 0
    }
}

// Editor::extent: how far the text scrolls, across and down, with room for the caret at the end
// of a line. A wrapped input scrolls only down, so a long text is not measured across.
fn ui_text_input_editor_t.extent(*self):(f32, f32) {
    if self.multiline {
        var across = 0.0 as f32
        if self.across { across = self.wrapped.widest() + ui_text_input_caret_room() }
        return (across, (self.lines.len() as f32) * self.layout.advance)
    }
    return (self.layout.shown_width(*self.value) + ui_text_input_caret_room(), self.layout.advance)
}

fn ui_text_input_fit(f32 pos, f32 len, f32 scroll_in, f32 extent, f32 view):f32 {
    var scroll = scroll_in
    if pos < scroll { scroll = pos }
    if pos + len - view > scroll { scroll = pos + len - view }
    var most = extent - view
    if most < 0.0 { most = 0.0 }
    if scroll > most { scroll = most }
    if scroll < 0.0 { scroll = 0.0 }
    return scroll
}

// Editor::scroll_to: scrolls so that the caret at `caret` stays inside a `view` of this size;
// `line` is the caret's height.
fn ui_text_input_editor_t.scroll_to(*self, f32 caret_x, f32 caret_y, f32 scroll_x, f32 scroll_y, f32 view_w, f32 view_h, f32 line):(f32, f32) {
    if view_w <= 0.0 || view_h <= 0.0 { return (scroll_x, scroll_y) }
    var extent = self.extent()
    var room = ui_text_input_caret_room()
    var x = 0.0 as f32
    if self.across {
        // Moved to the left out of view, among lines, to where the start of the line shows it.
        if self.multiline && caret_x < scroll_x && caret_x + room <= view_w {
            x = 0.0
        } else {
            x = ui_text_input_fit(caret_x, room, scroll_x, extent[0], view_w)
        }
    }
    var y = 0.0 as f32
    if self.multiline { y = ui_text_input_fit(caret_y, line, scroll_y, extent[1], view_h) }
    return (x, y)
}
