#!target darwin

import allocator as ac
import cpui.src.font.{font_coords_t, font_outline_at, font_sfnt_t, OUTLINE_CMD_CLOSE, OUTLINE_CMD_LINE, OUTLINE_CMD_MOVE}
import cpui.src.testkit as tk

// The table `hvgl` with parts made here. tests/unit/font_face_test.x compares those of PingFang with the system.

type bytes_t = struct {
    vec<u8> v
}

fn bytes_t.put_u16(*self, int value) {
    self.v.push((value & 255) as u8)
    self.v.push((value >> 8 & 255) as u8)
}

fn bytes_t.put_u32(*self, int value) {
    self.put_u16(value & 0xffff)
    self.put_u16(value >> 16 & 0xffff)
}

fn bytes_t.put_f32(*self, f32 value) { self.put_u32(*(&value as anyptr as ptr<u32>) as int) }

fn bytes_t.put_f64(*self, f64 value) {
    var bits = *(&value as anyptr as ptr<u64>)
    self.put_u32((bits & 0xffffffff as u64) as int)
    self.put_u32((bits >> 32) as int)
}

fn bytes_new():bytes_t { return bytes_t{v: vec<u8>.alloc(&ac.heap, 0 as u8, 0)} }

// A square from 0 to 100 whose right side moves 40 to the right as its axis goes to 1; its corners have their control
// points on themselves.
fn square():bytes_t {
    var p = bytes_new()
    p.put_u16(0)
    p.put_u16(1)
    p.put_u16(1)
    p.put_u16(4)
    p.put_u16(4)
    for i in 0..4 { p.v.push(1 as u8) }
    for p.v.len() % 8 != 0 { p.v.push(0 as u8) }
    [f64; 8] at = [0.0, 0.0, 0.0, 100.0, 100.0, 100.0, 100.0, 0.0]
    for i in 0..4 {
        for turn in 0..2 {
            p.put_f64(at[2 * i])
            p.put_f64(at[2 * i + 1])
        }
    }
    for i in 0..16 { p.put_f64(0.0) }
    for i in 0..16 {
        if i >= 8 && i % 2 == 0 { p.put_f64(40.0) } else { p.put_f64(0.0) }
    }
    return p
}

// The square twice: where it is with half of its axis, and turned by a quarter and moved by (300, 10). The composite's
// own axis turns the first about (50, 50), by half a turn at 1.
fn pair():bytes_t {
    var p = bytes_new()
    p.put_u16(1) // composite
    p.put_u16(1) // own axes
    p.put_u16(2) // subparts
    p.put_u16(3) // parts of the tree
    p.put_u16(3) // axes of the tree
    p.put_u16(1)
    p.put_u16(1) // axes at rest
    p.put_u16(0)
    p.put_u16(1) // moves at rest
    p.put_u16(1) // turns at rest
    p.put_u16(1) // moves of ends
    p.put_u16(1) // turns of ends
    // Where the lists are, in fours of bytes.
    p.put_u16(9)
    p.put_u16(13)
    p.put_u16(15)
    p.put_u16(16)
    p.put_u16(16)
    p.put_u16(22)
    // Subparts: part, place, axis.
    p.put_u32(0)
    p.put_u16(0)
    p.put_u16(0)
    p.put_u32(0)
    p.put_u16(1)
    p.put_u16(1)
    // Where the columns of ends start, then the row of the axis at rest.
    p.put_u16(0)
    p.put_u16(0)
    p.put_u16(0)
    p.put_u16(0)
    p.put_f32(0.5)
    // Moves: at rest, of the end, (row, column) of the end, row at rest.
    p.put_f32(300.0)
    p.put_f32(10.0)
    p.put_f32(100.0)
    p.put_f32(100.0)
    p.put_u16(0)
    p.put_u16(1)
    p.put_u16(1)
    p.put_u16(0)
    // Turns, the same way.
    p.put_f32(1.5707964)
    p.put_f32(3.1415927)
    p.put_u16(0)
    p.put_u16(1)
    p.put_u16(1)
    p.put_u16(0)
    for p.v.len() % 8 != 0 { p.v.push(0 as u8) }
    return p
}

