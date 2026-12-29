mod core

import allocator as ac
import libc
import cpui.src.render

// What is kept of a window's picture while nothing is drawn into it. Most of a picture is ground: a row of a list has an icon
// and a name at one end and a word at the other. So a window that rests shows only the parts of the picture that hold
// something, packed into a smaller one, the sheet, and the system may have the memory of the picture until the next frame.
// Chromium's compositor and Firefox's do the same with their tiles: one that is all of one color has no memory.

// The parts are cut along columns and rows of so many pixels.
const REST_COLUMN = 16
const REST_ROW = 8
const REST_COLUMNS = 512
// What a part costs beside its pixels, in bytes: a layer here and one in the window server, and their work.
const REST_PART = 16384
const REST_PARTS = 96

// The pixels x, y, w, h of the picture show those from sheet_x, sheet_y on in the sheet: as many, or a single column or a
// single pixel drawn out over all of the part.
pub type rest_part_t = struct {
    render.irect_t area
    i32 sheet_x
    i32 sheet_y
    i32 sheet_w
    i32 sheet_h
}

pub type rest_sheet_t = struct {
    i32 width
    i32 height
    // With an opaque picture the first part is the ground, under all others; a transparent one's ground is nothing.
    bool opaque
    u32 ground
    vec<rest_part_t> parts
}

pub fn rest_sheet_t.deinit(*self):void { self.parts.deinit() }

// A column of some rows, as a bit set: it has a pixel that is not ground; it has one unlike the one to its left.
const REST_HOLDS = 1
const REST_ROUGH = 2

// The pixels x0..x1 of `rows` rows from `line` on.
fn rest_column(int line, int pitch, int rows, int x0, int x1, u32 ground):u8 {
    var state = 0
    if x0 == 0 { state = REST_ROUGH }
    var pair = (ground as u64) << 32 | (ground as u64)
    var from = line + x0 * 4
    var bytes = (x1 - x0) * 4
    for var y = 0; y < rows; y += 1 {
        u64 other = 0
        var i = 0
        for i + 8 <= bytes {
            other = other | (*((from + i) as anyptr as ptr<u64>) ^ pair)
            i += 8
        }
        if i < bytes { other = other | ((*((from + i) as anyptr as ptr<u32>) ^ ground) as u64) }
        if other != 0 { state = state | REST_HOLDS }
        if (state & REST_ROUGH) == 0 {
            if other == 0 {
                if *((from - 4) as anyptr as ptr<u32>) != ground { state = state | REST_ROUGH }
            } else {
                other = 0
                i = 0
                for i + 8 <= bytes {
                    other = other | (*((from + i) as anyptr as ptr<u64>) ^ *((from + i - 4) as anyptr as ptr<u64>))
                    i += 8
                }
                if i < bytes { other = other | ((*((from + i) as anyptr as ptr<u32>) ^ *((from + i - 4) as anyptr as ptr<u32>)) as u64) }
                if other != 0 { state = state | REST_ROUGH }
            }
        }
        if state == (REST_HOLDS | REST_ROUGH) { return state as u8 }
        from += pitch
    }
    return state as u8
}

// Cuts the rows y0..y1, whose columns are `states`, into parts, and adds them to `parts` unless that is null; returns what
// they cost in bytes. A run of columns that are alike in every row is one column drawn out.
fn rest_cut(ptr<[u8; 512]> states, int columns, int width, int y0, int y1, ptr<vec<rest_part_t>> parts):int {
    var cost = 0
    var rows = y1 - y0
    var column = REST_COLUMN * rows * 4
    var i = 0
    for i < columns {
        if (states[i] as int & REST_HOLDS) == 0 {
            i += 1
            continue
        }
        // Up to the next gap that is worth a part of its own.
        var end = i + 1
        for var k = end; k < columns && (k - end) * column < REST_PART; k += 1 {
            if (states[k] as int & REST_HOLDS) != 0 { end = k + 1 }
        }
        var from = i
        for i < end {
            var flat = i
            for flat < end && (states[flat] as int & REST_ROUGH) == 0 { flat += 1 }
            if (flat - i) * column <= REST_PART * 2 {
                i = flat + 1
                if i > end { i = end }
                continue
            }
            if i > from { cost += rest_add(parts, from * REST_COLUMN, i * REST_COLUMN, y0, y1, 0) }
            var x1 = flat * REST_COLUMN
            if x1 > width { x1 = width }
            cost += rest_add(parts, i * REST_COLUMN, x1, y0, y1, 1)
            from = flat
            i = flat
        }
        if end > from {
            var x1 = end * REST_COLUMN
            if x1 > width { x1 = width }
            cost += rest_add(parts, from * REST_COLUMN, x1, y0, y1, 0)
        }
        i = end
    }
    return cost
}

// `sheet_w` 0: as wide as the part.
fn rest_add(ptr<vec<rest_part_t>> parts, int x0, int x1, int y0, int y1, int sheet_w):int {
    var w = sheet_w
    if w == 0 { w = x1 - x0 }
    if parts != null {
        parts.push(rest_part_t{area: render.irect_t{x0: x0 as i32, y0: y0 as i32, x1: x1 as i32, y1: y1 as i32}, sheet_w: w as i32, sheet_h: (y1 - y0) as i32})
    }
    return REST_PART + w * (y1 - y0) * 4
}

