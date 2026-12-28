mod render

import libc
import allocator as ac
import reflect.{vec_t}

// Port of zeno 0.3.3 src/raster.rs fill rasterization (fixed-point scanline
// cell accumulation, nonzero/even-odd coverage) with the linear/quadratic/
// cubic subdivision of zeno::Mask. This is the algorithm CPUI's
// render/vector.rs::rasterize_to_canvas uses through zeno::Mask for
// Frame::fill_path. Curves use zeno's own split_quad/split_cubic thresholds.
//
// Scope: this file ports the *fill* rasterizer only (PathBuilder verbs
// MoveTo/LineTo/QuadTo/CurveTo/Close). Zeno's stroker (stroke.rs) and the
// adaptive-cell storage optimization are not ported. zeno's HeapStorage keeps
// the cells of a row in order, each one placed from the row's start; here they
// are kept as they come and put in order by `finish`, a row at a time.


pub const ZENO_FILL_NON_ZERO = 0
pub const ZENO_FILL_EVEN_ODD = 1

pub type zeno_fixed_t = struct {
    i32 x
    i32 y
}

pub type zeno_cell_t = struct {
    i32 x
    i32 cover
    i32 area
    i32 next
}

fn zeno_trunc(i32 v):i32 { return v >> 8 }
fn zeno_fract(i32 v):i32 { return v & 255 }
fn zeno_abs_i32(i32 v):i32 { if v < 0 { return -v }; return v }

fn zeno_byte_set(ptr<u8> mask, int i, u8 v) {
    var p = (mask as anyptr as int + i) as anyptr as ptr<u8>
    *p = v
}

pub type zeno_raster_t = struct {
    // Bounds in whole pixels (mask covers 0..width x 0..height).
    i32 xmin
    i32 xmax
    i32 ymin
    i32 ymax
    i32 height
    i32 min_y
    // Current subpath start / state (fixed point, relative mask origin).
    i32 start_x
    i32 start_y
    bool closed
    i32 x
    i32 y
    i32 px
    i32 py
    i32 cover
    i32 area
    bool invalid
    vec<zeno_cell_t> cells
    vec<i32> indices
    // The subdivision stack of quad_to_fixed and curve_to_fixed (zeno's [FixedPoint; 33] and
    // [FixedPoint; 129] arrays), kept with the cells.
    vec<zeno_fixed_t> arc
    // finish: the cover and area of each column of a row, from -1 on, and a bit for each with a cell. All 0 between rows.
    vec<i32> sums
    vec<u64> seen
    // draw: the coverage of a row where it changes from pixel to pixel.
    vec<u8> line
    // Not 0 while a small mask is filled (zeno_small.x): the grid, in `sums`, and the bytes of one of its rows.
    int grid
    int grid_row
}

// A rasterizer with empty buffers, kept and reset for each mask as zeno::Scratch keeps its
// HeapStorage (render/vector.x vector_scratch_t).
pub fn zeno_raster_scratch_new():zeno_raster_t {
    var r = zeno_raster_t{}
    r.cells = vec<zeno_cell_t>.alloc(&ac.heap, zeno_cell_t{}, 0)
    r.indices = vec<i32>.alloc(&ac.heap, -1 as i32, 0)
    r.arc = vec<zeno_fixed_t>.alloc(&ac.heap, zeno_fixed_t{}, 129)
    r.sums = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    r.seen = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
    r.line = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    return r
}

// Ready for the rows from..to of a mask w wide: no cells, every row empty, the state of a new rasterizer.
fn zeno_raster_t.reset(*self, int w, int from, int to) {
    var h = to - from
    self.xmin = 0
    self.ymin = from as i32
    self.xmax = w as i32
    self.ymax = to as i32
    self.height = h as i32
    self.min_y = from as i32
    self.start_x = 0
    self.start_y = 0
    self.closed = true
    self.x = 0
    self.y = 0
    self.px = 0
    self.py = 0
    self.cover = 0
    self.area = 0
    self.invalid = true
    vector_vec_empty(&self.cells as anyptr)
    vector_vec_empty(&self.indices as anyptr)
    var i = 0
    for i < h {
        self.indices.push(-1 as i32)
        i += 1
    }
    // path_word takes 64 columns.
    for self.sums.len() < (w + 64) / 64 * 128 {
        self.sums.push(0 as i32)
    }
    for self.seen.len() < (w + 64) / 64 {
        self.seen.push(0 as u64)
    }
}

