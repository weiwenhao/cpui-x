mod core

import libc
import reflect.{vec_t}
import cpui.src.font.{TEXT_DIRECTION_LTR, font_system_t, font_t, text_direction_is_rtl, text_metrics_t}
import cpui.src.render

// What changes in a text of several lines that stays where it is. damage.rs draws a changed node again whole; here its
// lines are compared with those of the frame painted last (ui_core_before_t) one by one, as editors and browsers do, and
// only the rows that differ are damaged: typing, selecting and a blinking caret touch a line or two of a page.

// Parts apart from each other that are declared one by one; past them the last ones become one.
const DAMAGE_ROWS_RUNS = 4
// The area, in points, that may be drawn in vain to declare two rows as one.
const DAMAGE_ROWS_NEAR = 1024.0
// So many rows are looked at even when all of them changed: of a label that wraps anew the first one ends elsewhere.
const DAMAGE_ROWS_FEW = 4
// With more rows than this changed, the node is drawn again whole.
const DAMAGE_ROWS_MOST = 16

// The part of a row that a selection covers, in bytes from its start, and whether the line's end is in it.
type damage_part_t = struct {
    int lo
    int hi
    bool tail
}

// A text as one of the two frames shows it.
type damage_rows_t = struct {
    string strings
    // Its `count` lines, ranges of `strings`: `have` of them, from line `first` on.
    ptr<ui_core_range_t> lines
    int count
    int first
    int have
    // Where the text starts in `strings`.
    u32 start
    // The selection, in bytes of `strings`; `tails` when it takes in the ends of lines.
    u32 sel_start
    u32 sel_end
    bool tails
    // The last line ends in an ellipsis.
    bool ellipsis
    ptr<ui_text_input_highlight_t> marks
    int marks_len
    text_wrap_paragraphs_t paragraphs
    // Of the text of `paragraphs`.
    vec_t header
}

fn damage_rows_t.line(*self, int k):ptr<ui_core_range_t> {
    return (self.lines as anyptr as int + (k - self.first) * @sizeof(ui_core_range_t)) as anyptr as ptr<ui_core_range_t>
}

// Whether row k is there, if there is one.
fn damage_rows_t.holds(*self, int k):bool { return k >= self.count || (k >= self.first && k < self.first + self.have) }

fn damage_rows_t.mark(*self, int k):ptr<ui_text_input_highlight_t> {
    return (self.marks as anyptr as int + k * @sizeof(ui_text_input_highlight_t)) as anyptr as ptr<ui_text_input_highlight_t>
}

// The part of row `line` from `from` to `to`, as paint_sw_input_line and paint_sw_label_sel cut it.
fn damage_rows_t.selected(*self, ptr<ui_core_range_t> line):damage_part_t {
    var none = damage_part_t{}
    if self.sel_start >= self.sel_end { return none }
    var lo = self.sel_start
    if lo < line.start { lo = line.start }
    var hi = self.sel_end
    if hi > line.end { hi = line.end }
    var tail = self.tails && self.sel_start <= line.end && self.sel_end > line.end
    if lo >= hi && !tail { return none }
    if lo > line.end { lo = line.end }
    if hi < lo { hi = lo }
    return damage_part_t{lo: (lo - line.start) as int, hi: (hi - line.start) as int, tail: tail}
}

// Whether the highlights behind row `a` of the one and `b` of the other are the same.
fn damage_marks_same(ptr<damage_rows_t> now, ptr<ui_core_range_t> a, ptr<damage_rows_t> then, ptr<ui_core_range_t> b):bool {
    var i = 0
    var j = 0
    for true {
        var x = now.next_mark(a, &i)
        var y = then.next_mark(b, &j)
        if x.hi != y.hi || x.lo != y.lo { return false }
        if x.lo >= x.hi { return true }
        if !color_same_bits(&now.mark(i - 1).color, &then.mark(j - 1).color) { return false }
    }
    return true
}

