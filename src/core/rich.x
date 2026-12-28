mod core

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{
    BIDI_CLASS_AL, BIDI_CLASS_AN, BIDI_CLASS_R, BIDI_CLASS_RLE, BIDI_CLASS_RLI, BIDI_CLASS_RLO, TEXT_DIRECTION_LTR,
    TEXT_DIRECTION_RTL, font_t, font_ui, text_bidi_class, text_direction_is_rtl, text_utf8_at, text_view,
}
import cpui.src.render

// Port of crates/cpui/src/rich.rs: paragraphs of styled runs. Measuring across runs (RunWidths),
// the pieces each line draws (Line::lay_out), mapping between bytes and positions (Laid), and
// drawing (paint).
//
// A paragraph's runs lie end to end in Context::strings and share one size, so every line has the
// same height and advance. Lines are broken as plain text is (core/text_wrap_lines.x). Each line
// is then cut into pieces, one per run it crosses and direction it runs in, in visual order:
// every piece is shaped on its own in its run's font.
//
// Context::runs, links, pieces and line_order are ui_core_t's here, beside the strings and lines.
// FontSystem::measure is ui_core_t.measure_text; clusters, measure_line, caret_x and index_at are
// the shaped line of ui_text_input_shape, which comes in visual order.

// RunKind: what a run is, which decides its look; links and tags take input.
pub const RUN_KIND_TEXT = 0
// Monospaced on a tinted background.
pub const RUN_KIND_CODE = 1
// In the accent color.
pub const RUN_KIND_LINK = 2
// On a pill kept on one line.
pub const RUN_KIND_TAG = 3

// RING_GAP: room between a link's text and its focus ring.
pub const RICH_RING_GAP = 2.0

// Look: how a run is drawn, resolved from its settings, the paragraph and the theme.
pub type rich_look_t = struct {
    font_t font
    render.color_t color
    bool has_background
    render.color_t background
    // Room on each side of the text, inside the background.
    f32 pad
    f32 radius
    // Strength of the underline, 0–1.
    f32 underline
    bool line_through
}

// Run: a run of one style. Option fields are has_* flags, as elsewhere in this port.
pub type rich_run_t = struct {
    // Bytes in Context::strings.
    u32 text_start
    u32 text_end
    int kind
    // Set by the application; none takes the paragraph's or the kind's.
    bool has_weight
    u16 weight
    bool has_italic
    bool italic
    bool mono
    bool has_color
    render.color_t color
    bool has_background
    render.color_t background
    bool underline
    bool line_through
    // Set by the application; none takes the paragraph's.
    bool has_tabular_nums
    bool tabular_nums
    // Of a link or tag: the pointer over it (0–1), held on it, and its focus ring (0–1).
    f32 hover
    bool pressed
    f32 ring
    // Resolved when the paragraph is placed: what is drawn.
    rich_look_t look
}

// Run::new
pub fn rich_run_new(u32 start, u32 end, int kind):rich_run_t {
    var run = rich_run_t{text_start: start, text_end: end, kind: kind}
    run.look.font = font_ui(0.0)
    run.look.color = render.color_hex(0)
    return run
}

// Context::links: a link or tag in a paragraph, its id and index in Context::runs.
pub type rich_link_t = struct {
    u64 id
    u32 run
}

// Piece: a run's part of a line, shaped and drawn on its own.
pub type rich_piece_t = struct {
    // Bytes in Context::strings.
    u32 text_start
    u32 text_end
    // Index in Context::runs.
    u32 run
    // Line within the paragraph.
    u32 row
    // Left edge of the text from the paragraph's content left, and its width.
    f32 x
    f32 w
    bool rtl
    // Room drawn left and right of the text: a run's padding where it starts or ends here.
    f32 pad_left
    f32 pad_right
    // Whether it was shaped together with its neighbours, and so has to be drawn with them.
    bool grouped
}

fn rich_piece_t.dir(self):int {
    if self.rtl { return TEXT_DIRECTION_RTL }
    return TEXT_DIRECTION_LTR
}

// Piece::span: the text with its padding, from the content left.
pub fn rich_piece_t.span(self):(f32, f32) {
    return (self.x - self.pad_left, self.x + self.w + self.pad_right)
}

// Piece::tab_x: for the piece of a tab, as wide as to its stop whatever its font says, where byte
// `at` of it is from its left.
fn rich_piece_t.tab_x(self, int at):f32 {
    if (at == 0) != self.rtl { return 0.0 }
    return self.w
}

// Context::line_order: the parts of a line in one direction, in visual order.
pub type rich_order_t = struct {
    u32 lo
    u32 hi
    bool rtl
}