pub fn zeno_raster_t.free(*self) {
    self.cells.deinit()
    self.indices.deinit()
    self.arc.deinit()
    self.sums.deinit()
    self.seen.deinit()
    self.line.deinit()
}

fn zeno_raster_t.storage_set(*self, i32 x, i32 y, i32 area, i32 cover) {
    var yindex = (y - self.min_y) as int
    if yindex < 0 || yindex >= self.indices.len() { return }
    var last = self.indices[yindex]
    if last != -1 {
        var cell = &self.cells[last as int]
        if cell.x == x {
            cell.area += area
            cell.cover += cover
            return
        }
    }
    self.indices[yindex] = self.cells.len() as i32
    self.cells.push(zeno_cell_t{x: x, area: area, cover: cover, next: last})
}

fn zeno_raster_t.set_cell(*self, i32 x, i32 y) {
    if !self.invalid && (self.area != 0 || self.cover != 0) {
        self.storage_set(self.x, self.y, self.area, self.cover)
    }
    self.area = 0
    self.cover = 0
    var nx = x
    if nx <= self.xmin - 1 { nx = self.xmin - 1 }
    self.x = nx
    self.y = y
    var bad = false
    if y >= self.ymax || y < self.ymin || x >= self.xmax { bad = true }
    self.invalid = bad
}

fn zeno_raster_t.move_to_fixed(*self, i32 x, i32 y) {
    if self.grid != 0 {
        self.grid_move(x, y)
        return
    }
    self.set_cell(zeno_trunc(x), zeno_trunc(y))
    self.px = x
    self.py = y
}

fn zeno_udiv(i32 a, i32 b):i32 {
    var ua = a as u64
    var ub = b as u64
    var prod = ua * ub
    return (prod >> 24) as i32
}

// Room for `count` cells more.
fn zeno_raster_t.room(*self, int count) {
    var header = &self.cells as anyptr as ptr<vec_t>
    for header.capacity - header.length < count {
        self.cells.grow()
    }
}

// a / b, rounded down.
fn zeno_floor_div(int a, int b):int {
    var q = a / b
    if a % b != 0 && (a < 0) != (b < 0) { q -= 1 }
    return q
}

