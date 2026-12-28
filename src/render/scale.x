mod render

import libc
import allocator as ac
import reflect.{vec_t}

// cpui-render/src/scale.rs: along a shrinking axis each pixel is the area-weighted average of the source pixels it
// covers; along a growing axis pixels are bilinearly interpolated between neighboring source centers. Colors are
// weighted by alpha so transparent pixels do not darken edges.
//
// The sums are those of scale.rs, each float of them. A frame that shows many images at a new size queues them
// (scale_later) and has them done by all threads at once (scale_finish).

pub type scale_premul_t = struct {
    f32 r
    f32 g
    f32 b
    f32 a
}

// Which of `source` pixels along one axis make up each of `target` pixels, and how much each weighs.
type scale_axis_t = struct {
    int source
    int target
    // For each target pixel its first source pixel, how many come after that one, and the weights, a float's bits
    // each; `at` is where that starts.
    vec<u32> spans
    vec<int> at
}

type scale_job_t = struct {
    // The first pixel of the area, and the bytes from one row to the next.
    anyptr rgba
    int stride
    // Of g_scale.axes.
    int columns
    int rows
    anyptr out
    // What one target row costs, about in pixels.
    int cost
}

// Threads take turns with this many parts of the queue.
const SCALE_PARTS = 8
const SCALE_PART_COST = 8192
// Less than this is done before a thread is awake: about 16 microseconds of an M4, where waking them takes 10.
const SCALE_SHARED_COST = 98304
const SCALE_AXES_MAX = 16
// Larger buffers go once the queue is done.
const SCALE_ROOM_KEPT = 65536

type scale_queue_t = struct {
    bool ready
    vec<scale_axis_t> axes
    vec<scale_job_t> jobs
    int cost
    // Three rows of floats for each part.
    vec<f32> room
    int room_part
    int parts
}

scale_queue_t g_scale = scale_queue_t{}

fn scale_f64_min(f64 a, f64 b):f64 { if a < b { return a }; return b }
fn scale_f64_max(f64 a, f64 b):f64 { if a > b { return a }; return b }

fn scale_bits(f32 v):u32 { return *(&v as anyptr as ptr<u32>) }

fn scale_axis_fill(ptr<scale_axis_t> axis) {
    var source = axis.source as u32
    var target = axis.target as u32
    var spans = &axis.spans
    f64 step = (source as f64) / (target as f64)
    u32 at = 0
    for at < target {
        axis.at.push(spans.len())
        if source <= 1 || source == target {
            var offset = at
            if source <= 1 { offset = 0 }
            spans.push(offset)
            spans.push(0)
            spans.push(scale_bits(1.0))
            at += 1
            continue
        }
        if step < 1.0 {
            // Bilinear interpolation between the two nearest source pixel centers.
            var pos = ((at as f64) + 0.5) * step - 0.5
            if pos < 0.0 { pos = 0.0 }
            if pos > ((source - 1) as f64) { pos = (source - 1) as f64 }
            u32 first = pos as int as u32
            f32 frac = (pos - (first as f64)) as f32
            spans.push(first)
            if frac == 0.0 || first + 1 >= source {
                spans.push(0)
                spans.push(scale_bits(1.0))
            } else {
                spans.push(1)
                spans.push(scale_bits((1.0 as f32) - frac))
                spans.push(scale_bits(frac))
            }
            at += 1
            continue
        }
        var left = (at as f64) * step
        var right = ((at + 1) as f64) * step
        u32 first = left as int as u32
        u32 last = libc.ceil(right) as u32
        if last > source { last = source }
        spans.push(first)
        spans.push(last - first - 1)
        u32 pixel = first
        for pixel < last {
            var covered = scale_f64_min(right, (pixel + 1) as f64) - scale_f64_max(left, pixel as f64)
            spans.push(scale_bits((covered / step) as f32))
            pixel += 1
        }
        at += 1
    }
}

// The axis of these sizes, which most images of a frame share.
fn scale_axis_of(int source, int target):int {
    var axes = &g_scale.axes
    var i = 0
    for i < axes.len() {
        if (*axes)[i].source == source && (*axes)[i].target == target { return i }
        i += 1
    }
    var axis = scale_axis_t{source: source, target: target, spans: vec<u32>.alloc(&ac.heap, 0 as u32, 0), at: vec<int>.alloc(&ac.heap, 0, 0)}
    scale_axis_fill(&axis)
    axes.push(axis)
    return i
}

// Makes room for two more axes; those of queued images stay.
fn scale_axes_room() {
    if g_scale.axes.len() + 2 <= SCALE_AXES_MAX { return }
    scale_finish()
    var i = 0
    for i < g_scale.axes.len() {
        g_scale.axes[i].spans.deinit()
        g_scale.axes[i].at.deinit()
        i += 1
    }
    (&g_scale.axes as anyptr as ptr<vec_t>).length = 0
}