// The width of bytes lo..hi of `text` in `font`.
fn ui_core_t.rich_measure(*self, font_t font, string text, int lo, int hi):f32 {
    if hi <= lo { return 0.0 }
    var header = vec_t{}
    var s = text_view(&header, (text.ref() as int + lo) as anyptr, hi - lo)
    var mr = self.measure_text(font, s)
    if mr.status == 1 { return mr.width }
    return 0.0
}

// The width of `font`'s "0", the unit of tab stops.
fn ui_core_t.rich_digit(*self, font_t font):f32 {
    [u8; 1] zero = [48]
    var header = vec_t{}
    var s = text_view(&header, &zero[0] as anyptr, 1)
    var mr = self.measure_text(font, s)
    if mr.status == 1 { return mr.width }
    return 0.0
}

fn rich_has_tab(string text, int lo, int hi):bool {
    var i = lo
    for i < hi {
        if text[i] == 9 { return true }
        i += 1
    }
    return false
}

// RunWidths: measures ranges of a paragraph by its runs, for core/text_wrap_lines.x. The runs are
// ui.runs[first, end), in order and end to end; `base` is where the measured text starts in
// Context::strings and `font` the paragraph's own font, which sets the tab stops.
pub type rich_run_widths_t = struct {
    ptr<ui_core_t> ui
    int first
    int end
    u32 base
    font_t font
    // The run measured last, in which what is asked for next mostly lies, and the key of its font
    // (text_wrap_measure_t.key); 0 for none.
    int near
    u64 near_key
}

pub fn rich_run_widths_t.measure(*self):text_wrap_measure_t {
    var out = text_wrap_measure_custom_full(self as anyptr, rich_run_widths_width as text_wrap_width_fn_t, rich_run_widths_glued as text_wrap_glued_fn_t, text_wrap_no_whole as text_wrap_whole_fn_t)
    // The same text cut into the same runs has the same widths. The words of a tag stay together,
    // which the units kept do not know.
    var key = id_add(label_font_hash(self.font), (*self.ui).measure_rev)
    var i = self.first
    for i < self.end {
        var run = &self.ui.runs[i]
        if run.kind == RUN_KIND_TAG { return out }
        key = id_add(key, ((run.text_start - self.base) as u64) | (((run.text_end - self.base) as u64) << 32))
        key = id_add(id_add(key, label_font_hash(run.look.font)), label_f32_bits(run.look.pad) as u64)
        i += 1
    }
    out.key = key | (1 as u64)
    out.placed = true
    return out
}

// The width of bytes lo..hi of `text` in the font of run `i`, from the words known in that font.
fn rich_run_widths_t.part(*self, int i, string text, int lo, int hi):f32 {
    if self.near_key == 0 || self.near != i {
        self.near = i
        self.near_key = id_add(label_font_hash(self.ui.runs[i].look.font), (*self.ui).measure_rev) | (1 as u64)
    }
    return text_wrap_word_width(text, lo, hi, text_wrap_measure_keyed(self as anyptr, rich_run_widths_part as text_wrap_width_fn_t, self.near_key))
}

fn rich_run_widths_part(anyptr context, string text, int start, int end):f32 {
    var w = context as ptr<rich_run_widths_t>
    return w.ui.rich_measure(w.ui.runs[w.near].look.font, text, start, end)
}

// Whether run `i` of `w` is measured whole within a..b: no padding, no tab at its start, all inside.
fn rich_run_widths_whole(ptr<rich_run_widths_t> w, string text, int i, u32 a, u32 b):bool {
    var run = &w.ui.runs[i]
    if run.look.pad != 0.0 { return false }
    var at = (run.text_start - w.base) as int
    if at < text.len() && text[at] == 9 { return false }
    return run.text_start >= a && run.text_end <= b
}