// The cells a slanted line crosses on its way from (fx1, fy1) in cell (ex1, ey1) to cell (ex2, ey2), and where in the last
// one it enters. What set_cell and storage_set do for each is done here with the state in registers.
fn zeno_raster_t.cross(*self, i32 from_x, i32 from_y, i32 from_fx, i32 from_fy, i32 ex2, i32 ey2, i32 dx, i32 dy, ptr<i32> to_fx, ptr<i32> to_fy) {
    var ex1 = from_x
    var ey1 = from_y
    var fx1 = from_fx
    var fy1 = from_fy
    var prod = dx * fy1 - dy * fx1
    var dx_r = 0 as i32
    if ex1 != ex2 { dx_r = 0x00FFFFFF / dx }
    var dy_r = 0 as i32
    if ey1 != ey2 { dy_r = 0x00FFFFFF / dy }
    // One for each column and row it passes, and those outside the mask are not kept.
    var wide = min_i32(zeno_abs_i32(ex2 - ex1), self.xmax - self.xmin + (2 as i32))
    var tall = min_i32(zeno_abs_i32(ey2 - ey1), self.ymax - self.ymin + (2 as i32))
    self.room((wide + tall) as int + 2)
    var header = &self.cells as anyptr as ptr<vec_t>
    var cells = header.data as int
    var count = header.length
    var rows = &self.indices[0] as anyptr as int
    var min_y = self.min_y
    var xmin = self.xmin - 1
    var xmax = self.xmax
    var ymin = self.ymin
    var ymax = self.ymax
    var x = self.x
    var y = self.y
    var cover = self.cover
    var area = self.area
    var invalid = self.invalid
    var dx256 = dx * (256 as i32)
    var dy256 = dy * (256 as i32)
    // A line that comes from above the rows of the mask, or from below them: from the last cell there on.
    var skip = 0 as i32
    if dy > 0 && ey1 + (1 as i32) < ymin { skip = ymin - 1 - ey1 }
    if dy < 0 && ey1 > ymax { skip = ymax - ey1 }
    if skip != 0 {
        // Where it leaves that row, from the left of the cell it starts in, and in which column that is: one that goes up
        // and to the left leaves a cell at its right corner, not the next one at its left.
        var down = (skip as int) * 256 - fy1 as int
        if dy > 0 { down += 256 }
        var column = (zeno_floor_div((dx as int) * down, dy as int) + fx1 as int) >> 8
        var there = prod as int - (dx256 as int) * (skip as int) + (dy256 as int) * column
        if dy < 0 && dx < 0 && there == 0 {
            column -= 1
            there -= dy256 as int
        }
        prod = there as i32
        ex1 += column as i32
        ey1 += skip
    }
    for true {
        if prod <= 0 && prod - dx256 > 0 {
            var fy2 = zeno_udiv(-prod, -dx_r)
            prod -= dy256
            cover += fy2 - fy1
            area += (fy2 - fy1) * fx1
            fx1 = 256
            fy1 = fy2
            ex1 -= 1
        } else if prod - dx256 <= 0 && prod - dx256 + dy256 > 0 {
            prod -= dx256
            var fx2 = zeno_udiv(-prod, dy_r)
            var step = (256 as i32) - fy1
            cover += step
            area += step * (fx1 + fx2)
            fx1 = fx2
            fy1 = 0
            ey1 += 1
        } else if prod - dx256 + dy256 <= 0 && prod + dy256 >= 0 {
            prod += dy256
            var fy2 = zeno_udiv(prod, dx_r)
            cover += fy2 - fy1
            area += (fy2 - fy1) * (fx1 + (256 as i32))
            fx1 = 0
            fy1 = fy2
            ex1 += 1
        } else {
            var fx2 = zeno_udiv(prod, -dy_r)
            prod += dx256
            cover -= fy1
            area -= fy1 * (fx1 + fx2)
            fx1 = fx2
            fy1 = 256
            ey1 -= 1
        }
        if !invalid && (area != 0 || cover != 0) {
            var row = (rows + (y - min_y) as int * 4) as anyptr as ptr<i32>
            var last = *row
            var cell = (cells + last as int * 16) as anyptr as ptr<zeno_cell_t>
            if last != -1 && cell.x == x {
                cell.area += area
                cell.cover += cover
            } else {
                cell = (cells + count * 16) as anyptr as ptr<zeno_cell_t>
                cell.x = x
                cell.cover = cover
                cell.area = area
                cell.next = last
                *row = count as i32
                count += 1
            }
        }
        area = 0
        cover = 0
        x = ex1
        if x < xmin { x = xmin }
        y = ey1
        invalid = ey1 >= ymax || ey1 < ymin || ex1 >= xmax
        if ex1 == ex2 && ey1 == ey2 { break }
        if invalid && ((dy > 0 && ey1 >= ymax) || (dy < 0 && ey1 < ymin)) {
            // It does not come back.
            x = ex2
            y = ey2
            break
        }
    }
    header.length = count
    self.x = x
    self.y = y
    self.cover = 0
    self.area = 0
    self.invalid = invalid
    *to_fx = fx1
    *to_fy = fy1
}

