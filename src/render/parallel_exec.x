mod render

import allocator as ac
import libc

// Persistent single-job helper pool in the shape of CPUI parallel.rs: the caller plus up to 3
// lazily created helpers. A job is `count` indices; the caller and every helper that joins claim
// the next unclaimed index until none is left (pool.next), so whoever is free does the work. A
// helper joins under the lock (g_pp_active) while the job is posted; the submitter withdraws the
// job once it has claimed everything and waits only for helpers that joined.

const PARALLEL_POOL_HELPERS_MAX = 3
// Looks a thread takes for what it waits for before it goes to sleep: about 100 microseconds.
const PARALLEL_SPINS = 2400
// A helper looks for its next job for about 30 microseconds, which is what waking it takes, in so many parts of so many
// looks, and stops as soon as none is to come in this frame: threads that look on take the processor from others.
const PARALLEL_ROUNDS = 6
const PARALLEL_LOOKS = 120
// Fewer pixels than this are filled or moved by one thread when frames are calm (parallel_calm).
const PARALLEL_CALM_PIXELS = 8388608

int g_pp_state = 0          // 0 uninit, 1 ready, 2 unavailable
anyptr g_pp_sync = null
int g_pp_helpers = 0
[int; 3] g_pp_worker_ids = [0, 1, 2]
[u64; 3] g_pp_handles = [0, 0, 0]
int g_pp_serial = 0
int g_pp_active = 0
int g_pp_count = 0
int g_pp_per = 0
anyptr g_pp_px = null
int g_pp_stride = 0
i32 g_pp_x0 = 0
i32 g_pp_x1 = 0
i32 g_pp_y0 = 0
i32 g_pp_y1 = 0
u32 g_pp_color = 0
anyptr g_pp_layers = null
// A job other than a fill (parallel_run): ptr<parallel_job_t>, null for a fill.
anyptr g_pp_job = null
// A frame is being drawn, whose jobs come soon after another (parallel_drawing).
int g_pp_drawing = 0
// What parallel_calm said last.
bool g_pp_calm = false
// Slot.job is Some: helpers that see a new serial join only while it is.
bool g_pp_posted = false
// Next unclaimed index (Pool.next).
int g_pp_next = 0

// parallel.rs run(count, f): f(index) for each index in 0..count, index 0 on the caller.
pub type parallel_job_fn_t = fn(anyptr,int):void
pub type parallel_job_t = struct {
    parallel_job_fn_t run
    anyptr ctx
}

fn parallel_fill_band(ptr<u32> px, int stride, i32 x0, i32 x1, i32 y0, i32 y1, u32 color, anyptr layers) {
    if layers != null {
        var fill = layers as ptr<layered_fill_t>
        fill.fill_band(px, stride, y0, y1, color)
        return
    }
    var y = y0
    for y < y1 {
        var off = (y as int) * stride + (x0 as int)
        var row = (px as anyptr as int + off * 4) as anyptr as ptr<u32>
        fill_u32(row as anyptr, (x1 - x0) as int, color)
        y += 1
    }
}

// The band of rows `index` covers in a fill of rows y0..y1 cut into bands of `per`.
fn parallel_fill_index(ptr<u32> px, int stride, i32 x0, i32 x1, i32 y0, i32 y1, int per, u32 color, anyptr layers, int index) {
    var ty0 = y0 + (index * per) as i32
    var ty1 = ty0 + (per as i32)
    if ty1 > y1 { ty1 = y1 }
    if ty0 < ty1 { parallel_fill_band(px, stride, x0, x1, ty0, ty1, color, layers) }
}

// pool.next.fetch_add(1): the next unclaimed index.
fn parallel_claim():int { return parallel_fetch_next(&g_pp_next as anyptr) }

// claim(pool, job): runs unclaimed indices of the posted job until none is left. Reads the job
// from the globals, which the submitter leaves alone until every helper that joined has left.
fn parallel_claim_all():void {
    var count = g_pp_count
    var job = g_pp_job
    for true {
        var index = parallel_claim()
        if index >= count { break }
        if job != null {
            var j = job as ptr<parallel_job_t>
            j.run(j.ctx, index)
        } else {
            parallel_fill_index(g_pp_px as ptr<u32>, g_pp_stride, g_pp_x0, g_pp_x1, g_pp_y0, g_pp_y1, g_pp_per, g_pp_color, g_pp_layers, index)
        }
    }
}