// Measure::width for RunWidths. `text` is the paragraph, `start..end` the range in it.
fn rich_run_widths_width(anyptr context, string text, int start, int end):f32 {
    var w = context as ptr<rich_run_widths_t>
    var ui = w.ui
    var a = w.base + start as u32
    var b = w.base + end as u32
    if w.near_key != 0 {
        var near = &ui.runs[w.near]
        if a >= near.text_start && b <= near.text_end && a < b && !rich_has_tab(text, start, end) {
            var own = 0.0 as f32
            if a == near.text_start { own += near.look.pad }
            own += w.part(w.near, text, start, end)
            if b == near.text_end { own += near.look.pad }
            return own
        }
    }
    var first = w.first
    for first < w.end && ui.runs[first].text_end <= a {
        first += 1
    }
    var last = w.first
    for last < w.end && ui.runs[last].text_start < b {
        last += 1
    }
    var digit = 0.0 as f32
    if rich_has_tab(text, start, end) { digit = ui.rich_digit(w.font) }
    // A run the range cuts, one with padding, or one starting with a tab is measured on its own;
    // neighbours of one font that a letter joins across are measured as one line, as
    // Line::lay_out places and draws them.
    var out = 0.0 as f32
    var i = first
    for i < last {
        var run = ui.runs[i]
        var stop = i + 1
        if rich_run_widths_whole(w, text, i, a, b) {
            for stop < last {
                var prev = &ui.runs[stop - 1]
                var next = &ui.runs[stop]
                var joins = rich_run_widths_whole(w, text, stop, a, b) && rich_font_eq(next.look.font, run.look.font) && next.text_start == prev.text_end && rich_joined(text, (prev.text_end - w.base) as int)
                if !joins { break }
                stop += 1
            }
        }
        if stop - i > 1 {
            var lo = (run.text_start - w.base) as int
            var hi = (ui.runs[stop - 1].text_end - w.base) as int
            out += w.part(i, text, lo, hi)
            i = stop
            continue
        }
        var from = a
        if run.text_start > from { from = run.text_start }
        var to = b
        if run.text_end < to { to = run.text_end }
        if from < to {
            if from == run.text_start { out += run.look.pad }
            // Each part between tabs, a tab reaching its stop.
            var seg = (from - w.base) as int
            var j = seg
            var piece_end = (to - w.base) as int
            for j <= piece_end {
                if j == piece_end || text[j] == 9 {
                    out += w.part(i, text, seg, j)
                    if j < piece_end { out = render.text_tab_stop(out, digit) }
                    seg = j + 1
                }
                j += 1
            }
            if to == run.text_end { out += run.look.pad }
        }
        i += 1
    }
    return out
}

// Measure::glued for RunWidths: whether byte `at` of the paragraph is inside a tag, which keeps
// its words together and breaks beside.
fn rich_run_widths_glued(anyptr context, int at_in):bool {
    var w = context as ptr<rich_run_widths_t>
    var at = w.base + at_in as u32
    var i = w.first
    for i < w.end && w.ui.runs[i].text_end <= at {
        i += 1
    }
    if i >= w.end { return false }
    return w.ui.runs[i].kind == RUN_KIND_TAG && w.ui.runs[i].text_start < at
}

// Font's ==.
fn rich_font_eq(font_t a, font_t b):bool {
    return label_font_eq(&a, &b)
}

// joined: whether the characters meeting at byte `at` of `text` are shaped as one, so that a
// letter takes the form its neighbours give it. Only letters join, and none of them is ASCII, so a
// seam of ASCII on either side is laid out, measured and drawn run by run as any other. Every
// byte of a character outside ASCII is 0x80 or above.
fn rich_joined(string text, int at):bool {
    if at <= 0 || at >= text.len() { return false }
    return text[at - 1] >= 128 && text[at] >= 128
}

// has_rtl: whether bytes lo..hi of `text` have a character that runs right to left, or starts
// text that does.
pub fn rich_has_rtl(string text, int lo, int hi):bool {
    // Every such character is outside ASCII and Latin-1.
    var high = false
    var i = lo
    for i < hi {
        if text[i] >= 0xd6 {
            high = true
            break
        }
        i += 1
    }
    if !high { return false }
    i = lo
    for i < hi {
        var c = text_utf8_at(text, i)
        var cls = text_bidi_class(c[0])
        if cls == BIDI_CLASS_R || cls == BIDI_CLASS_AL || cls == BIDI_CLASS_AN || cls == BIDI_CLASS_RLE || cls == BIDI_CLASS_RLO || cls == BIDI_CLASS_RLI { return true }
        i = c[1]
    }
    return false
}

// The run of a visual run's runs at `k`, left to right: first + k, or from the last when rtl.
fn rich_nth(int first, int last, bool rtl, int k):int {
    if rtl { return last - 1 - k }
    return first + k
}

// Line::keeps: run `i` is placed with its neighbours only without padding or a tab at its start,
// and all inside lo..hi.
fn ui_core_t.rich_keeps(*self, int i, u32 lo, u32 hi):bool {
    var run = &self.runs[i]
    if run.look.pad != 0.0 { return false }
    if self.strings[run.text_start as int] == 9 { return false }
    return run.text_start >= lo && run.text_end <= hi
}