// Scales as scale_rgba, by the time of the next scale_finish: until then the source has to stay, and what is returned
// is not to be read.
pub fn scale_later(anyptr rgba, u32 stride, int x, int y, int width, int height, int out_w, int out_h):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0, out_w * out_h * 4)
    if out_w <= 0 || out_h <= 0 { return out }
    if !g_scale.ready {
        g_scale.axes = vec<scale_axis_t>.alloc(&ac.heap, scale_axis_t{}, 0)
        g_scale.jobs = vec<scale_job_t>.alloc(&ac.heap, scale_job_t{}, 0)
        g_scale.room = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        g_scale.ready = true
    }
    scale_axes_room()
    var job = scale_job_t{
        rgba: (rgba as int + (y * (stride as int) + x) * 4) as anyptr,
        stride: (stride as int) * 4,
        columns: scale_axis_of(width, out_w),
        rows: scale_axis_of(height, out_h),
        out: &out[0] as anyptr,
        cost: out_w * 2 + (width + out_w) * (height / out_h + 1),
    }
    g_scale.jobs.push(job)
    g_scale.cost += job.cost * out_h
    return out
}

fn scale_rows(ptr<scale_job_t> job, int from, int to, anyptr pixels, anyptr row, anyptr sum) {
    var columns = &g_scale.axes[job.columns]
    var rows = &g_scale.axes[job.rows]
    var width = columns.source
    var out_w = columns.target
    var spans = &columns.spans[0] as anyptr
    var held = -1
    var target = from
    for target < to {
        var at = rows.at[target]
        var first = rows.spans[at] as int
        var more = rows.spans[at + 1] as int
        var j = 0
        for j <= more {
            // The sums of a source row are kept: the next target row may start with it.
            if held != first + j {
                held = first + j
                scale_premultiply(pixels, (job.rgba as int + held * job.stride) as anyptr, width)
                scale_columns(row, pixels, spans, out_w)
            }
            scale_add(sum, row, rows.spans[at + 2 + j], out_w, j)
            j += 1
        }
        scale_store((job.out as int + target * out_w * 4) as anyptr, sum, out_w)
        target += 1
    }
}

// Does the rows that start in part `index` of the cost of the whole queue.
fn scale_part(anyptr ctx, int index) {
    var q = &g_scale
    var from = q.cost * index / q.parts
    var to = q.cost * (index + 1) / q.parts
    var room = (&q.room[0] as anyptr as int + index * q.room_part * 4) as anyptr
    var before = 0
    var i = 0
    for i < q.jobs.len() && before < to {
        var job = &q.jobs[i]
        var width = q.axes[job.columns].source
        var out_w = q.axes[job.columns].target
        var n = q.axes[job.rows].target
        var first = 0
        if from > before { first = (from - before + job.cost - 1) / job.cost }
        var last = (to - before + job.cost - 1) / job.cost
        if last > n { last = n }
        if first < last {
            var row = (room as int + width * 16) as anyptr
            scale_rows(job, first, last, room, row, (row as int + out_w * 16) as anyptr)
        }
        before += job.cost * n
        i += 1
    }
}

// Scales what scale_later queued.
pub fn scale_finish() {
    var q = &g_scale
    if !q.ready || q.jobs.len() == 0 { return }
    q.room_part = 0
    var i = 0
    for i < q.jobs.len() {
        var columns = &q.axes[q.jobs[i].columns]
        var need = (columns.source + columns.target * 2) * 4
        if need > q.room_part { q.room_part = need }
        i += 1
    }
    // Parts do not share a cache line.
    q.room_part = (q.room_part + 31) / 16 * 16
    q.parts = q.cost / SCALE_PART_COST
    if q.cost < SCALE_SHARED_COST { q.parts = 1 }
    if q.parts > SCALE_PARTS { q.parts = SCALE_PARTS }
    if q.room.len() < q.room_part * q.parts {
        q.room.deinit()
        q.room = vec<f32>.alloc(&ac.heap, 0.0 as f32, q.room_part * q.parts)
    }
    var job = parallel_job_t{run: scale_part as parallel_job_fn_t, ctx: null}
    parallel_run(q.parts, &job)
    (&q.jobs as anyptr as ptr<vec_t>).length = 0
    q.cost = 0
    if q.room.len() > SCALE_ROOM_KEPT {
        q.room.deinit()
        q.room = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    }
}

// Scales the width x height pixels at (x,y) of straight RGBA (stride pixels wide) to size (out_w,out_h).
pub fn scale_rgba(anyptr rgba, u32 stride, int x, int y, int width, int height, int out_w, int out_h):vec<u8> {
    var out = scale_later(rgba, stride, x, y, width, height, out_w, out_h)
    scale_finish()
    return out
}