fn zeno_raster_t.line_to_fixed(*self, i32 to_x, i32 to_y) {
    if self.grid != 0 {
        self.grid_line(to_x, to_y)
        return
    }
    var ey1 = zeno_trunc(self.py)
    var ey2 = zeno_trunc(to_y)
    if (ey1 >= self.ymax && ey2 >= self.ymax) || (ey1 < self.ymin && ey2 < self.ymin) {
        self.px = to_x
        self.py = to_y
        return
    }
    var ex1 = zeno_trunc(self.px)
    var ex2 = zeno_trunc(to_x)
    var fx1 = zeno_fract(self.px)
    var fy1 = zeno_fract(self.py)
    var dx = to_x - self.px
    var dy = to_y - self.py
    if ex1 == ex2 && ey1 == ey2 {
        // empty
    } else if dy == 0 {
        self.set_cell(ex2, ey2)
        self.px = to_x
        self.py = to_y
        return
    } else if dx == 0 {
        // Above the rows of the mask and below them there is nothing to keep.
        if dy > 0 {
            if ey1 + (1 as i32) < self.ymin { ey1 = self.ymin - 1 }
            for true {
                if ey1 >= self.ymax {
                    self.set_cell(ex1, ey2)
                    break
                }
                var fy2 = (256 as i32)
                self.cover = self.cover + (fy2 - fy1)
                self.area = self.area + (fy2 - fy1) * fx1 * 2
                fy1 = 0
                ey1 += 1
                self.set_cell(ex1, ey1)
                if ey1 == ey2 { break }
            }
        } else {
            if ey1 > self.ymax { ey1 = self.ymax }
            for true {
                if ey1 < self.ymin {
                    self.set_cell(ex1, ey2)
                    break
                }
                var fy2b = 0 as i32
                self.cover = self.cover + (fy2b - fy1)
                self.area = self.area + (fy2b - fy1) * fx1 * 2
                fy1 = (256 as i32)
                ey1 -= 1
                self.set_cell(ex1, ey1)
                if ey1 == ey2 { break }
            }
        }
    } else {
        self.cross(ex1, ey1, fx1, fy1, ex2, ey2, dx, dy, &fx1, &fy1)
    }
    var fx2_end = zeno_fract(to_x)
    var fy2_end = zeno_fract(to_y)
    self.cover += fy2_end - fy1
    self.area += (fy2_end - fy1) * (fx1 + fx2_end)
    self.px = to_x
    self.py = to_y
}

// Splits the curve at the start of `at` in two.
fn zeno_split_quad(ptr<[zeno_fixed_t; 5]> at) {
    var end = at[2]
    var control = at[1]
    var ax = at[0].x + control.x
    var ay = at[0].y + control.y
    var bx = control.x + end.x
    var by = control.y + end.y
    at[4] = end
    at[3].x = bx >> 1
    at[3].y = by >> 1
    at[2].x = (ax + bx) >> 2
    at[2].y = (ay + by) >> 2
    at[1].x = ax >> 1
    at[1].y = ay >> 1
}

fn zeno_split_cubic(ptr<vec<zeno_fixed_t>> arc, int a) {
    (*arc)[a + 6].x = (*arc)[a + 3].x
    var a0 = (*arc)[a].x + (*arc)[a + 1].x
    var b0 = (*arc)[a + 1].x + (*arc)[a + 2].x
    var c0 = (*arc)[a + 2].x + (*arc)[a + 3].x
    (*arc)[a + 5].x = c0 >> 1
    c0 += b0
    (*arc)[a + 4].x = c0 >> 2
    (*arc)[a + 1].x = a0 >> 1
    a0 += b0
    (*arc)[a + 2].x = a0 >> 2
    (*arc)[a + 3].x = (a0 + c0) >> 3
    (*arc)[a + 6].y = (*arc)[a + 3].y
    var a1 = (*arc)[a].y + (*arc)[a + 1].y
    var b1 = (*arc)[a + 1].y + (*arc)[a + 2].y
    var c1 = (*arc)[a + 2].y + (*arc)[a + 3].y
    (*arc)[a + 5].y = c1 >> 1
    c1 += b1
    (*arc)[a + 4].y = c1 >> 2
    (*arc)[a + 1].y = a1 >> 1
    a1 += b1
    (*arc)[a + 2].y = a1 >> 2
    (*arc)[a + 3].y = (a1 + c1) >> 3
}