// Line::lay_out: appends the pieces of the line a..b of Context::strings, row `row` of a paragraph
// running in `dir`, to Context::pieces in visual order, from x 0, and returns its width. The
// paragraph's runs are runs[first, end) and `font` its own font, which orders mixed directions.
pub fn ui_core_t.rich_lay_out(*self, int first_run, int end_run, font_t font, u32 a, u32 b, int dir, u32 row):f32 {
    var header = vec_t{}
    var text = self.text_view(&header, ui_core_range_t{start: a, end: b})
    frame_vec_clear(&self.line_order)
    if text_direction_is_rtl(dir) || rich_has_rtl(text, 0, text.len()) {
        // The renderer's reordering of the whole line, merged into runs of one direction.
        var layout = self.ui_text_input_shape(font, text, dir)
        if layout.status == 1 {
            var ci = 0
            for ci < layout.line.clusters.len() {
                var c = layout.line.clusters[ci]
                var lo = a + c.start
                var hi = a + c.end
                var n = self.line_order.len()
                if n == 0 {
                    self.line_order.push(rich_order_t{lo: lo, hi: hi, rtl: c.rtl})
                } else {
                    var last = &self.line_order[n - 1]
                    if last.rtl != c.rtl || self.strings[lo as int] == 9 || self.strings[last.lo as int] == 9 {
                        self.line_order.push(rich_order_t{lo: lo, hi: hi, rtl: c.rtl})
                    } else if c.rtl && hi == last.lo {
                        last.lo = lo
                    } else if !c.rtl && lo == last.hi {
                        last.hi = hi
                    } else {
                        self.line_order.push(rich_order_t{lo: lo, hi: hi, rtl: c.rtl})
                    }
                }
                ci += 1
            }
        }
    } else {
        var from = a
        var t = 0
        for t < text.len() {
            if text[t] == 9 {
                var at = a + t as u32
                if from < at { self.line_order.push(rich_order_t{lo: from, hi: at}) }
                self.line_order.push(rich_order_t{lo: at, hi: at + 1})
                from = at + 1
            }
            t += 1
        }
        if from < b { self.line_order.push(rich_order_t{lo: from, hi: b}) }
    }
    var digit = 0.0 as f32
    if rich_has_tab(text, 0, text.len()) { digit = self.rich_digit(font) }
    var x = 0.0 as f32
    var oi = 0
    for oi < self.line_order.len() {
        var part = self.line_order[oi]
        var lo = part.lo
        var hi = part.hi
        var rtl = part.rtl
        var first = first_run
        for first < end_run && self.runs[first].text_end <= lo {
            first += 1
        }
        var last = first_run
        for last < end_run && self.runs[last].text_start < hi {
            last += 1
        }
        var count = last - first
        // A run this visual run cuts, one with padding, or one starting with a tab is placed on
        // its own; neighbours that share a font are shaped together where a letter joins across
        // the seam, so a word split by a style change keeps its joined forms.
        var at = 0
        for at < count {
            var stop = at + 1
            var lead = rich_nth(first, last, rtl, at)
            if self.rich_keeps(lead, lo, hi) {
                var group_font = self.runs[lead].look.font
                for stop < count {
                    var prev = self.runs[rich_nth(first, last, rtl, stop - 1)]
                    var nexti = rich_nth(first, last, rtl, stop)
                    var next = self.runs[nexti]
                    var seam = prev.text_end
                    if rtl { seam = prev.text_start }
                    var adjacent = prev.text_end == next.text_start
                    if rtl { adjacent = next.text_end == prev.text_start }
                    var joins = self.rich_keeps(nexti, lo, hi) && rich_font_eq(next.look.font, group_font) && rich_joined(self.strings, seam as int) && adjacent
                    if !joins { break }
                    stop += 1
                }
            }
            if stop - at == 1 {
                var run = self.runs[lead]
                var from = lo
                if run.text_start > from { from = run.text_start }
                var to = hi
                if run.text_end < to { to = run.text_end }
                if from < to {
                    var pad = run.look.pad
                    var starts = from == run.text_start
                    var ends = to == run.text_end
                    var left = starts
                    var right = ends
                    if rtl {
                        left = ends
                        right = starts
                    }
                    var pad_left = 0.0 as f32
                    if left { pad_left = pad }
                    var pad_right = 0.0 as f32
                    if right { pad_right = pad }
                    var w = 0.0 as f32
                    if self.strings[from as int] == 9 {
                        w = render.text_tab_stop(x + pad_left, digit) - (x + pad_left)
                    } else {
                        w = self.rich_measure(run.look.font, self.strings, from as int, to as int)
                    }
                    self.pieces.push(rich_piece_t{text_start: from, text_end: to, run: lead as u32, row: row, x: x + pad_left, w: w, rtl: rtl, pad_left: pad_left, pad_right: pad_right})
                    x += pad_left + w + pad_right
                }
            } else {
                x += self.rich_lay_out_group(first, last, rtl, at, stop, row, x)
            }
            at = stop
        }
        oi += 1
    }
    return x
}