// parallel.rs work: wait for a job with a new serial, join it, claim indices, leave.
fn parallel_pool_worker(anyptr arg):anyptr {
    parallel_thread_begin()
    var seen = 0
    var guards = 0
    for guards < 1000000000 {
        var rounds = 0
        for g_pp_drawing != 0 && rounds < PARALLEL_ROUNDS && parallel_spin(&g_pp_serial as anyptr, seen, PARALLEL_LOOKS) == 0 {
            rounds += 1
        }
        parallel_sync_lock(g_pp_sync)
        if !g_pp_posted || g_pp_serial == seen {
            // Woken for a job, or by parallel_wake for one that is on its way.
            parallel_sync_wait_job(g_pp_sync)
            if !g_pp_posted || g_pp_serial == seen {
                parallel_sync_unlock(g_pp_sync)
                guards += 1
                continue
            }
        }
        seen = g_pp_serial
        g_pp_active += 1
        parallel_sync_unlock(g_pp_sync)
        parallel_claim_all()
        parallel_sync_lock(g_pp_sync)
        g_pp_active -= 1
        parallel_sync_unlock(g_pp_sync)
        parallel_sync_signal_done(g_pp_sync)
        guards += 1
    }
    return 0 as anyptr
}

// Posts the job in the globals; the caller holds the job lock.
fn parallel_post():void {
    parallel_sync_lock(g_pp_sync)
    g_pp_next = 0
    g_pp_posted = true
    g_pp_serial += 1
    parallel_sync_unlock(g_pp_sync)
    parallel_sync_signal_job(g_pp_sync)
}

// Claims indices with the helpers, then withdraws the job and waits for the helpers that joined (run's Finish).
fn parallel_finish():void {
    parallel_claim_all()
    parallel_sync_lock(g_pp_sync)
    g_pp_posted = false
    if g_pp_active > 0 {
        // What the others still do is as short as what was done here.
        parallel_sync_unlock(g_pp_sync)
        var tries = 0
        for tries < 4 && g_pp_active > 0 {
            parallel_spin(&g_pp_active as anyptr, g_pp_active, PARALLEL_SPINS)
            tries += 1
        }
        parallel_sync_lock(g_pp_sync)
    }
    for g_pp_active > 0 {
        parallel_sync_wait_done(g_pp_sync)
    }
    g_pp_job = null
    g_pp_layers = null
    parallel_sync_unlock(g_pp_sync)
    parallel_pool_job_unlock()
}

fn parallel_post_and_run():void {
    parallel_post()
    parallel_finish()
}

// Hands `job`, which has to stay where it is, to the helpers and returns at once: parallel_join must follow, and what
// calls parallel_run before that runs alone. False when there is nobody to take it.
fn parallel_start(int count, ptr<parallel_job_t> job):bool {
    if count < 1 || parallel_pool_ensure() <= 0 || !parallel_pool_job_try_lock() { return false }
    g_pp_job = job as anyptr
    g_pp_layers = null
    g_pp_count = count
    parallel_post()
    return true
}

// A job is on its way: helpers that sleep wake up meanwhile.
fn parallel_wake():void {
    if g_pp_state == 1 { parallel_sync_signal_job(g_pp_sync) }
}

// Drawing a frame starts, or its last job comes now.
fn parallel_drawing(bool on):void {
    g_pp_drawing = 0
    if on { g_pp_drawing = 1 }
}

// The frames are done long before the next one comes, so that a helper would only take the processor for longer: what is
// drawn from now on wakes one for a good part of a millisecond, no longer for a few microseconds.
pub fn parallel_calm(bool on):void { g_pp_calm = on }

// Whether some of the job parallel_start posted is still to be done.
fn parallel_busy():bool {
    // Asked for each piece that is queued: a look without the lock is enough to say yes.
    if g_pp_next < g_pp_count || g_pp_active > 0 { return true }
    parallel_sync_lock(g_pp_sync)
    var busy = g_pp_next < g_pp_count || g_pp_active > 0
    parallel_sync_unlock(g_pp_sync)
    return busy
}

fn parallel_join():void { parallel_finish() }