fn zeno_raster_t.quad_to_fixed(*self, i32 cx, i32 cy, i32 to_x, i32 to_y) {
    var from_x = self.px
    var from_y = self.py
    var row0 = zeno_trunc(to_y)
    var row1 = zeno_trunc(cy)
    var row2 = zeno_trunc(from_y)
    if (row0 >= self.ymax && row1 >= self.ymax && row2 >= self.ymax) || (row0 < self.ymin && row1 < self.ymin && row2 < self.ymin) {
        self.px = to_x
        self.py = to_y
        return
    }
    var dx = zeno_abs_i32(from_x + to_x - (2 as i32) * cx)
    var dy = zeno_abs_i32(from_y + to_y - (2 as i32) * cy)
    if dx < dy { dx = dy }
    var draw = 1
    for dx > (256 as i32) / 4 {
        dx >>= 2
        draw <<= 1
    }
    if draw == 1 {
        self.line_to_fixed(to_x, to_y)
        return
    }
    // The curves still to draw, the next one last, each from its end to where the one before it ends: draw is at most
    // 2^14 for coordinates of 32 bits, and each split keeps two points more.
    var base = &self.arc[0] as anyptr as int
    var at = base as anyptr as ptr<[zeno_fixed_t; 5]>
    at[0] = zeno_fixed_t{x: to_x, y: to_y}
    at[1] = zeno_fixed_t{x: cx, y: cy}
    at[2] = zeno_fixed_t{x: from_x, y: from_y}
    for true {
        var split = draw & (0 - draw)
        for true {
            split >>= 1
            if split == 0 { break }
            zeno_split_quad(at)
            at = (at as anyptr as int + 2 * @sizeof(zeno_fixed_t)) as anyptr as ptr<[zeno_fixed_t; 5]>
        }
        self.line_to_fixed(at[0].x, at[0].y)
        draw -= 1
        if draw == 0 { break }
        at = (at as anyptr as int - 2 * @sizeof(zeno_fixed_t)) as anyptr as ptr<[zeno_fixed_t; 5]>
    }
}

fn zeno_raster_t.curve_to_fixed(*self, i32 c1x, i32 c1y, i32 c2x, i32 c2y, i32 to_x, i32 to_y) {
    var arc = self.arc
    arc[0].x = to_x
    arc[0].y = to_y
    arc[1].x = c2x
    arc[1].y = c2y
    arc[2].x = c1x
    arc[2].y = c1y
    arc[3].x = self.px
    arc[3].y = self.py
    if (zeno_trunc(arc[0].y) >= self.ymax && zeno_trunc(arc[1].y) >= self.ymax && zeno_trunc(arc[2].y) >= self.ymax && zeno_trunc(arc[3].y) >= self.ymax) || (zeno_trunc(arc[0].y) < self.ymin && zeno_trunc(arc[1].y) < self.ymin && zeno_trunc(arc[2].y) < self.ymin && zeno_trunc(arc[3].y) < self.ymin) {
        self.px = arc[0].x
        self.py = arc[0].y
        return
    }
    var a = 0
    for true {
        var bad = false
        var v1 = (2 as i32) * arc[a].x - (3 as i32) * arc[a + 1].x + arc[a + 3].x
        var v2 = (2 as i32) * arc[a].y - (3 as i32) * arc[a + 1].y + arc[a + 3].y
        var v3 = arc[a].x - (3 as i32) * arc[a + 2].x + (2 as i32) * arc[a + 3].x
        var v4 = arc[a].y - (3 as i32) * arc[a + 2].y + (2 as i32) * arc[a + 3].y
        if zeno_abs_i32(v1) > (256 as i32) / 2 || zeno_abs_i32(v2) > (256 as i32) / 2 || zeno_abs_i32(v3) > (256 as i32) / 2 || zeno_abs_i32(v4) > (256 as i32) / 2 { bad = true }
        if bad {
            if 129 - a >= 7 {
                zeno_split_cubic(&arc, a)
                a += 3
                continue
            } else {
                self.line_to_fixed(to_x, to_y)
                return
            }
        }
        self.line_to_fixed(arc[a].x, arc[a].y)
        if a == 0 {
            return
        }
        a -= 3
    }
}

fn zeno_coverage(int fill, i32 coverage_in):u8 {
    var coverage = coverage_in >> 9
    if fill == ZENO_FILL_EVEN_ODD {
        coverage = coverage & 511
        if coverage >= 256 { coverage = 511 - coverage }
    } else {
        if coverage < 0 { coverage = -coverage - 1 }
        if coverage >= 256 { coverage = 255 }
    }
    return coverage as u8
}

// Writes the columns from..to of a row.
fn zeno_run(ptr<u8> row, i32 from, i32 to, u8 value) {
    if from >= to { return }
    libc.memset((row as anyptr as int + from as int) as anyptr, value as i32, (to - from) as u64)
}