// The next highlight from `at` on that covers some of row `line`: empty after the last one.
fn damage_rows_t.next_mark(*self, ptr<ui_core_range_t> line, ptr<int> at):damage_part_t {
    for *at < self.marks_len {
        var mark = self.mark(*at)
        *at += 1
        var lo = self.start + mark.start
        if lo < line.start { lo = line.start }
        var hi = self.start + mark.end
        if hi > line.end { hi = line.end }
        if lo < hi { return damage_part_t{lo: (lo - line.start) as int, hi: (hi - line.start) as int} }
    }
    return damage_part_t{}
}

// Whether row k looks the same in both, its place aside.
fn damage_row_same(ptr<damage_rows_t> now, ptr<damage_rows_t> then, int k):bool {
    if k >= now.count || k >= then.count { return false }
    var a = now.line(k)
    var b = then.line(k)
    var n = (a.end - a.start) as int
    if n != (b.end - b.start) as int { return false }
    if (now.ellipsis && k + 1 == now.count) != (then.ellipsis && k + 1 == then.count) { return false }
    if n > 0 && !bytes_same((now.strings.ref() as int + a.start as int) as anyptr, (then.strings.ref() as int + b.start as int) as anyptr, 0, n) { return false }
    var p = now.selected(a)
    var q = then.selected(b)
    if p.lo != q.lo || p.hi != q.hi || p.tail != q.tail { return false }
    // Which way it runs goes by the first letter of its paragraph, which may stand rows above.
    if now.paragraphs.dir((a.start - now.start) as int) != then.paragraphs.dir((b.start - then.start) as int) { return false }
    return damage_marks_same(now, a, then, b)
}

// What rows are drawn with, alike in both frames.
type damage_rows_look_t = struct {
    ptr<font_system_t> system
    int detail
    render.frame_t frame
    font_t font
    render.color_t color
    int align
    render.rect_t inner
    render.rect_t area
    // The top of the first row, from one to the next, and how high one is.
    f32 top
    f32 advance
    f32 line
    // The baseline of a row: that of the first and an advance for each (a label), or each on its own (an input).
    f32 baseline
    text_metrics_t metrics
    // The one line of a label lies in the middle of its box, and `ink` is where that is.
    bool single
    render.rect_t ink
    bool input
    f32 scroll_x
}

// The bytes of a row whose selection differs: all that one of the two covers, or what lies between the ends that moved.
fn damage_part_t.unlike(*self, ptr<damage_part_t> other):damage_part_t {
    if self.lo >= self.hi { return *other }
    if other.lo >= other.hi { return *self }
    var all = damage_part_t{lo: self.lo, hi: self.hi}
    if other.lo < all.lo { all.lo = other.lo }
    if other.hi > all.hi { all.hi = other.hi }
    if self.lo == other.lo { all.lo = self.hi + other.hi - all.hi }
    if self.hi == other.hi { all.hi = self.lo + other.lo - all.lo }
    return all
}

// Where row k, in both frames, differs, from the start of the row: `from`..`to`, all after `from` when `to` is 0. False when
// that is not told.
fn damage_rows_look_t.across(*self, ptr<damage_rows_t> now, ptr<damage_rows_t> then, int k, ptr<f32> from, ptr<f32> to):bool {
    var a = now.line(k)
    var b = then.line(k)
    var header = vec_t{}
    var header_then = vec_t{}
    var text = context_damage_view(&header, now.strings, *a)
    var text_then = context_damage_view(&header_then, then.strings, *b)
    var dir = now.paragraphs.dir((a.start - now.start) as int)
    if text_direction_is_rtl(dir) || dir != then.paragraphs.dir((b.start - then.start) as int) { return false }
    var layout = render.text_system_layout_font(self.system, self.font, text, dir)
    var layout_then = render.text_system_layout_font(self.system, self.font, text_then, dir)
    if layout.status != 1 || layout_then.status != 1 || layout.line.rtl || layout_then.line.rtl { return false }
    // An em for what leans out of its place.
    var em = self.font.size
    *from = -em
    *to = 0.0 as f32
    if !damage_marks_same(now, a, then, b) { return true }
    var none = context_damage_maxf(layout.width, layout_then.width) + em
    var (first, last) = context_damage_glyphs_differ(&layout.line, &layout_then.line, em, none)
    var p = now.selected(a)
    var q = then.selected(b)
    if p.lo != q.lo || p.hi != q.hi || p.tail != q.tail {
        if first < none || p.tail != q.tail { return true }
        var part = p.unlike(&q)
        // Bands are put on whole pixels.
        *from = layout.line.caret_x(text, part.lo) - 2.0 as f32
        *to = layout.line.caret_x(text, part.hi) + 2.0 as f32
        return true
    }
    *from = first - em
    var ends = now.ellipsis && k + 1 == now.count
    if ends != (then.ellipsis && k + 1 == then.count) || (ends && last == none) { return true }
    *to = last + em
    return true
}

