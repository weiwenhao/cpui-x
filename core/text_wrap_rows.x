mod core

import allocator as ac
import libc
import reflect.{vec_t}

// The lines of a text that is edited, in a gap buffer, as Emacs keeps its text: an edit changes those of a paragraph or
// two, and the lines after them, which a long text has many of, stay where they are in memory. How far an edit moved them
// in the text is noted once for all of them.
pub type text_wrap_rows_t = struct {
    vec<text_wrap_range_t> ranges
    // Lines before the gap, and places in it.
    int gap
    int room
    // Bytes that the lines after the gap are further on than their ranges tell.
    int late
}

pub fn text_wrap_rows_new():text_wrap_rows_t {
    return text_wrap_rows_t{ranges: vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{}, 0)}
}

pub fn text_wrap_rows_t.deinit(*self):void { self.ranges.deinit() }

pub fn text_wrap_rows_t.len(*self):int { return self.ranges.len() - self.room }

pub fn text_wrap_rows_t.at(*self, int i):text_wrap_range_t {
    if i < self.gap { return self.ranges[i] }
    var range = self.ranges[i + self.room]
    range.start += self.late
    range.end += self.late
    return range
}

// Makes the lines `count` ranges at `data`.
fn text_wrap_rows_t.set(*self, anyptr data, int count):void {
    var to = frame_vec_overwrite(&self.ranges, count)
    if count > 0 { libc.memmove(to, data, (count * @sizeof(text_wrap_range_t)) as u64) }
    self.gap = 0
    self.room = 0
    self.late = 0
}

fn text_wrap_rows_t.place(*self, int i):anyptr {
    var header = &self.ranges as anyptr as ptr<vec_t>
    return (header.data as int + i * @sizeof(text_wrap_range_t)) as anyptr
}

// How many lines start before `pos`, or with `through` at it as well.
fn text_wrap_rows_t.starting(*self, int pos, bool through):int {
    if self.gap > 0 {
        var n = 0
        if through { n = ui_text_input_lines_through(self.place(0), self.gap, pos) } else { n = ui_text_input_lines_before(self.place(0), self.gap, pos) }
        if n < self.gap { return n }
    }
    var after = self.place(self.gap + self.room)
    var count = self.len() - self.gap
    if through { return self.gap + ui_text_input_lines_through(after, count, pos - self.late) }
    return self.gap + ui_text_input_lines_before(after, count, pos - self.late)
}

// Has the gap lie before line `to`.
fn text_wrap_rows_t.open_at(*self, int to):void {
    var size = @sizeof(text_wrap_range_t)
    if to < self.gap {
        libc.memmove(self.place(to + self.room), self.place(to), ((self.gap - to) * size) as u64)
        if self.late != 0 { ui_text_input_lines_shift(self.place(0), to + self.room, self.gap + self.room, -self.late) }
    } else if to > self.gap {
        libc.memmove(self.place(self.gap), self.place(self.gap + self.room), ((to - self.gap) * size) as u64)
        if self.late != 0 { ui_text_input_lines_shift(self.place(0), self.gap, to, self.late) }
    }
    self.gap = to
    if to == self.len() { self.late = 0 }
}

// lines.splice(from..to, redone), with the lines after them `delta` bytes further on.
fn text_wrap_rows_t.splice(*self, int from, int to, vec<text_wrap_range_t> redone, int delta):void {
    self.open_at(to)
    self.late += delta
    self.gap = from
    self.room += to - from
    var n = redone.len()
    var size = @sizeof(text_wrap_range_t)
    if n > self.room {
        var header = &self.ranges as anyptr as ptr<vec_t>
        var more = n - self.room + 64 + self.len() / 32
        var tail = header.length - self.gap - self.room
        for header.capacity < header.length + more {
            self.ranges.grow()
        }
        libc.memmove(self.place(self.gap + self.room + more), self.place(self.gap + self.room), (tail * size) as u64)
        header.length += more
        self.room += more
    }
    if n > 0 { libc.memmove(self.place(self.gap), &redone[0] as anyptr, (n * size) as u64) }
    self.gap += n
    self.room -= n
}

// The lines without a gap, for who reads them as a list.
fn text_wrap_rows_t.close(*self):vec<text_wrap_range_t> {
    self.open_at(self.len())
    frame_vec_truncate(&self.ranges, self.len())
    self.room = 0
    return self.ranges
}