// Line::lay_out for a group of runs shaped together: shapes it once and gives each run the band
// its clusters take. Clusters come in visual order, one run after another. Returns the room the
// group takes, that of the line it is drawn as.
fn ui_core_t.rich_lay_out_group(*self, int first, int last, bool rtl, int at, int stop, u32 row, f32 x):f32 {
    var font = self.runs[rich_nth(first, last, rtl, at)].look.font
    var dir = TEXT_DIRECTION_LTR
    if rtl { dir = TEXT_DIRECTION_RTL }
    var g_lo = 0xffffffff as u32
    var g_hi = 0 as u32
    var k = at
    for k < stop {
        var run = &self.runs[rich_nth(first, last, rtl, k)]
        if run.text_start < g_lo { g_lo = run.text_start }
        if run.text_end > g_hi { g_hi = run.text_end }
        k += 1
    }
    var header = vec_t{}
    var span = self.text_view(&header, ui_core_range_t{start: g_lo, end: g_hi})
    var layout = self.ui_text_input_shape(font, span, dir)
    if layout.status != 1 { return 0.0 }
    var pos = at
    var band_lo = 3.4028235e38 as f32
    var band_hi = -3.4028235e38 as f32
    var ci = 0
    for ci < layout.line.clusters.len() {
        var c = layout.line.clusters[ci]
        // Clusters come left to right, so a run of a right-to-left group is done once the cluster
        // reaches back past its first byte; a left-to-right one once the cluster moves past its
        // last.
        for pos + 1 < stop {
            var run_at = rich_nth(first, last, rtl, pos)
            var done = (self.runs[run_at].text_end - g_lo) <= c.start
            if rtl { done = (self.runs[run_at].text_start - g_lo) >= c.end }
            if !done { break }
            if band_hi > band_lo {
                var r = self.runs[run_at]
                self.pieces.push(rich_piece_t{text_start: r.text_start, text_end: r.text_end, run: run_at as u32, row: row, x: x + band_lo, w: band_hi - band_lo, rtl: rtl, grouped: true})
            }
            band_lo = 3.4028235e38 as f32
            band_hi = -3.4028235e38 as f32
            pos += 1
        }
        if c.x < band_lo { band_lo = c.x }
        if c.x + c.w > band_hi { band_hi = c.x + c.w }
        ci += 1
    }
    var last_at = rich_nth(first, last, rtl, pos)
    if band_hi > band_lo {
        var r2 = self.runs[last_at]
        self.pieces.push(rich_piece_t{text_start: r2.text_start, text_end: r2.text_end, run: last_at as u32, row: row, x: x + band_lo, w: band_hi - band_lo, rtl: rtl, grouped: true})
    }
    // The group takes the room the line it is drawn as takes, so what follows it starts where it
    // does.
    return layout.width
}

// first_top: the top of the first line in the content box `inner`. A single line sits in its
// middle, as plain text does.
pub fn rich_first_top(render.rect_t inner, int lines, f32 line):f32 {
    if lines == 0 || lines == 1 { return inner.y + (inner.h - line) / 2.0 }
    return inner.y
}

// Laid: a laid-out paragraph, for mapping between bytes and window positions. Its runs are
// Context::runs[runs], its pieces Context::pieces[pieces] and its lines Context::lines[lines].
pub type rich_laid_t = struct {
    ui_core_range_t runs
    ui_core_range_t pieces
    ui_core_range_t lines
    // Start of the paragraph in Context::strings.
    u32 start
    // Content top left, in window coordinates.
    f32 left
    f32 top
    f32 line
    f32 advance
}

// Laid::row_pieces: the pieces of line `row`, as a range of Context::pieces.
fn rich_laid_t.row_pieces(*self, ptr<ui_core_t> ui, int row):(int, int) {
    var from = self.pieces.start as int
    var end = self.pieces.end as int
    for from < end && (ui.pieces[from].row as int) < row {
        from += 1
    }
    var to = from
    for to < end && (ui.pieces[to].row as int) <= row {
        to += 1
    }
    return (from, to)
}

// Laid::offset: the nearest byte position, from the paragraph's start, to the window point.
fn rich_laid_t.offset(*self, ptr<ui_core_t> ui, f32 x_in, f32 y):int {
    var count = (self.lines.end - self.lines.start) as int
    if count == 0 { return 0 }
    var last = count - 1
    // Above the top is the first line.
    var f = libc.floorf((y - self.top) / self.advance)
    var row = 0
    if f > 0.0 { row = f as int }
    if row > last { row = last }
    var a = ui.text_lines[self.lines.start as int + row].start
    var span = self.row_pieces(ui, row)
    var x = x_in - self.left
    // The piece under x, else the nearest one.
    var found = -1
    var k = span[0]
    for k < span[1] {
        var s = ui.pieces[k].span()
        if x < s[1] {
            found = k
            break
        }
        k += 1
    }
    if found < 0 { found = span[1] - 1 }
    if found < span[0] { return (a - self.start) as int }
    var piece = ui.pieces[found]
    var header = vec_t{}
    var s2 = ui.text_view(&header, ui_core_range_t{start: piece.text_start, end: piece.text_end})
    var at = 0
    if s2.len() == 1 && s2[0] == 9 {
        if (x - piece.x > piece.w / 2.0) != piece.rtl { at = 1 }
    } else {
        var layout = ui.ui_text_input_shape(ui.runs[piece.run as int].look.font, s2, piece.dir())
        if layout.status == 1 { at = layout.line.index_at(s2, x - piece.x) }
    }
    return (piece.text_start - self.start) as int + at
}