fn damage_rows_look_t.top_of(*self, int k):f32 { return self.top + (k as f32) * self.advance }

// Adds to `from`..`to`, rows of pixels, what row k of `rows` reaches. False when that is not told: a line that runs from
// right to left.
fn damage_rows_look_t.reach(*self, ptr<damage_rows_t> rows, int k, ptr<i32> from, ptr<i32> to):bool {
    if k >= rows.count { return true }
    var range = rows.line(k)
    var dir = rows.paragraphs.dir((range.start - rows.start) as int)
    if text_direction_is_rtl(dir) { return false }
    var header = vec_t{}
    var text = context_damage_view(&header, rows.strings, *range)
    var layout = render.text_system_layout_font(self.system, self.font, text, dir)
    if layout.status != 1 || layout.line.rtl { return false }
    var ends = rows.ellipsis && k + 1 == rows.count
    var dots = render.text_pipeline_layout_t{}
    var width = layout.width
    if ends {
        dots = render.text_system_layout_font(self.system, self.font, ui_core_ellipsis(), TEXT_DIRECTION_LTR)
        if dots.status != 1 { return false }
        width += dots.width
    }
    var x = self.inner.x - self.scroll_x
    var baseline = self.baseline
    if self.input {
        baseline = paint_baseline_of(self.top_of(k), self.metrics, self.line, self.frame.scale)
    } else {
        x += wrap_align_offset(self.align, self.inner.w - width, false)
        var i = 0
        for i < k {
            baseline += self.advance
            i += 1
        }
    }
    var ink = render.frame_text_line_rows(&self.frame, self.system, &layout, x, baseline, self.color, self.detail)
    if ink[0] < *from { *from = ink[0] }
    if ink[1] > *to { *to = ink[1] }
    if ends {
        ink = render.frame_text_line_rows(&self.frame, self.system, &dots, x + layout.width, baseline, self.color, self.detail)
        if ink[0] < *from { *from = ink[0] }
        if ink[1] > *to { *to = ink[1] }
    }
    return true
}

// The fonts the texts were drawn from, if they have the one of `el`; null otherwise.
fn context_damage_state_t.fonts_of(*self, ptr<ui_core_content_t> el):ptr<font_system_t> {
    var none = 0 as anyptr as ptr<font_system_t>
    if self.text_system == null { return none }
    var system = self.text_system as ptr<font_system_t>
    var primary = system.primary_slot(el.font.kind, el.font.custom_index)
    if !system.ok || primary < 0 || primary >= system.slots.len() { return none }
    if !system.slots[primary].has_loaded || !system.slots[primary].sfnt.ok { return none }
    return system
}

