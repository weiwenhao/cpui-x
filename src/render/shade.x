mod render

// Port of cpui-render/src/draw/canvas/shade.rs: filling with a gradient.
// `Shade`'s Rust slice of 256 `Fine` entries is the existing gradient_ramp_t;
// the gradient layout and dither helpers live in render/gradient.x.

// A gradient's colors and where they fall.
pub type shade_t = struct {
    ptr<gradient_ramp_t> ramp
    // Laid out without `shift`, so that the colors move by whole pixels with it.
    gradient_layout_t layout
    // The whole physical pixels drawing is moved by.
    i32 shift_x
    i32 shift_y
    // The pixel the dither pattern starts at: the gradient box's top left.
    i32 origin_x
    i32 origin_y
}

pub fn shade_new(ptr<gradient_ramp_t> ramp, gradient_layout_t layout,
        i32 shift_x, i32 shift_y, i32 origin_x, i32 origin_y):shade_t {
    return shade_t{ramp: ramp, layout: layout, shift_x: shift_x, shift_y: shift_y,
        origin_x: origin_x, origin_y: origin_y}
}

pub fn shade_t.at(self, i32 x, i32 y):u32 {
    f32 px = ((x - self.shift_x) as f32) + 0.5
    f32 py = ((y - self.shift_y) as f32) + 0.5
    var idx = gradient_layout_index(self.layout, px, py)
    return gradient_dither_ptr(self.ramp, idx, x - self.origin_x, y - self.origin_y)
}

// Rows go to more threads from this many pixels each on.
const SHADE_BAND_PIXELS = 16384
// Pixels worked on at once where the colors are blended.
const SHADE_RUN = 256

type shade_job_t = struct {
    canvas_t canvas
    ptr<shade_t> shade
    irect_t area
    // The visible part, and the rows of a band.
    irect_t v
    i32 per
    // shade_coverage: a byte for each pixel of `area`.
    anyptr data
    // shade_rect: the radii, clamped.
    bool is_round
    [f32; 4] radii
    covered_t inside
    // The masks of the corners, from the top left, clockwise; without them the pixels are worked out one by one.
    bool masked
    [anyptr; 4] masks
}

// The colors of `count` pixels from (x,y) on, as shade_t.at gives them.
fn shade_t.colors(*self, ptr<u32> out, i32 x, i32 y, int count) {
    var row = gradient_row_t{x: x - self.shift_x}
    var l = &self.layout
    var py = ((y - self.shift_y) as f32) + 0.5
    var radial = 0
    if l.kind == LAYOUT_LINEAR {
        row.a = l.dx
        row.b = py * l.dy
        row.c = l.t0
    } else {
        radial = 1
        var v = (py - l.cy) * l.ky
        row.a = l.cx
        row.b = l.kx
        row.c = v * v
    }
    var i = 0
    for i < 16 {
        row.steps[i] = gradient_dither_step(x + ((i >> 2) as i32) - self.origin_x, y - self.origin_y) as u16
        i += 1
    }
    i = gradient_row4(out as anyptr, count, &row, &self.ramp.shown[0] as anyptr, radial)
    for i < count {
        *canvas_px_ptr(out, i) = self.at(x + (i as i32), y)
        i += 1
    }
}

// Draws the pixels x0..x1 of row y, at `coverage` if there is one.
fn shade_job_t.run(*self, i32 y, i32 x0, i32 x1, anyptr coverage) {
    if x0 >= x1 { return }
    if coverage == null && self.shade.ramp.opaque {
        self.shade.colors(self.canvas.span(y, x0, x1), x0, y, (x1 - x0) as int)
        return
    }
    var flags = BLEND_BY_ALPHA
    if !self.canvas.alpha { flags = flags | BLEND_OPAQUE }
    [u32; 256] colors = [0; 256]
    var x = x0
    for x < x1 {
        var end = min_i32(x1, x + (SHADE_RUN as i32))
        var count = (end - x) as int
        var at = coverage
        if at != null { at = (at as int + (x - x0) as int) as anyptr }
        self.shade.colors(&colors[0], x, y, count)
        var row = self.canvas.span(y, x, end)
        blend_row(row, row, &colors[0] as anyptr, at, count, flags)
        x = end
    }
}