// Laid::point: the window x, line top and bottom of byte `pos` from the paragraph's start. At a
// line break, `end` picks the earlier line.
fn rich_laid_t.point(*self, ptr<ui_core_t> ui, int pos, bool end):touch_end_t {
    var at = self.start + pos as u32
    var count = (self.lines.end - self.lines.start) as int
    var row = count - 1
    if row < 0 { row = 0 }
    var i = 0
    for i < count {
        var b = ui.text_lines[self.lines.start as int + i].end
        if (end && at <= b) || (!end && at < b) {
            row = i
            break
        }
        i += 1
    }
    var y = self.top + (row as f32) * self.advance
    var span = self.row_pieces(ui, row)
    var found = -1
    var k = span[0]
    for k < span[1] {
        var p = &ui.pieces[k]
        if p.text_start < at && at <= p.text_end {
            found = k
            break
        }
        k += 1
    }
    if found < 0 {
        k = span[0]
        for k < span[1] {
            if ui.pieces[k].text_start == at {
                found = k
                break
            }
            k += 1
        }
    }
    var x = 0.0 as f32
    if found >= 0 {
        var piece = ui.pieces[found]
        var header = vec_t{}
        var s = ui.text_view(&header, ui_core_range_t{start: piece.text_start, end: piece.text_end})
        var index = (at - piece.text_start) as int
        x = piece.x
        if s.len() == 1 && s[0] == 9 {
            x += piece.tab_x(index)
        } else {
            var layout = ui.ui_text_input_shape(ui.runs[piece.run as int].look.font, s, piece.dir())
            if layout.status == 1 { x += layout.line.caret_x(s, index) }
        }
    } else if span[0] < span[1] {
        x = ui.pieces[span[0]].span()[0]
    }
    return touch_end(self.left + x, y, y + self.line)
}

// Context::laid: the lines of the paragraph of runs at `node`, for mapping bytes and positions.
// Only for a node whose content is Rich.
fn ui_core_t.rich_laid(*self, u32 node):rich_laid_t {
    var el = &self.elements[node as int]
    var rich = self.rich_of(el)
    var n = &self.tree.nodes[node as int]
    var inner = n.content_in(n.rect)
    var lines = (el.text_lines_end - el.text_lines_start) as int
    return rich_laid_t{
        runs: rich.runs,
        pieces: rich.pieces,
        lines: ui_core_range_t{start: el.text_lines_start, end: el.text_lines_end},
        start: el.text.start,
        left: inner.x,
        top: rich_first_top(inner, lines, el.text_line_box.line),
        line: el.text_line_box.line,
        advance: el.text_line_box.advance,
    }
}

// Draws bytes `s` in `font` and direction `dir` from x on the baseline y, as Frame::text_line.
fn rich_text_line(ptr<render.frame_t> f, ptr<paint_text_source_t> src, font_t font, f32 x, f32 y, string s, int dir, render.color_t color, render.rect_t clip) {
    if src.has_system {
        var layout = render.text_system_layout_font(src.system, font, s, dir)
        render.frame_text_draw_system_layout(f, src.system, layout, x, y, color, clip, src.supersample)
    } else {
        (*f).text(font, x, y, s, color, clip)
    }
}

// ShapedLine::cut: the clusters of `line` whose first byte is in lo..hi, which are one stretch of
// the line in visual order, their glyphs and the pens where they start and end. Nothing starting in
// the range puts it where the next cluster in byte order lies.
fn rich_line_cut(ptr<render.shaped_line_t> line, int lo, int hi):render.line_cut_t {
    var n = line.clusters.len()
    var low = n
    var high = 0
    var found = false
    // The cluster with the least first byte at or past lo: where an empty range lies.
    var next = n
    var next_start = 0
    var i = 0
    for i < n {
        var start = line.clusters[i].start as int
        if start >= lo && start < hi {
            if i < low { low = i }
            if i + 1 > high { high = i + 1 }
            found = true
        }
        if start >= lo && (next == n || start < next_start) {
            next = i
            next_start = start
        }
        i += 1
    }
    if !found {
        low = next
        high = next
    }
    var g0 = line.glyphs.len()
    if low < n { g0 = line.clusters[low].glyph as int }
    var g1 = line.glyphs.len()
    if high < n { g1 = line.clusters[high].glyph as int }
    var p0 = line.width
    if low < n { p0 = line.clusters[low].pen }
    var p1 = line.width
    if high < n { p1 = line.clusters[high].pen }
    return render.line_cut_t{cluster_start: low, cluster_end: high, glyph_start: g0, glyph_end: g1, start: p0, end: p1}
}

