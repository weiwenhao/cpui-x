mod core

import allocator.types.{vec_header_t}
import libc

// The widths of the units of a paragraph, for a measure with a key (text_wrap_measure_t.key).
//
// Words come again and again, in new texts as well: the widths of short ones are kept by their bytes, sixteen of which
// are compared at once, so that a paragraph never seen is measured without asking the fonts of most of it.

// The width of a unit, whole and without the blanks at its end, and how much wider it is after the unit before it than
// by itself (text_wrap_joint).
type text_wrap_unit_width_t = struct {
    f32 full
    f32 alone
    f32 seam
}

type text_wrap_known_t = struct {
    // The measure, 0 for a free place.
    u64 key
    // The bytes of the unit without the blanks at its end, and in the last of them how many there are.
    u64 head
    u64 tail
    f32 alone
    // With one space after it, less than 0 until it is asked for.
    f32 spaced
}

// Places in pairs: what comes takes the first of its pair, and what was there the second.
const TEXT_WRAP_KNOWN = 1024
const TEXT_WRAP_KNOWN_BYTES = 15

ptr<text_wrap_known_t> g_text_wrap_known = null

fn text_wrap_known_forget():void {
    if g_text_wrap_known != null { libc.memset(g_text_wrap_known as anyptr, 0, (TEXT_WRAP_KNOWN * @sizeof(text_wrap_known_t)) as u64) }
}

// The place of a unit with its widths, asked of `m` when it was not there: `len` bytes from `start` on, 15 at most.
fn text_wrap_known(string text, int start, int len, text_wrap_measure_t m):ptr<text_wrap_known_t> {
    if g_text_wrap_known == null { g_text_wrap_known = libc.calloc(TEXT_WRAP_KNOWN as u64, @sizeof(text_wrap_known_t) as u64) as ptr<text_wrap_known_t> }
    var from = text.ref() as int + start
    var head = 0 as u64
    var tail = 0 as u64
    if start + 16 <= text.len() {
        head = *(from as anyptr as ptr<u64>)
        if len <= 8 {
            head = head << ((64 - len * 8) as u64) >> ((64 - len * 8) as u64)
        } else {
            tail = *((from + 8) as anyptr as ptr<u64>)
            tail = tail << ((128 - len * 8) as u64) >> ((128 - len * 8) as u64)
        }
    } else {
        var i = len - 1
        for i >= 0 {
            var b = text_wrap_byte(from as anyptr, i) as u64
            if i >= 8 { tail = (tail << 8) | b } else { head = (head << 8) | b }
            i -= 1
        }
    }
    tail = tail | ((len as u64) << 56)
    var h = (head ^ m.key) * (0x9e3779b97f4a7c15 as u64)
    h = ((h ^ (h >> 32)) ^ tail) * (0x9e3779b97f4a7c15 as u64)
    var at = (h >> 54) as int
    var p = text_wrap_known_at(at)
    if p.key == m.key && p.head == head && p.tail == tail { return p }
    var other = text_wrap_known_at(at ^ 1)
    if other.key == m.key && other.head == head && other.tail == tail { return other }
    var alone = text_wrap_measure_width(m, text, start, start + len)
    *other = *p
    *p = text_wrap_known_t{key: m.key, head: head, tail: tail, alone: alone, spaced: -1.0}
    return p
}

// The width of start..end of the text, from the words kept when it is as short as one.
fn text_wrap_word_width(string text, int start, int end, text_wrap_measure_t m):f32 {
    if end <= start { return 0.0 }
    var len = end - start
    if len > 1 && len <= TEXT_WRAP_KNOWN_BYTES + 1 && text_wrap_byte(text.ref(), end - 1) == 32 {
        var p = text_wrap_known(text, start, len - 1, m)
        if p.spaced < 0.0 { p.spaced = text_wrap_measure_width(m, text, start, end) }
        return p.spaced
    }
    if len <= TEXT_WRAP_KNOWN_BYTES { return text_wrap_known(text, start, len, m).alone }
    return text_wrap_measure_width(m, text, start, end)
}

fn text_wrap_known_at(int i):ptr<text_wrap_known_t> {
    return (g_text_wrap_known as anyptr as int + i * @sizeof(text_wrap_known_t)) as anyptr as ptr<text_wrap_known_t>
}

// Measures the units of the paragraph, which starts at byte `base` of the text, that have no widths yet, up to unit `to`.
fn text_wrap_memo_measure(ptr<text_wrap_memo_t> memo, int to, string text, int base, text_wrap_measure_t m):void {
    var widths = &memo.widths as anyptr as ptr<vec_header_t>
    for widths.capacity < to {
        memo.widths.grow()
    }
    var breaks = (&memo.breaks as anyptr as ptr<vec_header_t>).data
    var data = text.ref()
    var k = widths.length
    for k < to {
        var start = base + text_wrap_int(breaks, k)
        var end = base + text_wrap_int(breaks, k + 1)
        var last = end
        for last > start {
            var b = text_wrap_byte(data, last - 1)
            if b != 32 && b != 9 { break }
            last -= 1
        }
        var w = text_wrap_unit_width_t{}
        var len = last - start
        if !m.placed && len > 0 && len <= TEXT_WRAP_KNOWN_BYTES && (last == end || (last + 1 == end && text_wrap_byte(data, last) == 32)) {
            var p = text_wrap_known(text, start, len, m)
            w.alone = p.alone
            w.full = p.alone
            if last != end {
                if p.spaced < 0.0 { p.spaced = text_wrap_measure_width(m, text, start, end) }
                w.full = p.spaced
            }
        } else {
            w.full = text_wrap_measure_width(m, text, start, end)
            w.alone = w.full
            if last != end { w.alone = text_wrap_measure_width(m, text, start, last) }
        }
        // Only marks of three bytes are squeezed.
        if k > 0 && start < end && text_wrap_byte(data, start) >= 0xe2 { w.seam = text_wrap_joint(text, base + text_wrap_int(breaks, k - 1), start, start, end, m) }
        *((widths.data as int + k * @sizeof(text_wrap_unit_width_t)) as anyptr as ptr<text_wrap_unit_width_t>) = w
        k += 1
        widths.length = k
    }
}

fn text_wrap_int(anyptr values, int i):int {
    return *((values as int + i * 8) as anyptr as ptr<int>)
}

fn text_wrap_width_at(ptr<text_wrap_memo_t> memo, int i):text_wrap_unit_width_t {
    var widths = &memo.widths as anyptr as ptr<vec_header_t>
    return *((widths.data as int + i * @sizeof(text_wrap_unit_width_t)) as anyptr as ptr<text_wrap_unit_width_t>)
}

// The widths of unit `i`, measured with those after it that are likely to be asked for next.
fn text_wrap_memo_width(ptr<text_wrap_memo_t> memo, int i, string text, int base, text_wrap_measure_t m):text_wrap_unit_width_t {
    var widths = &memo.widths as anyptr as ptr<vec_header_t>
    if i >= widths.length {
        var to = i + 16
        var units = memo.breaks.len() - 1
        if to > units { to = units }
        text_wrap_memo_measure(memo, to, text, base, m)
    }
    return text_wrap_width_at(memo, i)
}