// Draws the pixels x0..x1 of row y, which are of the columns of `corner`.
fn shade_job_t.corner(*self, i32 y, i32 x0, i32 x1, int corner) {
    if x0 >= x1 { return }
    [u8; 256] coverage = [0; 256]
    var data = &coverage[0] as anyptr
    if self.masked {
        // Those columns are within the mask, and at most CORNER_MASK_MAX.
        corner_mask_read(self.masks[corner] as ptr<corner_mask_t>, self.area, corner, y, x0, (x1 - x0) as int, data)
        self.run(y, x0, x1, data)
        return
    }
    var side = rounded_side_of(self.area, self.radii[corner], y)
    var x = x0
    for x < x1 {
        var end = min_i32(x1, x + (SHADE_RUN as i32))
        var i = 0
        for x + (i as i32) < end {
            coverage[i] = rounded_coverage_at(&side as anyptr, x + (i as i32)) as u8
            i += 1
        }
        self.run(y, x, end, data)
        x = end
    }
}

fn shade_job_t.rect_row(*self, i32 y) {
    var v = self.v
    if !self.is_round {
        self.run(y, v.x0, v.x1, null)
        return
    }
    var whole = self.inside.span(y)
    var top = (y as f32) + 0.5 < ((self.area.y0 + self.area.y1) as f32) / 2.0
    var split = clamp_i32(rounded_split(((self.area.x0 + self.area.x1) as f32) / 2.0), v.x0, v.x1)
    var a = clamp_i32(whole.a, v.x0, v.x1)
    var b = clamp_i32(whole.b, v.x0, v.x1)
    if a >= b {
        a = split
        b = split
    }
    var left = 0
    var right = 1
    if !top {
        left = 3
        right = 2
    }
    // Away from the corners, every pixel is covered whole.
    self.corner(y, v.x0, min_i32(a, split), left)
    self.corner(y, split, a, right)
    self.run(y, a, b, null)
    self.corner(y, b, split, left)
    self.corner(y, max_i32(b, split), v.x1, right)
}

fn shade_job_t.mask_row(*self, i32 y) {
    var v = self.v
    var at = ((y - self.area.y0) as int) * self.area.width() + (v.x0 - self.area.x0) as int
    self.run(y, v.x0, v.x1, (self.data as int + at) as anyptr)
}

fn shade_band(anyptr ctx, int index) {
    var job = ctx as ptr<shade_job_t>
    var y = job.v.y0 + (index as i32) * job.per
    var end = min_i32(job.v.y1, y + job.per)
    for y < end {
        if job.data != null {
            job.mask_row(y)
        } else {
            job.rect_row(y)
        }
        y += 1
    }
}

fn shade_job_t.draw(*self) {
    var rows = self.v.height()
    var bands = rows * self.v.width() / SHADE_BAND_PIXELS
    if bands > 8 { bands = 8 }
    if bands > rows { bands = rows }
    // Three quarters of a nanosecond each.
    if bands < 1 || self.canvas.hands(rows * self.v.width() * 3 / 4) <= 1 { bands = 1 }
    self.per = ((rows + bands - 1) / bands) as i32
    var job = parallel_job_t{run: shade_band as parallel_job_fn_t, ctx: self as anyptr}
    parallel_run(bands, &job)
}

// Fills `area`, rounded by `radii` (from the top left, clockwise), with
// `shade`.
pub fn canvas_t.shade_rect(*self, irect_t area, ptr<f32> radii, shade_t shade, irect_t clip) {
    var v = self.visible(area, clip)
    if v.is_empty() { return }
    var limit = area.max_radius()
    var job = shade_job_t{canvas: *self, shade: &shade, area: area, v: v, data: null, masks: [null, null, null, null]}
    var i = 0
    for i < 4 {
        var r = clamp_f32(canvas_f32_at(radii, i), 0.0, limit)
        job.radii[i] = r
        if r > 0.5 { job.is_round = true }
        i += 1
    }
    if job.is_round {
        var rs = &job.radii[0] as anyptr as ptr<f32>
        job.inside = covered_new(area, rs)
        job.masked = corner_masks_fit(area, rs)
        if job.masked { corner_masks_begin() }
        i = 0
        for job.masked && i < 4 {
            if job.radii[i] > 0.0 { job.masks[i] = corner_mask_of(job.radii[i]) as anyptr }
            i += 1
        }
    }
    job.draw()
}

// Draws an 8-bit coverage mask the size of `area` with `shade`.
pub fn canvas_t.shade_coverage(*self, irect_t area, anyptr data, shade_t shade, irect_t clip) {
    var v = self.visible(area, clip)
    if v.is_empty() { return }
    var job = shade_job_t{canvas: *self, shade: &shade, area: area, v: v, data: data}
    job.draw()
}