// Frame::text_line_in: of the line `span` shaped in `dir`, draws the glyphs of bytes lo..hi in
// `color` so that they start at x, each where the whole line puts it, and returns the x where they
// end. The whole line is shaped and squeezed, then only the range's glyphs are drawn: a group of
// runs shows each run's color over its own bytes.
fn rich_text_line_in(ptr<render.frame_t> f, ptr<paint_text_source_t> src, font_t font, f32 x, f32 y, string span, int lo, int hi, int dir, render.color_t color, render.rect_t clip):f32 {
    if !src.has_system { return x }
    var layout = render.text_system_layout_font(src.system, font, span, dir)
    if !f.has_glyphs || layout.status != 1 { return x }
    // The glyphs are keyed by the ink they are drawn in.
    f.ink(color)
    var cut = rich_line_cut(&layout.line, lo, hi)
    var origin = x - cut.start
    render.text_system_rasterize(f, src.system, layout, origin, src.supersample)
    var part = layout
    part.line.glyphs = vec<render.line_glyph_t>.alloc(&ac.heap, render.line_glyph_t{}, 0)
    var g = cut.glyph_start
    for g < cut.glyph_end {
        part.line.glyphs.push(layout.line.glyphs[g])
        g += 1
    }
    (*f).draw_shaped_line(part.line, part.size, origin, y, color, clip)
    part.line.glyphs.deinit()
    return x + cut.end - cut.start
}