// What the rows of label `el`, node i, are drawn with, where they reach within `ink`. False when that is not told.
fn context_damage_state_t.label_look(*self, ptr<ui_core_t> ui, int i, ptr<ui_core_content_t> el, render.rect_t ink, f32 scale, ptr<damage_rows_look_t> look):bool {
    var node = &(*ui).tree.nodes[i]
    var box = &el.text_line_box
    if box.advance <= 0.0 as f32 || box.line <= 0.0 as f32 || node.baseline < 0.0 as f32 { return false }
    look.color = el.color
    look.inner = node.content_in(node.rect)
    // As wide as damage.rs has it; its rows may reach out of it above and below.
    var clip = self.clip_cache[i]
    look.area = clip.intersect(render.rect_new(ink.x, clip.y, ink.w, clip.h))
    look.line = box.line
    look.advance = box.advance
    look.top = look.inner.y
    look.baseline = paint_round_half_up((look.inner.y + node.baseline) * scale) / scale
    look.ink = ink
    return true
}

// Declares what differs, row by row, between node i, a text, and what it was painted as, node j. The first is false, with
// nothing declared, when the node has to be drawn again whole; the second is the area declared.
fn context_damage_state_t.rows_changed(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, int i, int j):(bool, f32) {
    var no = (false, 0.0 as f32)
    var before = &(*ui).before
    if !self.stays(ui, i, j) { return no }
    var el = &(*ui).elements[i]
    var eb = &before.elements[j]
    var nd = &(*ui).tree.nodes[i]
    var a = &self.paints[i]
    var b = &self.painted[j]
    var scale = rr.state.scale
    if self.opacity_cache[i] != 1.0 as f32 || (*ui).layout_scale != scale { return no }
    // Rows that start at the left do not go by the width.
    var wider = a.w != b.w
    if wider && (el.kind != UI_CORE_CONTENT_TEXT || el.align != ALIGN_START || !context_damage_bare(&nd.style)) { return no }
    var system = self.fonts_of(el)
    if system as anyptr == null { return no }

    var look = damage_rows_look_t{system: system, font: el.font, align: el.align, detail: self.text_detail}
    var now = damage_rows_t{strings: (*ui).strings, start: el.text.start}
    var then = damage_rows_t{strings: before.strings, start: eb.text.start}
    if el.kind != UI_CORE_CONTENT_INPUT {
        // What a label has around its text follows its height.
        if a.h != b.h && !context_damage_bare(&nd.style) { return no }
        if !self.label_look(ui, i, el, context_damage_around(a.ink, b.ink), scale, &look) { return no }
        now.take_label(el, &(*ui).text_lines)
        then.take_label(eb, &before.text_lines)
        look.single = now.count == 1 && then.count == 1
        if look.single && a.h != b.h || !look.single && (now.count == 1 || then.count == 1) { return no }
        var rows = context_damage_rows(rr, &look, &now, &then)
        // The same rows from other bytes, or a hash that covers more than what is drawn: nothing to tell.
        if rows[1] == 0.0 as f32 { return no }
        return rows
    }
    if a.h != b.h || eb.payload as int >= before.inputs.len() { return no }
    var ia = (*ui).input_of(el)
    var ib = &before.inputs[eb.payload as int]
    if ia.placeholder != ib.placeholder || ia.mono != ib.mono || ia.size != ib.size || ia.advance != ib.advance { return no }
    if ia.scroll_x != ib.scroll_x || ia.scroll_y != ib.scroll_y { return no }
    // What an input method composes is underlined.
    if ia.preedit.start != ia.preedit.end || ib.preedit.start != ib.preedit.end { return no }
    now.take_input(ia, &(*ui).ctx.text_inputs.lines, &(*ui).ctx.text_inputs.highlights)
    then.take_input(ib, &before.input_lines, &before.input_highlights)
    if now.count < 1 || then.count < 1 || now.marks_len > 64 || then.marks_len > 64 { return no }
    look.input = true
    look.inner = nd.content_in(nd.rect)
    look.metrics = system.metrics_loaded_ref(el.font.kind, el.font.custom_index, el.font.size)
    look.line = libc.ceilf(look.metrics.ascent + look.metrics.descent)
    look.advance = ia.advance
    look.top = look.inner.y - ia.scroll_y
    look.scroll_x = ia.scroll_x
    look.color = (*ui).theme.foreground
    if ia.placeholder { look.color = (*ui).theme.muted_foreground }
    look.area = self.clip_cache[i].intersect(look.inner)
    var rows = context_damage_rows(rr, &look, &now, &then)
    if rows[0] && (ia.caret != ib.caret || (ia.caret && (ia.caret_x != ib.caret_x || ia.caret_y != ib.caret_y))) {
        rows[1] += self.caret_damage(rr, ia, &look) + self.caret_damage(rr, ib, &look)
    }
    return rows
}

