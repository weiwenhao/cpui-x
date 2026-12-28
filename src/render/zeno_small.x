mod render

import allocator as ac
import libc

// Masks of glyphs: a few hundred pixels with an edge in nearly every row. What zeno_raster.x keeps as a list of cells for
// each row, to be put in order, is added up right in a grid of the columns and rows here, and the grid is gone over 16
// columns at a time. The numbers added are the same, and so are the masks.

// Columns and rows of the largest grid, of 8 bytes each: a character 40 pixels wide and high.
const ZENO_SMALL = 2048

// zeno_fill_path_mask_with of a path that winds, with the rows from the bottom up, and none of its points outside the
// mask: one that is is taken to its edge.
fn zeno_raster_t.fill_inside(*self, ptr<path_t> path, f32 tx, f32 ty, int w, int h, ptr<u8> mask):void {
    // One more of each for what lies on the right edge and the upper one.
    var columns = (w + 16) / 16 * 16
    if columns * (h + 1) > ZENO_SMALL {
        zeno_fill_path_mask_rows(self, *path, 1.0 as f32, tx, ty, w, h, w, ZENO_FILL_NON_ZERO, mask, true)
        return
    }
    self.reset(0, 0, 0)
    self.xmax = w as i32
    self.ymax = h as i32
    if self.sums.len() < ZENO_SMALL * 2 {
        self.sums.deinit()
        self.sums = vec<i32>.alloc(&ac.heap, 0 as i32, ZENO_SMALL * 2)
    }
    for self.line.len() < columns {
        self.line.push(0 as u8)
    }
    self.grid = &self.sums[0] as anyptr as int
    self.grid_row = columns * @sizeof(path_sum_t)
    self.trace_path(path, 1.0 as f32, tx, ty)
    var out = mask as anyptr as int
    var end = out + w * h
    var iy = h - 1
    for iy >= 0 {
        var row = (self.grid + iy * self.grid_row) as anyptr
        if out + columns <= end {
            // The next row goes over what is written past the end of this one.
            path_word(row, out as anyptr, 0, columns / 16)
        } else {
            path_word(row, &self.line[0] as anyptr, 0, columns / 16)
            libc.memcpy(out as anyptr, &self.line[0] as anyptr, w as u64)
        }
        out += w
        iy -= 1
    }
    self.grid = 0
}

fn zeno_raster_t.grid_move(*self, i32 x, i32 y):void {
    self.px = clamp_i32(x, 0, self.xmax * (256 as i32))
    self.py = clamp_i32(y, 0, self.ymax * (256 as i32))
}

fn zeno_raster_t.grid_line(*self, i32 to_x, i32 to_y):void {
    var x = self.px
    var y = self.py
    self.grid_move(to_x, to_y)
    if self.py != y { grid_line(self.grid, self.grid_row, x, y, self.px, self.py) }
}

fn grid_add(int at, i32 cover, i32 area):void {
    var sum = at as anyptr as ptr<path_sum_t>
    sum.cover += cover
    sum.area += area
}

// line_to_fixed and cross, from (x1, y1) to (x2, y2), which lie in the grid.
fn grid_line(int grid, int row, i32 x1, i32 y1, i32 x2, i32 y2):void {
    var ex = x1 >> 8
    var ey = y1 >> 8
    var ex2 = x2 >> 8
    var ey2 = y2 >> 8
    var fx1 = x1 & (255 as i32)
    var fy1 = y1 & (255 as i32)
    var at = grid + (ey as int) * row + (ex as int) * @sizeof(path_sum_t)
    var dx = x2 - x1
    var dy = y2 - y1
    if ex == ex2 && ey == ey2 {
    } else if dx == 0 {
        for ey != ey2 {
            var step = 0 - fy1
            var next = 0 - row
            var enter = 256 as i32
            var down = -1 as i32
            if dy > 0 {
                step = (256 as i32) - fy1
                next = row
                enter = 0
                down = 1
            }
            grid_add(at, step, step * fx1 * 2)
            fy1 = enter
            at += next
            ey += down
        }
    } else {
        var prod = dx * fy1 - dy * fx1
        var dx_r = 0 as i32
        if ex != ex2 { dx_r = 0x00FFFFFF / dx }
        var dy_r = 0 as i32
        if ey != ey2 { dy_r = 0x00FFFFFF / dy }
        var dx256 = dx * (256 as i32)
        var dy256 = dy * (256 as i32)
        for ex != ex2 || ey != ey2 {
            if prod <= 0 && prod - dx256 > 0 {
                var fy2 = zeno_udiv(-prod, -dx_r)
                prod -= dy256
                grid_add(at, fy2 - fy1, (fy2 - fy1) * fx1)
                fx1 = 256
                fy1 = fy2
                ex -= 1
                at -= @sizeof(path_sum_t)
            } else if prod - dx256 <= 0 && prod - dx256 + dy256 > 0 {
                prod -= dx256
                var fx2 = zeno_udiv(-prod, dy_r)
                var step = (256 as i32) - fy1
                grid_add(at, step, step * (fx1 + fx2))
                fx1 = fx2
                fy1 = 0
                ey += 1
                at += row
            } else if prod - dx256 + dy256 <= 0 && prod + dy256 >= 0 {
                prod += dy256
                var fy2 = zeno_udiv(prod, dx_r)
                grid_add(at, fy2 - fy1, (fy2 - fy1) * (fx1 + (256 as i32)))
                fx1 = 0
                fy1 = fy2
                ex += 1
                at += @sizeof(path_sum_t)
            } else {
                var fx2 = zeno_udiv(prod, -dy_r)
                prod += dx256
                grid_add(at, 0 - fy1, (0 - fy1) * (fx1 + fx2))
                fx1 = fx2
                fy1 = 256
                ey -= 1
                at -= row
            }
        }
    }
    var fx_end = x2 & (255 as i32)
    var fy_end = y2 & (255 as i32)
    grid_add(at, fy_end - fy1, (fy_end - fy1) * (fx1 + fx_end))
}