fn table():bytes_t {
    var parts = vec<bytes_t>.alloc(&ac.heap, square(), 1)
    parts.push(pair())
    var t = bytes_new()
    t.put_u16(3)
    t.put_u16(1)
    t.put_u32(0)
    t.put_u32(parts.len())
    t.put_u32(24)
    t.put_u32(parts.len())
    t.put_u32(0)
    var at = 4 * (parts.len() + 1)
    at = at + (8 - (24 + at) % 8) % 8
    for i in 0..parts.len() {
        t.put_u32(at)
        at += parts[i].v.len()
    }
    t.put_u32(at)
    for t.v.len() % 8 != 0 { t.v.push(0 as u8) }
    for i in 0..parts.len() {
        for k in 0..parts[i].v.len() { t.v.push(parts[i].v[k]) }
    }
    return t
}

// The font of the table, which is 8 bytes into the data, as an offset of 0 says a font has none.
fn font_of(ptr<bytes_t> table):font_sfnt_t {
    var data = (&table.v[0] as anyptr as int - 8) as anyptr
    return font_sfnt_t{ok: true, data: data, len: table.v.len() + 8, units_per_em: 1, hvgl_off: 8, hvgl_len: table.v.len()}
}

fn at(f32 value, f32 wanted):bool { return value - wanted < 0.01 as f32 && wanted - value < 0.01 as f32 }

// Draws the pair with its axis at `axis` and compares the corners of its squares, y up.
fn test_pair(f32 axis, [f32; 16] corners) {
    var t = table()
    var coords = font_coords_t{count: 1}
    coords.v[0] = (axis * 16384.0 as f32) as i16
    var got = font_outline_at(font_of(&t), 1 as u16, coords, 0.0 as f32)
    tk.check(got.ok && got.value.outline.len() == 12, 'two squares of a move, four sides and a close')
    if !got.ok || got.value.outline.len() != 12 { return }
    for i in 0..12 {
        var c = got.value.outline[i]
        var k = i % 6
        if k == 5 {
            tk.check(c.kind == OUTLINE_CMD_CLOSE, 'a square is closed')
            continue
        }
        if k == 0 { tk.check(c.kind == OUTLINE_CMD_MOVE, 'a square begins with a move') } else { tk.check(c.kind == OUTLINE_CMD_LINE, 'a side is straight') }
        var corner = 2 * (i / 6 * 4 + k % 4)
        tk.check(at(c.x0, corners[corner]) && at(-c.y0, corners[corner + 1]), 'a corner is where the parts put it')
    }
    got.value.outline.deinit()
}

// Any byte of the table wrong: what is drawn does not matter, but it ends and reads nothing outside.
fn test_broken() {
    [int; 5] wrong = [0, 1, 2, 127, 255]
    var t = table()
    var drawn = 0
    var coords = font_coords_t{count: 1}
    coords.v[0] = 9000 as i16
    for i in 0..t.v.len() {
        var was = t.v[i]
        for k in 0..5 {
            t.v[i] = wrong[k] as u8
            var got = font_outline_at(font_of(&t), 1 as u16, coords, 0.0 as f32)
            if got.ok {
                drawn += 1
                got.value.outline.deinit()
            }
        }
        t.v[i] = was
    }
    tk.check(drawn > 0 && drawn < 5 * t.v.len(), 'some of the broken tables draw and some do not')
}

fn main() {
    test_pair(0.0, [0.0, 0.0, 0.0, 100.0, 120.0, 100.0, 120.0, 0.0, 300.0, 10.0, 200.0, 10.0, 200.0, 110.0, 300.0, 110.0])
    test_pair(0.5, [100.0, 0.0, 0.0, 0.0, 0.0, 120.0, 100.0, 120.0, 300.0, 10.0, 200.0, 10.0, 200.0, 110.0, 300.0, 110.0])
    test_pair(1.0, [100.0, 100.0, 100.0, 0.0, -20.0, 0.0, -20.0, 100.0, 300.0, 10.0, 200.0, 10.0, 200.0, 110.0, 300.0, 110.0])
    test_broken()
    tk.report('hvgl')
}