// Declares what differs of label i of a tree taken over from the painted one, which was drawn with the selection `was`.
fn context_damage_state_t.selection_changed(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr, int i, ui_core_range_t was):f32 {
    var el = &(*ui).elements[i]
    var ink = context_damage_reach(ui, self, i, context_damage_text_pad(ui, i))
    var system = self.fonts_of(el)
    if el.kind == UI_CORE_CONTENT_TEXT && system as anyptr != null && (*ui).layout_scale == rr.state.scale && (*ui).tree.transforms.len() == 0 {
        var look = damage_rows_look_t{system: system, font: el.font, align: el.align, detail: self.text_detail}
        if self.label_look(ui, i, el, ink, rr.state.scale, &look) {
            var now = damage_rows_t{strings: (*ui).strings, start: el.text.start}
            var then = now
            now.take_label(el, &(*ui).text_lines)
            then.take_label(el, &(*ui).text_lines)
            then.sel_start = el.text.start + was.start
            then.sel_end = el.text.start + was.end
            look.single = now.count == 1
            var rows = context_damage_rows(rr, &look, &now, &then)
            if rows[0] { return rows[1] }
        }
    }
    return context_damage_add(rr, ink)
}

// Declares the rows in view that differ between two texts drawn in the same place. The first is false, with nothing
// declared, when that is not told or not worth it.
fn context_damage_rows(ptr<render.renderer_software_t> rr, ptr<damage_rows_look_t> look, ptr<damage_rows_t> now, ptr<damage_rows_t> then):(bool, f32) {
    var no = (false, 0.0 as f32)
    var scale = rr.state.scale
    var count = now.count
    if then.count > count { count = then.count }
    var k = 0
    if look.advance > 0.0 as f32 { k = ((look.area.y - look.top - look.line) / look.advance) as int - 1 }
    if k < 0 { k = 0 }
    // The rows that differ among those in view.
    [int; 16] rows = [0; 16]
    var changed = 0
    var seen = 0
    var bottom = look.area.y + look.area.h
    for k < count {
        var top = look.top_of(k)
        if top > bottom && !look.single { break }
        if top + look.line >= look.area.y || look.single {
            seen += 1
            if !now.holds(k) || !then.holds(k) { return no }
            if !damage_row_same(now, then, k) {
                if changed == DAMAGE_ROWS_MOST { return no }
                rows[changed] = k
                changed += 1
            } else if !look.input && k < now.count && text_direction_is_rtl(now.paragraphs.dir((now.line(k).start - now.start) as int)) {
                // It may lie elsewhere in a box of another width.
                return no
            }
        }
        k += 1
    }
    // Telling how far rows reach costs about what drawing some of them does.
    if changed * 4 > seen * 3 && (seen > DAMAGE_ROWS_FEW || damage_rows_new(now, then, rows[0])) { return no }
    // The letters of a row are put in order by all of its paragraph.
    if !look.input && (render.text_needs_levels(now.paragraphs.text, TEXT_DIRECTION_LTR) || render.text_needs_levels(then.paragraphs.text, TEXT_DIRECTION_LTR)) { return no }
    look.frame = rr.measuring_frame(look.system)
    [render.rect_t; 4] runs = [render.rect_t{}, render.rect_t{}, render.rect_t{}, render.rect_t{}]
    var run = 0
    var at = 0
    for at < changed {
        k = rows[at]
        at += 1
        var row = look.ink
        if !look.single {
            // Bands reach from the top to the bottom of the row, put on pixels.
            var from = pixel_floor(look.top_of(k) * scale) - 1
            var to = pixel_floor((look.top_of(k) + look.line) * scale) + 2
            if !look.reach(now, k, &from, &to) || !look.reach(then, k, &from, &to) { return no }
            row = render.rect_new(look.area.x, (from as f32) / scale, look.area.w, ((to - from) as f32) / scale)
        }
        // Lines that start at the left may start alike.
        if k < now.count && k < then.count && (look.input || look.align == ALIGN_START) {
            var from = 0.0 as f32
            var to = 0.0 as f32
            if !look.across(now, then, k, &from, &to) { return no }
            if to == 0.0 as f32 { to = 1.0e6 as f32 }
            row = row.intersect(render.rect_new(look.inner.x - look.scroll_x + from, row.y, to - from, row.h))
        }
        if run > 0 {
            var both = context_damage_around(runs[run - 1], row)
            if run == DAMAGE_ROWS_RUNS || both.w * both.h - runs[run - 1].w * runs[run - 1].h - row.w * row.h <= DAMAGE_ROWS_NEAR {
                runs[run - 1] = both
                continue
            }
        }
        runs[run] = row
        run += 1
    }
    var area = 0.0 as f32
    k = 0
    for k < run {
        area += context_damage_add(rr, runs[k].intersect(look.area))
        k += 1
    }
    return (true, area)
}