// Lazily starts the native helpers. Returns the number of helpers (0 when
// threads are unavailable or every spawn failed).
pub fn parallel_pool_ensure():int {
    parallel_pool_init_lock()
    if g_pp_state == 1 {
        parallel_pool_init_unlock()
        return g_pp_helpers
    }
    if g_pp_state == 2 {
        parallel_pool_init_unlock()
        return 0
    }
    if !parallel_threads_available() {
        g_pp_state = 2
        parallel_pool_init_unlock()
        return 0
    }
    var wanted = parallel_threads_count() - 1
    if wanted < 1 { wanted = 1 }
    if wanted > PARALLEL_POOL_HELPERS_MAX { wanted = PARALLEL_POOL_HELPERS_MAX }
    var sync_buf = vec<u8>.alloc(&ac.heap, 0 as u8, 256)
    g_pp_sync = &sync_buf[0] as anyptr
    parallel_sync_init(g_pp_sync)
    var i = 0
    for i < wanted {
        var h = parallel_thread_spawn(libc.to_cfn(parallel_pool_worker as anyptr), &g_pp_worker_ids[i] as anyptr)
        if h == 0 as u64 { break }
        g_pp_handles[i] = h
        g_pp_helpers += 1
        i += 1
    }
    if g_pp_helpers <= 0 {
        g_pp_state = 2
        parallel_pool_init_unlock()
        return 0
    }
    g_pp_state = 1
    parallel_pool_init_unlock()
    return g_pp_helpers
}

pub fn parallel_pool_ready():bool { return g_pp_state == 1 }
pub fn parallel_pool_helpers():int { return g_pp_helpers }

// Fills a rectangle of an opaque u32 canvas with row bands planned by
// render/parallel_bands.x. threads<=1 (or a small area) runs serially.
// Returns the number of persistent helper threads used for this job.
pub fn parallel_fill_rect(ptr<u32> px, int stride, irect_t area, u32 color, int threads):int {
    return parallel_fill_job(px, stride, area, color, threads, null)
}

fn parallel_fill_job(ptr<u32> px, int stride, irect_t area, u32 color, int threads, anyptr layers):int {
    if area.is_empty() { return 0 }
    var x0 = area.x0
    var x1 = area.x1
    var y0 = area.y0
    var y1 = area.y1
    var rows = (y1 - y0) as int
    var work = ((x1 - x0) as int) * rows
    if layers != null { work = (*(layers as ptr<layered_fill_t>)).length }
    if g_pp_calm && work < PARALLEL_CALM_PIXELS { threads = 1 }
    var plan = parallel_band_plan(rows, threads, work)
    var usable = 0
    if plan.count > 1 { usable = parallel_pool_ensure() }
    if usable > plan.count - 1 { usable = plan.count - 1 }
    if usable <= 0 || !parallel_pool_job_try_lock() {
        parallel_fill_band(px, stride, x0, x1, y0, y1, color, layers)
        return 0
    }
    g_pp_px = px as anyptr
    g_pp_stride = stride
    g_pp_x0 = x0
    g_pp_x1 = x1
    g_pp_y0 = y0
    g_pp_y1 = y1
    g_pp_color = color
    g_pp_layers = layers
    g_pp_job = null
    g_pp_count = plan.count
    g_pp_per = plan.per
    parallel_post_and_run()
    return usable
}

// parallel_run on this thread alone.
fn parallel_run_here(int count, ptr<parallel_job_t> job):void {
    var i = 0
    for i < count {
        job.run(job.ctx, i)
        i += 1
    }
}

// parallel.rs run: job.run(job.ctx, index) for each index in 0..count, claimed by the caller and
// the helpers. Serial when count <= 1, without helpers, or while another job holds the pool.
pub fn parallel_run(int count, ptr<parallel_job_t> job):void {
    var usable = 0
    if count > 1 { usable = parallel_pool_ensure() }
    if usable <= 0 || !parallel_pool_job_try_lock() {
        parallel_run_here(count, job)
        return
    }
    g_pp_job = job as anyptr
    g_pp_layers = null
    g_pp_count = count
    parallel_post_and_run()
}

// parallel.rs move_rows: the seam rows saved where bands meet, kept between moves (Renderer::seam).
anyptr g_move_seam = null
int g_move_seam_cap = 0

type parallel_move_t = struct {
    ptr<u32> px
    int stride
    int x0
    int width
    int start
    int end
    int band
    int tiles
    int shift
    i32 dy
    ptr<u32> seam
    bool stream
}

fn parallel_px_at(ptr<u32> px, int index):anyptr {
    return (px as anyptr as int + index * 4) as anyptr
}

// copy_rows: `count` rows of the columns x0..x0+width from row `from` to row `to`, with `stream` past the caches
// (canvas_move_bytes).
fn parallel_copy_rows(ptr<u32> px, int stride, int x0, int width, int from, int to, int count, bool stream):void {
    if count <= 0 { return }
    if x0 == 0 && width == stride {
        canvas_move_bytes(parallel_px_at(px, to * stride), parallel_px_at(px, from * stride), count * stride * 4, stream)
    } else if to < from {
        var r = 0
        for r < count {
            canvas_move_bytes(parallel_px_at(px, (to + r) * stride + x0), parallel_px_at(px, (from + r) * stride + x0), width * 4, stream)
            r += 1
        }
    } else {
        var r = count - 1
        for r >= 0 {
            canvas_move_bytes(parallel_px_at(px, (to + r) * stride + x0), parallel_px_at(px, (from + r) * stride + x0), width * 4, stream)
            r -= 1
        }
    }
}