// `y_up` writes row `iy` from the bottom (zeno Origin::BottomLeft), so the
// mask's first row is the top one.
fn zeno_raster_t.finish(*self, int fill, int w, int h, int stride, ptr<u8> mask, bool y_up) {
    if self.cells.len() == 0 { return }
    var words = (w + 64) / 64
    var cells = &self.cells[0] as anyptr as int
    var rows = &self.indices[0] as anyptr as int
    var sums = &self.sums[0] as anyptr as int
    var seen = &self.seen[0] as anyptr as int
    var iy = 0
    for iy < h {
        var index = *((rows + iy * 4) as anyptr as ptr<i32>)
        var at = iy
        if y_up { at = h - 1 - iy }
        iy += 1
        if index == -1 { continue }
        var row = (mask as anyptr as int + at * stride) as anyptr as ptr<u8>
        for index != -1 {
            var cell = (cells + index as int * 16) as anyptr as ptr<zeno_cell_t>
            var column = (cell.x + 1) as int
            var sum = (sums + column * 8) as anyptr as ptr<[i32; 2]>
            sum[0] += cell.cover
            sum[1] += cell.area
            var bits = (seen + (column >> 6) * 8) as anyptr as ptr<u64>
            *bits = *bits | ((1 as u64) << ((column & 63) as u64))
            index = cell.next
        }
        var x = 0 as i32
        var cover = 0 as i32
        var word = 0
        for word < words {
            var from = (seen + word * 8) as anyptr as ptr<u64>
            var bits = *from
            *from = 0
            for bits != 0 {
                var column = word * 64 + surface_ctz(bits)
                bits = bits & (bits - 1)
                var cell_x = column as i32 - 1
                if cover != 0 && x < cell_x { zeno_run(row, x, cell_x, zeno_coverage(fill, cover)) }
                var sum = (sums + column * 8) as anyptr as ptr<[i32; 2]>
                cover += sum[0] * (256 as i32) * 2
                var area = cover - sum[1]
                sum[0] = 0
                sum[1] = 0
                if area != 0 && cell_x >= 0 { zeno_byte_set(row, cell_x as int, zeno_coverage(fill, area)) }
                x = cell_x + 1
            }
            word += 1
        }
        if cover != 0 { zeno_run(row, x, w as i32, zeno_coverage(fill, cover)) }
    }
}

fn zeno_point_x(f32 x, f32 y, f32 scale, f32 tx, f32 ty, ptr<i32> out_x, ptr<i32> out_y):void {
    *out_x = ((x * scale + tx) * (256.0 as f32)) as i32
    *out_y = ((y * scale + ty) * (256.0 as f32)) as i32
}

fn zeno_raster_t.trace_path(*self, ptr<path_t> path, f32 scale, f32 tx, f32 ty) {
    if path.verbs.len() == 0 { return }
    var points = null as anyptr as ptr<vpoint_t>
    if path.points.len() > 0 { points = &path.points[0] }
    self.trace(&path.verbs[0], path.verbs.len(), points, path.points.len(), scale, tx, ty)
}