// The caret of an input, a bar 1.5 wide put on pixels.
fn context_damage_state_t.caret_damage(*self, ptr<render.renderer_software_t> rr, ptr<ui_text_input_content_t> c, ptr<damage_rows_look_t> look):f32 {
    if !c.caret { return 0.0 as f32 }
    return context_damage_add(rr, render.rect_new(look.inner.x + c.caret_x - 1.0, look.inner.y + c.caret_y - 2.0, 4.0, look.line + 4.0).intersect(look.area))
}

// Whether row k, the first one that differs, is of another text altogether.
fn damage_rows_new(ptr<damage_rows_t> now, ptr<damage_rows_t> then, int k):bool {
    if k >= now.count || k >= then.count { return true }
    var header = vec_t{}
    var header_then = vec_t{}
    var text = context_damage_view(&header, now.strings, *now.line(k))
    return context_damage_common(text, context_damage_view(&header_then, then.strings, *then.line(k))) * 4 < text.len()
}

fn pixel_floor(f32 v):i32 { return libc.floorf(v) as i32 }

fn damage_rows_t.take_input(*self, ptr<ui_text_input_content_t> c, ptr<vec<ui_core_range_t>> lines, ptr<vec<ui_text_input_highlight_t>> marks):void {
    self.start = c.text.start
    self.count = c.rows as int
    self.first = c.first_row as int
    self.have = (c.lines.end - c.lines.start) as int
    if self.have > 0 { self.lines = &(*lines)[c.lines.start as int] }
    self.marks_len = (c.highlights.end - c.highlights.start) as int
    if self.marks_len > 0 { self.marks = &(*marks)[c.highlights.start as int] }
    if c.focused {
        self.sel_start = c.text.start + c.selection.start
        self.sel_end = c.text.start + c.selection.end
        self.tails = true
    }
    self.take_text(c.text)
}

fn damage_rows_t.take_label(*self, ptr<ui_core_content_t> el, ptr<vec<ui_core_range_t>> lines):void {
    self.count = (el.text_lines_end - el.text_lines_start) as int
    if self.count > 0 {
        self.lines = &(*lines)[el.text_lines_start as int]
    } else {
        self.lines = &el.text
        self.count = 1
    }
    self.have = self.count
    self.sel_start = el.text.start + el.selection.start
    self.sel_end = el.text.start + el.selection.end
    self.ellipsis = el.text_ellipsis
    self.take_text(el.text)
}

fn damage_rows_t.take_text(*self, ui_core_range_t text):void {
    self.paragraphs = text_wrap_paragraphs_new(context_damage_view(&self.header, self.strings, text))
}
