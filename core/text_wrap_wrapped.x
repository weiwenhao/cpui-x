mod core

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.render as render

// Port of crates/cpui/src/wrap.rs Wrapped: the text and width a list of lines was wrapped from,
// so that wrapping a changed text again redoes only the paragraphs the change touches. The lines
// belong to the caller (Editor::lines), as in Rust; the Rust FnMut width callback is a
// text_wrap_measure_t. The scans over the whole text (common prefix and suffix, the lines'
// partition points and their shift) are asm kernels in ui_text_input_asm.x. An input keeps its lines in a
// text_wrap_rows_t, so that those after the change stay where they are.

pub type text_wrap_wrapped_t = struct {
    string text
    // The width, font size and font revision; has_key false before the first wrap.
    bool has_key
    u32 key_width
    u32 key_measure_a
    u64 key_measure_b
    // Whether lines are measured too, as text that scrolls across needs.
    bool measured
    // The width of each line, where measured.
    vec<f32> widths
    // Changes with the text and its lines, and is never the same for two of them.
    u64 revision
}

u64 g_text_wrap_revisions = 0

pub fn text_wrap_wrapped_new():text_wrap_wrapped_t {
    return text_wrap_wrapped_t{text: '', widths: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)}
}

pub fn text_wrap_wrapped_t.deinit(*self):void {
    self.text.deinit()
    self.text = ''
    self.widths.deinit()
}

fn text_wrap_f32_bits(f32 v):u32 {
    var x = v
    return *(&x as anyptr as ptr<u32>)
}

// widths.splice(from..to, redone widths)
fn text_wrap_splice_widths(ptr<vec<f32>> widths, int from, int to, vec<f32> redone):void {
    var h = widths as anyptr as ptr<vec_t>
    var n = h.length
    var r = redone.len()
    var next = n - (to - from) + r
    for h.capacity < next {
        (*widths).grow()
    }
    var base = h.data as int
    if to < n && from + r != to {
        libc.memmove((base + (from + r) * 4) as anyptr, (base + to * 4) as anyptr, ((n - to) * 4) as u64)
    }
    if r > 0 { libc.memmove((base + from * 4) as anyptr, &redone[0] as anyptr, (r * 4) as u64) }
    h.length = next
}

fn text_wrap_wrapped_t.revise(*self):void {
    g_text_wrap_revisions += 1
    self.revision = g_text_wrap_revisions
}

// Wrapped::rewrap: updates `lines`, last wrapped from the text this saw, to `text` at `width`,
// keeping trailing spaces for editable inputs. `measure_a` (the font size's bits) and
// `measure_b` (the fonts' revision) change whenever `m` measures differently.
pub fn text_wrap_wrapped_t.rewrap(*self, string text, f32 width, u32 measure_a, u64 measure_b, text_wrap_measure_t m, ptr<vec<text_wrap_range_t>> lines):void {
    var rows = text_wrap_rows_t{ranges: *lines}
    self.rewrap_rows(text, width, measure_a, measure_b, m, &rows, 0, 0)
    *lines = rows.close()
}

// rewrap of lines kept in rows. The first `head` and the last `foot` bytes are known to be those of the text this saw,
// and are not compared again.
pub fn text_wrap_wrapped_t.rewrap_rows(*self, string text, f32 width, u32 measure_a, u64 measure_b, text_wrap_measure_t m, ptr<text_wrap_rows_t> lines, int head, int foot):void {
    var key_width = text_wrap_f32_bits(width)
    var old = self.text
    var shortest = old.len()
    if text.len() < shortest { shortest = text.len() }
    var prefix = shortest
    if head < shortest { prefix = head + ui_text_input_common_prefix((old.ref() as int + head) as anyptr, (text.ref() as int + head) as anyptr, shortest - head) }
    // self.text != text
    var differs = old.len() != text.len() || prefix != text.len()
    var suffix = 0
    if differs {
        var room = shortest - prefix
        suffix = room
        if foot < room { suffix = foot + ui_text_input_common_suffix((old.ref() as int + old.len() - foot) as anyptr, (text.ref() as int + text.len() - foot) as anyptr, room - foot) }
    }
    var same = prefix
    var same_key = self.has_key && self.key_width == key_width && self.key_measure_a == measure_a && self.key_measure_b == measure_b
    if !same_key || lines.len() == 0 || self.measured == (self.widths.len() == 0) {
        var all = text_wrap_break_editable_lines(text, width, m)
        if all.len() > 0 { lines.set(&all[0] as anyptr, all.len()) } else { lines.set(null, 0) }
        all.deinit()
        frame_vec_clear(&self.widths)
        if self.measured {
            var i = 0
            for i < lines.len() {
                var line = lines.at(i)
                self.widths.push(text_wrap_measure_width(m, text, line.start, line.end))
                i += 1
            }
        }
        self.revise()
    } else if differs {
        self.revise()
        var tail = text.len() - suffix
        // Widened to whole characters, then to the paragraphs the change starts and ends in.
        for prefix > 0 && prefix < text.len() && (text[prefix] & 192) == 128 {
            prefix -= 1
        }
        for tail < text.len() && (text[tail] & 192) == 128 {
            tail += 1
        }
        var start = ui_text_input_line_start(text.ref(), prefix)
        var end = ui_text_input_line_end(text.ref(), tail, text.len())
        var old_end = end + old.len() - text.len()
        var from = lines.starting(start, false)
        var to = lines.starting(old_end, true)
        var header = vec_t{}
        var part = render.text_view(&header, (text.ref() as int + start) as anyptr, end - start)
        var redone = text_wrap_break_editable_lines(part, width, m)
        var k = 0
        for k < redone.len() {
            redone[k].start += start
            redone[k].end += start
            k += 1
        }
        if self.measured {
            var widths = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
            k = 0
            for k < redone.len() {
                widths.push(text_wrap_measure_width(m, text, redone[k].start, redone[k].end))
                k += 1
            }
            text_wrap_splice_widths(&self.widths, from, to, widths)
            widths.deinit()
        }
        lines.splice(from, to, redone, text.len() - old.len())
        redone.deinit()
    }
    self.has_key = true
    self.key_width = key_width
    self.key_measure_a = measure_a
    self.key_measure_b = measure_b
    if differs {
        edit_string_splice(&self.text, same, old.len() - suffix, (text.ref() as int + same) as anyptr, text.len() - suffix - same)
    }
}

// Wrapped::widest: the widest line, where measured.
pub fn text_wrap_wrapped_t.widest(self):f32 {
    var w = 0.0 as f32
    var i = 0
    for i < self.widths.len() {
        if self.widths[i] > w { w = self.widths[i] }
        i += 1
    }
    return w
}
