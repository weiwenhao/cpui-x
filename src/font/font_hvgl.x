mod font

import allocator as ac
import libc

// The outlines of `hvgl`, the glyph table of PingFang since macOS 15 (TrueType Reference Manual, 'hvgl'). A glyph is a tree
// of parts: a shape has closed paths of quadratic curves, a composite places other parts. Each part has axes of its own
// from -1 to 1; a composite sets those of all parts under it, and turns and moves them. All is little-endian.
//
// The manual leaves open how the turns and moves of a part add up and where a tangent point goes; what is here gives the
// points CoreText gives (tests/font/hvgl_test.x).

const HVGL_VERSION = 3
// What drawing one glyph may cost, in values read: a glyph of PingFang takes some thousands. More is a broken font.
const HVGL_MOST_WORK = 4000000
const HVGL_MOST_DEPTH = 32

// Where a composite puts a part: turned about the origin (cosine, sine), then moved.
type hvgl_place_t = struct {
    f64 c
    f64 s
    f64 x
    f64 y
}

type hvgl_draw_t = struct {
    // The address of the table and its size, and of the part index and the number of parts.
    int table
    int size
    int index
    int parts
    // Of the parts of the tree, in depth-first order.
    vec<f64> axes
    vec<hvgl_place_t> places
    // The coordinates of the shape being drawn: four of each segment.
    vec<f64> points
    int work
    int depth
    vec<outline_command_t> commands
}

fn hvgl_u16(int at):int { return *(at as anyptr as ptr<u16>) as int }
fn hvgl_u32(int at):int { return *(at as anyptr as ptr<u32>) as int }
fn hvgl_f32(int at):f64 { return *(at as anyptr as ptr<f32>) as f64 }
fn hvgl_f64(int at):f64 { return *(at as anyptr as ptr<f64>) }

// Whether the table at `off` is of the version read here.
fn font_hvgl_readable(anyptr data, int off, int size):bool {
    return size >= 24 && hvgl_u16(data as int + off) == HVGL_VERSION
}

// `a` after `b`.
fn hvgl_place_t.after(self, hvgl_place_t b):hvgl_place_t {
    return hvgl_place_t{
        c: self.c * b.c - self.s * b.s,
        s: self.s * b.c + self.c * b.s,
        x: self.c * b.x - self.s * b.y + self.x,
        y: self.s * b.x + self.c * b.y + self.y,
    }
}

// Whether font `index` of `data` has the table, in the version read here.
fn font_hvgl_in(anyptr data, int len, u32 index):bool {
    return font_sfnt_open(data, len, index).hvgl_off > 0
}

// The address and the size of a part; a size of 0 for one that is not there.
fn hvgl_draw_t.part(*self, int number):(int, int) {
    if number < 0 || number >= self.parts { return (0, 0) }
    var from = self.index + hvgl_u32(self.table + self.index + 4 * number)
    var to = self.index + hvgl_u32(self.table + self.index + 4 * number + 4)
    if to > self.size || to - from < 8 { return (0, 0) }
    return (self.table + from, to - from)
}

// How many axes and parts the tree of the part at `at` has, itself with them.
fn hvgl_tree(int at, int size):(int, int) {
    if (hvgl_u16(at) & 1) == 0 { return (hvgl_u16(at + 2), 1) }
    if size < 36 { return (0, 0) }
    return (hvgl_u16(at + 8), hvgl_u16(at + 6))
}

// What an axis at `value` takes of the column for its end `positive`.
fn hvgl_share(f64 value, bool positive):f64 {
    if positive {
        if value > 0.0 { return value }
        return 0.0
    }
    if value < 0.0 { return -value }
    return 0.0
}

// Draws part `number`, whose tree has its axes from `axis` and its places from `place`, at most so many of them.
fn hvgl_draw_t.draw(*self, int number, int axis, int most_axes, int place, int most_places):bool {
    var (at, size) = self.part(number)
    if size == 0 { return false }
    var (axes, places) = hvgl_tree(at, size)
    if places < 1 || places > most_places || axes > most_axes { return false }
    self.work += 1
    if (hvgl_u16(at) & 1) == 0 { return self.shape(at, size, axis, place) }
    if self.depth >= HVGL_MOST_DEPTH { return false }
    self.depth += 1
    var ok = self.composite(at, size, axis, axes, place, places)
    self.depth -= 1
    return ok
}

