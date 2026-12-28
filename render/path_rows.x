mod render

import libc

// Paths drawn straight from the cells of the rasterizer. Rust writes a mask of the path's bounds and blends all of it;
// most of a large path is the same from pixel to pixel, all covered or not at all, and is filled here in runs, as the
// scanline renderers of FreeType, AGG and Skia do. Only where the coverage changes does a row go through a mask, of its
// own length. Large ones are cut into bands of rows, which threads trace and draw side by side.

// The shortest run of one coverage that is filled as such.
const PATH_ROWS_RUN = 16
// What a pixel of the bounds takes, in a thousandth of a nanosecond, and a band is to have at least.
const PATH_ROWS_PIXEL = 500
const PATH_ROWS_SHARE = 65536
const PATH_ROWS_BANDS = 8

type path_rows_t = struct {
    ptr<canvas_t> canvas
    ptr<path_t> path
    int fill
    f32 tx
    f32 ty
    u32 color
    irect_t area
    int per
    ptr<vector_scratch_t> vs
}

// Fills `path`, in pixels and moved by (tx, ty) from the corner of `area`, with `color` in `area`, all of which can be
// drawn to.
fn path_rows_draw(ptr<canvas_t> canvas, path_t path, int fill, f32 tx, f32 ty, u32 color, irect_t area, ptr<vector_scratch_t> vs) {
    if (color >> 24) == 0 { return }
    var rows = area.height()
    var pixels = area.pixels()
    var hands = canvas.hands(pixels * PATH_ROWS_PIXEL / 1000)
    var bands = pixels / PATH_ROWS_SHARE
    if bands > PATH_ROWS_BANDS { bands = PATH_ROWS_BANDS }
    if bands < 1 || hands <= 1 { bands = 1 }
    for vs.lanes.len() < bands {
        vs.lanes.push(zeno_raster_scratch_new())
    }
    var job = path_rows_t{canvas: canvas, path: &path, fill: fill, tx: tx, ty: ty, color: color, area: area, per: (rows + bands - 1) / bands, vs: vs}
    if bands == 1 {
        path_rows_band(&job as anyptr, 0)
        return
    }
    var shared = parallel_job_t{run: path_rows_band as parallel_job_fn_t, ctx: &job as anyptr}
    parallel_run(bands, &shared)
}

fn path_rows_band(anyptr ctx, int index):void {
    var job = ctx as ptr<path_rows_t>
    var from = index * job.per
    var to = from + job.per
    if to > job.area.height() { to = job.area.height() }
    if from >= to { return }
    var raster = &job.vs.lanes[index]
    raster.reset(job.area.width(), from, to)
    raster.trace_path(job.path, 1.0 as f32, job.tx, job.ty)
    raster.draw(job.canvas, job.area, job.fill, job.color)
}

// What a row of pixels still has to get: `coverage` of the columns from..to.
type path_line_t = struct {
    int px
    int coverage
    int from
    int to
    u32 color
    int keep_alpha
}

fn path_line_t.flush(*self) {
    if self.to > self.from {
        mix_coverage((self.px + self.from * 4) as anyptr, (self.coverage + self.from) as anyptr, self.to - self.from, self.color, self.keep_alpha)
    }
    self.from = self.to
}

// The columns self.to..end are all covered by `value`.
fn path_line_t.run(*self, int end, u8 value) {
    var len = end - self.to
    if len < PATH_ROWS_RUN {
        if len > 0 { libc.memset((self.coverage + self.to) as anyptr, value as i32, len as u64) }
        self.to = end
        return
    }
    self.flush()
    var at = (self.px + self.to * 4) as anyptr
    // blend_pixel
    var sa = div255((self.color >> 24) * (value as u32))
    if value == 0 {
    } else if sa >= 255 {
        fill_u32(at, len, self.color | 0xff000000)
    } else {
        mix_span(at, len, self.color, sa, self.keep_alpha)
    }
    self.to = end
    self.from = end
}

// Draws the rows that were traced, of a path with the bounds `rect`: `finish` (zeno_raster.x) with pixels in place of a
// mask.
fn zeno_raster_t.draw(*self, ptr<canvas_t> canvas, irect_t rect, int fill, u32 color) {
    var w = rect.width()
    var words = (w + 64) / 64
    for self.line.len() < w {
        self.line.push(0 as u8)
    }
    var line = path_line_t{coverage: &self.line[0] as anyptr as int, color: color}
    if canvas.alpha { line.keep_alpha = 1 }
    var sums = &self.sums[0] as anyptr as int
    var seen = &self.seen[0] as anyptr as int
    var iy = 0
    for iy < self.height as int {
        var index = self.indices[iy]
        var y = rect.y0 + self.min_y + (iy as i32)
        iy += 1
        if index == -1 { continue }
        for index != -1 {
            var cell = &self.cells[index as int]
            var column = (cell.x + 1) as int
            var sum = (sums + column * 8) as anyptr as ptr<path_sum_t>
            sum.cover += cell.cover
            sum.area += cell.area
            var bit = (seen + (column >> 6) * 8) as anyptr as ptr<u64>
            *bit = *bit | ((1 as u64) << ((column & 63) as u64))
            index = cell.next
        }
        line.px = canvas.span(y, rect.x0, rect.x1) as anyptr as int
        line.from = 0
        line.to = 0
        var cover = 0 as i32
        var word = 0
        for word < words {
            var at = (seen + word * 8) as anyptr as ptr<u64>
            var bits = *at
            *at = 0
            for bits != 0 {
                var column = word * 64 + surface_ctz(bits)
                bits = bits & (bits - 1)
                var x = column - 1
                if x > line.to { line.run(x, zeno_coverage(fill, cover)) }
                var sum = (sums + column * 8) as anyptr as ptr<path_sum_t>
                cover += sum.cover * (256 as i32) * 2
                var area = cover - sum.area
                sum.cover = 0
                sum.area = 0
                if x >= 0 {
                    zeno_byte_set(line.coverage as anyptr as ptr<u8>, x, zeno_coverage(fill, area))
                    line.to = x + 1
                }
            }
            word += 1
        }
        if cover != 0 { line.run(w, zeno_coverage(fill, cover)) }
        line.flush()
    }
}

// Two of zeno_raster_t.sums.
type path_sum_t = struct {
    i32 cover
    i32 area
}