// Takes the outline of a path in: its cells, still to be put in order by `finish` or `draw`.
fn zeno_raster_t.trace(*self, ptr<u8> verbs, int verb_count, ptr<vpoint_t> points, int point_count, f32 scale, f32 tx, f32 ty) {
    var pi = 0
    var ox = 0 as i32
    var oy = 0 as i32
    var vx = 0 as i32
    var vy = 0 as i32
    var i = 0
    for i < verb_count {
        var v = vector_verb_at(verbs, i)
        if v == PATH_VERB_MOVE_TO {
            if pi < point_count {
                var p = vector_point_at(points, pi)
                zeno_point_x(p.x, p.y, scale, tx, ty, &vx, &vy)
                pi += 1
                if !self.closed { self.line_to_fixed(self.start_x, self.start_y) }
                self.move_to_fixed(vx, vy)
                self.closed = false
                self.start_x = vx
                self.start_y = vy
            }
        } else if v == PATH_VERB_LINE_TO {
            if pi < point_count {
                var p2 = vector_point_at(points, pi)
                zeno_point_x(p2.x, p2.y, scale, tx, ty, &vx, &vy)
                pi += 1
                self.line_to_fixed(vx, vy)
                self.closed = false
            }
        } else if v == PATH_VERB_QUAD_TO {
            if pi + 1 < point_count {
                var c = vector_point_at(points, pi)
                var e = vector_point_at(points, pi + 1)
                zeno_point_x(c.x, c.y, scale, tx, ty, &ox, &oy)
                zeno_point_x(e.x, e.y, scale, tx, ty, &vx, &vy)
                pi += 2
                self.quad_to_fixed(ox, oy, vx, vy)
                self.closed = false
            }
        } else if v == PATH_VERB_CURVE_TO {
            if pi + 2 < point_count {
                var c1 = vector_point_at(points, pi)
                var c2 = vector_point_at(points, pi + 1)
                var e2 = vector_point_at(points, pi + 2)
                var c1x = 0 as i32
                var c1y = 0 as i32
                var c2x = 0 as i32
                var c2y = 0 as i32
                zeno_point_x(c1.x, c1.y, scale, tx, ty, &c1x, &c1y)
                zeno_point_x(c2.x, c2.y, scale, tx, ty, &c2x, &c2y)
                zeno_point_x(e2.x, e2.y, scale, tx, ty, &vx, &vy)
                pi += 3
                self.curve_to_fixed(c1x, c1y, c2x, c2y, vx, vy)
                self.closed = false
            }
        } else if v == PATH_VERB_CLOSE {
            self.line_to_fixed(self.start_x, self.start_y)
            self.closed = true
        }
        i += 1
    }
    if !self.closed { self.line_to_fixed(self.start_x, self.start_y) }
    if !self.invalid { self.storage_set(self.x, self.y, self.area, self.cover) }
}

// Rasterizes path_t into an 8-bit coverage mask (w x h, row major) using the
// zeno fill algorithm. Path coordinates are logical; physical point =
// point*scale + (tx, ty) relative to the mask origin (CPUI passes
// shift - area origin as the Mask offset). fill is ZENO_FILL_NON_ZERO or
// ZENO_FILL_EVEN_ODD. Mirrors zeno::Mask::render_into with Origin::TopLeft.
pub fn zeno_fill_path_mask(path_t path, f32 scale, f32 tx, f32 ty, int w, int h, int fill, ptr<u8> mask) {
    zeno_fill_path_mask_origin(path, scale, tx, ty, w, h, fill, mask, false)
}

// As zeno_fill_path_mask with Origin::BottomLeft: the path is y up from the
// mask's bottom edge and rows are written top first, as glyph masks are.
pub fn zeno_fill_path_mask_up(path_t path, int w, int h, int fill, ptr<u8> mask) {
    zeno_fill_path_mask_origin(path, 1.0 as f32, 0.0 as f32, 0.0 as f32, w, h, fill, mask, true)
}

fn zeno_fill_path_mask_origin(path_t path, f32 scale, f32 tx, f32 ty, int w, int h, int fill, ptr<u8> mask, bool y_up) {
    if w <= 0 || h <= 0 { return }
    var r = zeno_raster_scratch_new()
    zeno_fill_path_mask_with(&r, path, scale, tx, ty, w, h, fill, mask, y_up)
    r.free()
}

// zeno_fill_path_mask(_up) with the rasterizer `r` (zeno::Mask::with_scratch): its buffers are
// reused, so a mask rasterized again allocates nothing once they are large enough.
pub fn zeno_fill_path_mask_with(ptr<zeno_raster_t> r, path_t path, f32 scale, f32 tx, f32 ty, int w, int h, int fill, ptr<u8> mask, bool y_up) {
    zeno_fill_path_mask_rows(r, path, scale, tx, ty, w, h, w, fill, mask, y_up)
}

// zeno_fill_path_mask_with into rows `stride` bytes apart (Mask::render_into with a pitch).
pub fn zeno_fill_path_mask_rows(ptr<zeno_raster_t> r, path_t path, f32 scale, f32 tx, f32 ty, int w, int h, int stride, int fill, ptr<u8> mask, bool y_up) {
    if w <= 0 || h <= 0 { return }
    r.reset(w, 0, h)
    r.trace_path(&path, scale, tx, ty)
    r.finish(fill, w, h, stride, mask, y_up)
}