// write_rows: the saved rows, each `width` pixels, from row `to` on at column x0.
fn parallel_write_rows(ptr<u32> px, int stride, int x0, int width, int to, ptr<u32> rows, int count):void {
    var r = 0
    for r < count {
        libc.memcpy(parallel_px_at(px, (to + r) * stride + x0), parallel_px_at(rows, r * width), (width * 4) as u64)
        r += 1
    }
}

fn parallel_move_band(anyptr ctx, int t):void {
    var m = ctx as ptr<parallel_move_t>
    var y0 = m.start + t * m.band
    var y1 = y0 + m.band
    if y1 > m.end { y1 = m.end }
    var shift = m.shift
    if m.dy < 0 {
        var own = y1 - y0 - shift
        if t + 1 == m.tiles { own = y1 - y0 }
        parallel_copy_rows(m.px, m.stride, m.x0, m.width, y0 + shift, y0, own, m.stream)
        if t + 1 < m.tiles {
            var saved = (m.seam as anyptr as int + t * shift * m.width * 4) as anyptr as ptr<u32>
            parallel_write_rows(m.px, m.stride, m.x0, m.width, y0 + own, saved, shift)
        }
    } else {
        var own = y1 - y0 - shift
        if t == 0 { own = y1 - y0 }
        parallel_copy_rows(m.px, m.stride, m.x0, m.width, y1 - own - shift, y1 - own, own, m.stream)
        if t > 0 {
            var saved = (m.seam as anyptr as int + (t - 1) * shift * m.width * 4) as anyptr as ptr<u32>
            parallel_write_rows(m.px, m.stride, m.x0, m.width, y0, saved, shift)
        }
    }
    if m.stream { canvas_stream_done() }
}

// Moves rows start..end of the columns x0..x0+width down by dy rows (up when negative) in
// parallel bands; false, leaving px untouched, when the area is too small for helpers or the
// bands too short for the shift.
pub fn parallel_move_rows(ptr<u32> px, int px_len, int stride, int threads, int x0, int width, int start, int end, i32 dy):bool {
    var shift = dy as int
    if shift < 0 { shift = -shift }
    var count = end - start
    var tiles = threads
    if g_pp_calm && width * count < PARALLEL_CALM_PIXELS { return false }
    var by_work = width * count / PARALLEL_MIN_MOVE_PIXELS
    if by_work < tiles { tiles = by_work }
    if PARALLEL_MAX_THREADS < tiles { tiles = PARALLEL_MAX_THREADS }
    if shift == 0 || tiles <= 1 { return false }
    var band = (count + tiles - 1) / tiles
    var last = count - (tiles - 1) * band
    if band <= shift || last < shift { return false }
    var seam_len = (tiles - 1) * shift * width
    var from = start - (dy as int)
    if from < 0 { return false }
    var top = end
    if from + count > top { top = from + count }
    if seam_len > PARALLEL_MAX_SEAM_PIXELS || (top - 1) * stride + x0 + width > px_len { return false }
    if seam_len > g_move_seam_cap {
        g_move_seam = libc.realloc(g_move_seam, (seam_len * 4) as u64)
        g_move_seam_cap = seam_len
    }
    var seam = g_move_seam as ptr<u32>
    // Where bands b and b + 1 meet, save the rows one of them reads from the other.
    var b = 0
    var at = 0
    for b < tiles - 1 {
        var meet = start + (b + 1) * band
        var first = meet - shift
        if dy < 0 { first = meet }
        var y = first
        for y < first + shift {
            libc.memcpy(parallel_px_at(seam, at), parallel_px_at(px, y * stride + x0), (width * 4) as u64)
            at += width
            y += 1
        }
        b += 1
    }
    var stream = width * count * 4 >= CANVAS_STREAM_BYTES
    var m = parallel_move_t{px: px, stride: stride, x0: x0, width: width, start: start, end: end, band: band, tiles: tiles, shift: shift, dy: dy, seam: seam, stream: stream}
    var job = parallel_job_t{run: parallel_move_band as parallel_job_fn_t, ctx: &m as anyptr}
    parallel_run(tiles, &job)
    return true
}