// The color most of the picture has, as far as every 64th pixel of every 16th row tells.
fn rest_ground(int base, int pitch, int width, int height):u32 {
    u32 color = 0
    var lead = 0
    for var y = 8; y < height; y += 16 {
        for var x = 32; x < width; x += 64 {
            var at = *((base + y * pitch + x * 4) as anyptr as ptr<u32>)
            if lead == 0 {
                color = at
                lead = 1
            } else if at == color { lead += 1 } else { lead -= 1 }
        }
    }
    return color
}

// Cuts the picture of `width` times `height` pixels at `base`, `stride` a row, into parts and gives each a place in the
// sheet. No parts when that would not save a quarter of the memory.
pub fn rest_parts(anyptr base, int stride, int width, int height, bool opaque):rest_sheet_t {
    var sheet = rest_sheet_t{opaque: opaque, parts: vec<rest_part_t>.alloc(&ac.heap, rest_part_t{}, 0)}
    var columns = (width + REST_COLUMN - 1) / REST_COLUMN
    if columns > REST_COLUMNS || height < REST_ROW { return sheet }
    var pitch = stride * 4
    if opaque {
        sheet.ground = rest_ground(base as int, pitch, width, height)
        sheet.parts.push(rest_part_t{area: render.irect_t{x1: width as i32, y1: height as i32}, sheet_w: 1, sheet_h: 1})
    }
    // Rows are added to those above as long as one part for both costs no more than two.
    [u8; 512] above = []
    [u8; 512] both = []
    [u8; 512] here = []
    var top = 0
    var cost = 0
    for var y = 0; y < height; y += REST_ROW {
        var end = y + REST_ROW
        if end > height { end = height }
        for var i = 0; i < columns; i += 1 {
            var x1 = (i + 1) * REST_COLUMN
            if x1 > width { x1 = width }
            here[i] = rest_column(base as int + y * pitch, pitch, end - y, i * REST_COLUMN, x1, sheet.ground)
            both[i] = above[i] | here[i]
        }
        var alone = rest_cut(&here, columns, width, y, end, null)
        var joined = rest_cut(&both, columns, width, top, end, null)
        if y > 0 && joined > cost + alone {
            rest_cut(&above, columns, width, top, y, &sheet.parts)
            above = here
            top = y
            cost = alone
        } else {
            above = both
            cost = joined
        }
    }
    rest_cut(&above, columns, width, top, height, &sheet.parts)
    if sheet.parts.len() > REST_PARTS || !sheet.pack(width * height / 4 * 3) {
        sheet.parts.deinit()
        sheet.parts = vec<rest_part_t>.alloc(&ac.heap, rest_part_t{}, 0)
    }
    return sheet
}

// Places the parts in shelves, the high ones first, in a sheet of the width that takes the fewest pixels; false when those are more
// than `most`.
fn rest_sheet_t.pack(*self, int most):bool {
    var count = self.parts.len()
    [i32; 96] order = []
    var widest = 1
    for var i = 0; i < count; i += 1 {
        var part = self.parts[i]
        if part.sheet_w as int > widest { widest = part.sheet_w as int }
        var k = i
        for k > 0 && self.parts[order[k - 1] as int].sheet_h < part.sheet_h {
            order[k] = order[k - 1]
            k -= 1
        }
        order[k] = i as i32
    }
    var best = 0
    var best_width = 0
    for var width = (widest + 15) / 16 * 16; width < widest * 4 + 256; width += 64 {
        var pixels = self.shelve(&order, width) * width
        if best_width == 0 || pixels < best {
            best = pixels
            best_width = width
        }
    }
    if best > most { return false }
    self.width = best_width as i32
    self.height = self.shelve(&order, best_width) as i32
    return true
}

// Places the parts in a sheet that wide and returns how high it is.
fn rest_sheet_t.shelve(*self, ptr<[i32; 96]> order, int width):int {
    var x = 0
    var y = 0
    var high = 0
    for var i = 0; i < self.parts.len(); i += 1 {
        var part = &self.parts[order[i] as int]
        if x + part.sheet_w as int > width {
            y += high
            x = 0
            high = 0
        }
        if part.sheet_h as int > high { high = part.sheet_h as int }
        part.sheet_x = x as i32
        part.sheet_y = y as i32
        x += part.sheet_w as int
    }
    return y + high
}

// Copies the parts of the picture at `base` to their places in the sheet at `to`, strides in pixels.
pub fn rest_sheet_t.fill(*self, anyptr to, int to_stride, anyptr base, int stride):void {
    for var i = 0; i < self.parts.len(); i += 1 {
        var part = self.parts[i]
        var target = to as int + (part.sheet_y as int * to_stride + part.sheet_x as int) * 4
        if self.opaque && i == 0 {
            *(target as anyptr as ptr<u32>) = self.ground
            continue
        }
        var from = base as int + (part.area.y0 as int * stride + part.area.x0 as int) * 4
        for var y = 0; y < part.sheet_h as int; y += 1 {
            libc.memcpy((target + y * to_stride * 4) as anyptr, (from + y * stride * 4) as anyptr, (part.sheet_w as int * 4) as u64)
        }
    }
}