// paint: draws the paragraph of runs `el` whose content box is `inner`.
fn ui_core_t.rich_paint(*self, ptr<render.frame_t> f, ptr<paint_text_source_t> src, ptr<ui_core_content_t> el, render.rect_t inner, render.rect_t clip) {
    var rich = self.rich_of(el)
    var lb = el.text_line_box
    var mm = ui_core_measure_metrics_ref(&self.measure_model, el.font)
    var m = mm[1]
    var sel_lo = el.text.start + el.selection.start
    var sel_hi = el.text.start + el.selection.end
    var lines = (el.text_lines_end - el.text_lines_start) as int
    var top = rich_first_top(inner, lines, lb.line)
    var scale = (*f).scale
    var theme = self.theme
    // Backgrounds of runs cover the glyphs, not the room around them; then the selection.
    var k = rich.pieces.start as int
    for k < rich.pieces.end as int {
        var piece = self.pieces[k]
        var look = self.runs[piece.run as int].look
        if look.has_background {
            var box = rich_piece_box(piece, inner, top, lb)
            var r = look.radius
            if r > box.h / 2.0 { r = box.h / 2.0 }
            // A run broken across lines is square where it breaks.
            var l = 0.0 as f32
            if piece.pad_left > 0.0 { l = r }
            var rr = 0.0 as f32
            if piece.pad_right > 0.0 { rr = r }
            (*f).rect_clipped(box, render.corners_from(l, rr, rr, l), look.background, clip)
        }
        var lo = sel_lo
        if piece.text_start > lo { lo = piece.text_start }
        var hi = sel_hi
        if piece.text_end < hi { hi = piece.text_end }
        if lo < hi {
            var header = vec_t{}
            var s = self.text_view(&header, ui_core_range_t{start: piece.text_start, end: piece.text_end})
            var row_top = top + (piece.row as f32) * lb.advance
            if s.len() == 1 && s[0] == 9 {
                (*f).rect_clipped(render.rect_new(inner.x + piece.x, row_top, piece.w, lb.line), render.corners_all(0.0), theme.selection, clip)
            } else {
                var layout = paint_sw_input_layout(src, look.font, s, piece.dir())
                paint_sw_input_bands(f, &layout, s, (lo - piece.text_start) as int, (hi - piece.text_start) as int, inner.x + piece.x, row_top, lb.line, false, theme.selection, clip)
            }
        }
        k += 1
    }
    // Neighbouring pieces that were shaped together are drawn together, so that letters joined
    // across a style change keep their joined forms; each is still drawn in its own color.
    var i = rich.pieces.start as int
    var end = rich.pieces.end as int
    for i < end {
        var piece2 = self.pieces[i]
        var look2 = self.runs[piece2.run as int].look
        var stop = i + 1
        for stop < end {
            var prev = &self.pieces[stop - 1]
            var next = &self.pieces[stop]
            if !(prev.grouped && next.grouped && next.row == prev.row) { break }
            stop += 1
        }
        var y = paint_baseline_of(top + (piece2.row as f32) * lb.advance, m, lb.line, scale)
        if stop - i == 1 {
            var h2 = vec_t{}
            var s2 = self.text_view(&h2, ui_core_range_t{start: piece2.text_start, end: piece2.text_end})
            rich_text_line(f, src, look2.font, inner.x + piece2.x, y, s2, piece2.dir(), look2.color, clip)
        } else {
            // The group was shaped as one line, so each run shows its own color over its own bytes
            // of it, placed exactly where that line puts it.
            var g_lo = piece2.text_start
            var g_hi = piece2.text_end
            var q = i
            for q < stop {
                if self.pieces[q].text_start < g_lo { g_lo = self.pieces[q].text_start }
                if self.pieces[q].text_end > g_hi { g_hi = self.pieces[q].text_end }
                q += 1
            }
            var h3 = vec_t{}
            var span = self.text_view(&h3, ui_core_range_t{start: g_lo, end: g_hi})
            // In visual order, each range ends at the next drawing origin, even when punctuation
            // shares space across a color change.
            var gx = inner.x + piece2.x
            q = i
            for q < stop {
                var qp = self.pieces[q]
                var color = self.runs[qp.run as int].look.color
                gx = rich_text_line_in(f, src, look2.font, gx, y, span, (qp.text_start - g_lo) as int, (qp.text_end - g_lo) as int, piece2.dir(), color, clip)
                q += 1
            }
        }
        i = stop
    }
    // Underlines and lines through.
    k = rich.pieces.start as int
    for k < rich.pieces.end as int {
        var piece3 = self.pieces[k]
        var look3 = self.runs[piece3.run as int].look
        var y3 = paint_baseline_of(top + (piece3.row as f32) * lb.advance, m, lb.line, scale)
        var x3 = inner.x + piece3.x
        var rmm = ui_core_measure_metrics_ref(&self.measure_model, look3.font)
        var rm = rmm[1]
        var thickness = look3.font.size / 14.0
        if thickness < 1.0 { thickness = 1.0 }
        if look3.underline > 0.0 {
            var dy = rm.descent * 0.4
            if dy < 1.0 { dy = 1.0 }
            var under = paint_rule(render.rect_new(x3, y3 + dy, piece3.w, thickness), scale)
            (*f).rect_clipped(under, render.corners_all(0.0), look3.color.alpha(look3.color.a * look3.underline), clip)
        }
        if look3.line_through {
            var mid = y3 - rm.x_height / 2.0 - thickness / 2.0
            var through = paint_rule(render.rect_new(x3, mid, piece3.w, thickness), scale)
            (*f).rect_clipped(through, render.corners_all(0.0), look3.color, clip)
        }
        k += 1
    }
    // Focus rings of links and tags.
    k = rich.pieces.start as int
    for k < rich.pieces.end as int {
        var piece4 = self.pieces[k]
        var run = self.runs[piece4.run as int]
        if run.ring > 0.0 {
            // A link has no padding of its own: leave a little room beside its text.
            var gap = RICH_RING_GAP as f32
            if run.look.pad > 0.0 { gap = 0.0 }
            var rect = rich_piece_box(piece4, inner, top, lb).inset(-gap, 0.0)
            var w = 3.0 as f32
            var ring = theme.ring.alpha(theme.ring.a * run.ring)
            var radius = run.look.radius
            if radius > rect.h / 2.0 { radius = rect.h / 2.0 }
            radius += w / 2.0
            [render.stroke_t; 8] path = [render.stroke_t{}, render.stroke_t{}, render.stroke_t{}, render.stroke_t{}, render.stroke_t{}, render.stroke_t{}, render.stroke_t{}, render.stroke_t{}]
            render.stroke_rounded_rect(&path[0], rect.inset(-w / 2.0, -w / 2.0), render.corners_all(radius))
            (*f).stroke(&path[0], 8, w, ring, clip)
        }
        k += 1
    }
    if rich.has_ellipsis {
        var ey = paint_baseline_of(top + ((lines - 1) as f32) * lb.advance, m, lb.line, scale)
        if lines == 0 { ey = paint_baseline_of(top, m, lb.line, scale) }
        var ell = ui_core_ellipsis()
        rich_text_line(f, src, el.font, inner.x + rich.ellipsis, ey, ell, TEXT_DIRECTION_LTR, el.color, clip)
    }
}

// paint's box_of: the glyphs of `piece` with its padding, in window coordinates.
fn rich_piece_box(rich_piece_t piece, render.rect_t inner, f32 top, line_box_t lb):render.rect_t {
    var span = piece.span()
    var y = top + (piece.row as f32) * lb.advance + lb.glyph_top()
    return render.rect_new(inner.x + span[0], y, span[1] - span[0], lb.glyphs)
}