fn hvgl_draw_t.shape(*self, int at, int size, int axis, int place):bool {
    var axes = hvgl_u16(at + 2)
    var paths = hvgl_u16(at + 4)
    var segments = hvgl_u16(at + 6)
    var kinds = at + 8 + 2 * paths
    var master = at + ((8 + 2 * paths + segments + 7) & (0 - 8))
    var column = 32 * segments
    if master - at + column * (1 + 2 * axes) > size { return false }
    self.work += 4 * segments
    if self.points.len() < 4 * segments {
        self.points.deinit()
        self.points = vec<f64>.alloc(&ac.heap, 0.0, 4 * segments)
    }
    if segments == 0 { return true }
    var v = &self.points[0] as anyptr as int
    libc.memcpy(v as anyptr, master as anyptr, column as u64)
    for i in 0..axes {
        var value = self.axes[axis + i]
        if value == 0.0 { continue }
        var delta = master + column * (1 + 2 * i)
        if value > 0.0 { delta += column } else { value = -value }
        self.work += 4 * segments
        if self.work > HVGL_MOST_WORK { return false }
        for k in 0..segments {
            var p = (v + 32 * k) as anyptr as ptr<[f64; 4]>
            var d = (delta + 32 * k) as anyptr as ptr<[f64; 4]>
            p[0] = p[0] + value * d[0]
            p[1] = p[1] + value * d[1]
            p[2] = p[2] + value * d[2]
            p[3] = p[3] + value * d[3]
        }
    }
    var first = 0
    for i in 0..paths {
        var count = hvgl_u16(at + 8 + 2 * i)
        if first + count > segments { return false }
        if count >= 3 { self.path(v + 32 * first, kinds + first, count, self.places[place]) }
        first += count
    }
    return self.work <= HVGL_MOST_WORK
}

// The point of a segment put on the line from the control point of `before` to that of `after`.
fn hvgl_to_line(ptr<[f64; 4]> before, ptr<[f64; 4]> point, ptr<[f64; 4]> after) {
    var dx = after[2] - before[2]
    var dy = after[3] - before[3]
    var length = dx * dx + dy * dy
    var t = 0.0
    if length > 0.0 { t = ((point[0] - before[2]) * dx + (point[1] - before[3]) * dy) / length }
    if t < 0.0 { t = 0.0 }
    if t > 1.0 { t = 1.0 }
    point[0] = before[2] + dx * t
    point[1] = before[3] + dy * t
}

// One closed path of `count` segments at `v`: the point each begins at and its control point. The kind of a segment says
// how its first point follows from the control points beside it.
fn hvgl_draw_t.path(*self, int v, int kinds, int count, hvgl_place_t place) {
    for i in 0..count {
        var kind = *((kinds + i) as anyptr as ptr<u8>)
        if kind == 1 || kind == 4 { continue }
        var last = i - 1
        if last < 0 { last = count - 1 }
        var before = (v + 32 * last) as anyptr as ptr<[f64; 4]>
        var p = (v + 32 * i) as anyptr as ptr<[f64; 4]>
        if kind == 0 {
            // A smooth point: its first coordinate is how far along it is.
            var t = p[0]
            if t < 0.0 { t = 0.0 }
            if t > 1.0 { t = 1.0 }
            p[0] = before[2] + (p[2] - before[2]) * t
            p[1] = before[3] + (p[3] - before[3]) * t
        } else if kind == 2 {
            hvgl_to_line(before, p, p)
        } else if kind == 3 {
            // Two tangent points in a row, on one line.
            var next = i + 1
            if next == count { next = 0 }
            var after = (v + 32 * next) as anyptr as ptr<[f64; 4]>
            hvgl_to_line(before, p, after)
            hvgl_to_line(before, after, after)
        }
    }
    var start = v as anyptr as ptr<[f64; 4]>
    self.commands.push(outline_move((place.c * start[0] - place.s * start[1] + place.x) as f32, (place.s * start[0] + place.c * start[1] + place.y) as f32))
    for i in 0..count {
        var next = i + 1
        if next == count { next = 0 }
        var p = (v + 32 * i) as anyptr as ptr<[f64; 4]>
        var q = (v + 32 * next) as anyptr as ptr<[f64; 4]>
        var x = (place.c * q[0] - place.s * q[1] + place.x) as f32
        var y = (place.s * q[0] + place.c * q[1] + place.y) as f32
        // A straight side has its control point on one of its ends.
        if (p[2] == p[0] && p[3] == p[1]) || (p[2] == q[0] && p[3] == q[1]) {
            self.commands.push(outline_line(x, y))
        } else {
            self.commands.push(outline_quad((place.c * p[2] - place.s * p[3] + place.x) as f32, (place.s * p[2] + place.c * p[3] + place.y) as f32, x, y))
        }
    }
    self.commands.push(outline_close())
}

// The offset a composite states at `at`, in units of four bytes; -1 where `need` bytes from there are not in the part.
fn hvgl_section(int part, int size, int at, int need):int {
    var off = 4 * hvgl_u16(part + at)
    if off + need > size { return -1 }
    return part + off
}

fn hvgl_draw_t.composite(*self, int at, int size, int axis, int axes, int place, int places):bool {
    var own = hvgl_u16(at + 2)
    var subparts = hvgl_u16(at + 4)
    var masters = hvgl_u16(at + 12)
    var extremes = hvgl_u16(at + 14)
    if own > axes { return false }
    var starts = hvgl_section(at, size, 26, 2 * (2 * own + 1) + 2 * masters + 2 * extremes)
    var master_values = hvgl_section(at, size, 28, 4 * masters)
    var extreme_values = hvgl_section(at, size, 30, 4 * extremes)
    var list = hvgl_section(at, size, 24, 8 * subparts)
    if starts < 0 || master_values < 0 || extreme_values < 0 || list < 0 { return false }
    self.work += masters + extremes + 2 * own
    if self.work > HVGL_MOST_WORK { return false }
    // The axes of the parts below: rows from the first after its own.
    var below = axis + own
    var rows = axes - own
    var master_rows = starts + 2 * (2 * own + 1)
    var extreme_rows = master_rows + 2 * masters
    for i in 0..masters {
        var row = hvgl_u16(master_rows + 2 * i)
        if row >= rows { return false }
        self.axes[below + row] = self.axes[below + row] + hvgl_f32(master_values + 4 * i)
    }
    for i in 0..own {
        var value = self.axes[axis + i]
        if value == 0.0 { continue }
        var column = 2 * i
        if value > 0.0 { column += 1 } else { value = -value }
        var k = hvgl_u16(starts + 2 * column)
        var end = hvgl_u16(starts + 2 * column + 2)
        if end > extremes { return false }
        for k < end {
            var row = hvgl_u16(extreme_rows + 2 * k)
            if row >= rows { return false }
            self.axes[below + row] = self.axes[below + row] + value * hvgl_f32(extreme_values + 4 * k)
            k += 1
        }
    }
    if !self.move_parts(at, size, axis, own, place + 1, places - 1) { return false }
    for i in 0..subparts {
        var entry = list + 8 * i
        var number = hvgl_u32(entry)
        var to_place = hvgl_u16(entry + 4)
        var to_axis = hvgl_u16(entry + 6)
        if to_place >= places - 1 || to_axis > rows { return false }
        var there = place + 1 + to_place
        self.places[there] = self.places[place].after(self.places[there])
        if !self.draw(number, below + to_axis, rows - to_axis, there, places - 1 - to_place) { return false }
    }
    return true
}

// Turns and moves the `rows` parts from `first` as the composite at `at` says. Those of one part come in order: the ends
// of the axes from the last column to the first, then the turn and the move at rest. A turn with a move, for one end, is a
// turn about a point, which stays as the axis goes there.
fn hvgl_draw_t.move_parts(*self, int at, int size, int axis, int own, int first, int rows):bool {
    var moves = hvgl_u16(at + 16)
    var turns = hvgl_u16(at + 18)
    var end_moves = hvgl_u16(at + 20)
    var end_turns = hvgl_u16(at + 22)
    var move_at = hvgl_section(at, size, 32, 10 * moves + 12 * end_moves)
    var turn_at = hvgl_section(at, size, 34, 6 * turns + 8 * end_turns)
    if move_at < 0 || turn_at < 0 { return false }
    self.work += moves + turns + end_moves + end_turns
    if self.work > HVGL_MOST_WORK { return false }
    var end_move_at = move_at + 8 * moves
    var end_move_of = end_move_at + 8 * end_moves
    var move_of = end_move_of + 4 * end_moves
    var end_turn_at = turn_at + 4 * turns
    var end_turn_of = end_turn_at + 4 * end_turns
    var turn_of = end_turn_of + 4 * end_turns
    const NONE = 0x10000
    var m = 0
    var t = 0
    var em = 0
    var et = 0
    for true {
        // The next part that any of the four lists has something for.
        var row_m = NONE
        var row_t = NONE
        var row_em = NONE
        var row_et = NONE
        if m < moves { row_m = hvgl_u16(move_of + 2 * m) }
        if t < turns { row_t = hvgl_u16(turn_of + 2 * t) }
        if em < end_moves { row_em = hvgl_u16(end_move_of + 4 * em) }
        if et < end_turns { row_et = hvgl_u16(end_turn_of + 4 * et) }
        var row = row_m
        if row_t < row { row = row_t }
        if row_em < row { row = row_em }
        if row_et < row { row = row_et }
        if row == NONE { return true }
        if row >= rows { return false }
        var p = hvgl_place_t{c: 1.0}
        if row_m == row {
            p.x = hvgl_f32(move_at + 8 * m)
            p.y = hvgl_f32(move_at + 8 * m + 4)
            m += 1
        }
        if row_t == row {
            var angle = hvgl_f32(turn_at + 4 * t)
            p.c = libc.cos(angle)
            p.s = libc.sin(angle)
            t += 1
        }
        for row_em == row || row_et == row {
            var column_m = NONE
            var column_t = NONE
            if row_em == row { column_m = hvgl_u16(end_move_of + 4 * em + 2) }
            if row_et == row { column_t = hvgl_u16(end_turn_of + 4 * et + 2) }
            var column = column_m
            if column_t < column { column = column_t }
            if column >= 2 * own { return false }
            var share = hvgl_share(self.axes[axis + column / 2], (column & 1) == 1)
            var x = 0.0
            var y = 0.0
            var angle = 0.0
            if column_m == column {
                x = hvgl_f32(end_move_at + 8 * em)
                y = hvgl_f32(end_move_at + 8 * em + 4)
                em += 1
                row_em = NONE
                if em < end_moves { row_em = hvgl_u16(end_move_of + 4 * em) }
            }
            if column_t == column {
                angle = hvgl_f32(end_turn_at + 4 * et)
                et += 1
                row_et = NONE
                if et < end_turns { row_et = hvgl_u16(end_turn_of + 4 * et) }
            }
            if share == 0.0 { continue }
            var step = hvgl_place_t{c: 1.0, x: x * share, y: y * share}
            if angle != 0.0 {
                step.c = libc.cos(angle * share)
                step.s = libc.sin(angle * share)
                // The point that stays: half of the move, and as far to its side as the turn needs.
                var side = 0.5 / libc.tan(angle * 0.5)
                var cx = 0.5 * x - side * y
                var cy = side * x + 0.5 * y
                step.x = cx - (step.c * cx - step.s * cy)
                step.y = cy - (step.s * cx + step.c * cy)
            }
            p = p.after(step)
        }
        self.places[first + row] = p.after(self.places[first + row])
    }
    return true
}

// The outline of `glyph` at `coords` in font units, y up; not ok when the table is broken there.
fn font_hvgl_commands(font_sfnt_t f, u16 glyph, font_coords_t coords):font_sfnt_outline_units_t {
    var d = hvgl_draw_t{table: f.data as int + f.hvgl_off, size: f.hvgl_len}
    d.parts = hvgl_u32(d.table + 8)
    d.index = hvgl_u32(d.table + 12)
    d.commands = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    if d.index + 4 * (d.parts + 1) > d.size || (glyph as int) >= hvgl_u32(d.table + 16) { return font_sfnt_outline_units_t{commands: d.commands} }
    var (at, size) = d.part(glyph as int)
    if size == 0 { return font_sfnt_outline_units_t{commands: d.commands} }
    var (axes, places) = hvgl_tree(at, size)
    d.axes = vec<f64>.alloc(&ac.heap, 0.0, axes)
    d.places = vec<hvgl_place_t>.alloc(&ac.heap, hvgl_place_t{c: 1.0}, places)
    d.points = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var own = hvgl_u16(at + 2)
    for i in 0..coords.count {
        if i < own && i < axes { d.axes[i] = (coords.v[i] as f64) / 16384.0 }
    }
    var ok = d.draw(glyph as int, 0, axes, 0, places)
    d.axes.deinit()
    d.places.deinit()
    d.points.deinit()
    return font_sfnt_outline_units_t{ok: ok, commands: d.commands}
}

// The outline of `glyph` at `coords` in em, y down.
fn font_hvgl_outline(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 skew):outline_glyph_option_t {
    if !f.ok { return outline_glyph_option_t{} }
    var got = font_hvgl_commands(f, glyph, coords)
    if !got.ok {
        got.commands.deinit()
        return outline_glyph_option_t{}
    }
    return outline_glyph_of_units(got.commands, font_var_advance(f, glyph, coords), f.units_per_em as f32, skew)
}

// The outline of `glyph` at `coords` in em, y down, from the table the font has it in: glyf before CFF2 and CFF, as
// read-fonts has it, then hvgl.
pub fn font_outline_at(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 skew):outline_glyph_option_t {
    if f.hvgl_off > 0 { return font_hvgl_outline(f, glyph, coords, skew) }
    if (f.cff_off > 0 || f.cff2_off > 0) && (f.glyf_off <= 0 || f.loca_off <= 0) { return font_cff_outline_at(f, glyph, coords, skew) }
    return font_var_outline(f, glyph, coords, skew)
}
