import allocator as ac
import libc
import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui-render/src/parallel/tests.rs: row bands over the caller and the helper threads.
//
// nax has no generic `bands(px, stride, threads, work, f)`: its fills inline it
// (render/parallel_exec.x parallel_fill_job, with the plan of render/parallel_bands.x). `bands`
// below is parallel.rs bands over those nax pieces, the plan and parallel_run, so that the tests
// check what the fills do: every row in exactly one band, and a small buffer on the caller.
//
// Left out: a_panic_in_any_band_reaches_the_caller. nax has no panics that unwind: a panic ends
// the process, so there is nothing for the submitter to catch and rethrow.

#linkid pthread_self
fn test_pthread_self():u64

type bands_job_t = struct {
    ptr<u32> px
    int len
    int stride
    int count
    int per
    // What f saw: the first row and the band's length per index, and the thread it ran on.
    [int; 4] first
    [int; 4] band_len
    [u64; 4] thread
    int calls
}

// parallel.rs bands' per-index closure, then f.
fn bands_run(anyptr ctx, int index):void {
    var job = ctx as ptr<bands_job_t>
    var start = index * job.per * job.stride
    var end = job.len
    if index + 1 != job.count {
        end = (index + 1) * job.per * job.stride
        if end > job.len { end = job.len }
    }
    if start >= end { return }
    bands_f(job, index * job.per, start, end - start, index)
}

// bands_cover_every_row_exactly_once's f: each row of the band gets its row number plus one.
fn bands_f(ptr<bands_job_t> job, int first, int start, int len, int index) {
    job.first[index] = first
    job.band_len[index] = len
    job.thread[index] = test_pthread_self()
    var i = 0
    for i < len {
        var row = i / job.stride
        var p = (job.px as anyptr as int + (start + i) * 4) as anyptr as ptr<u32>
        *p = *p + ((first + row) as u32) + 1
        i += 1
    }
}

// parallel.rs bands: at most `threads` row bands, limited by work / MIN_BAND_PIXELS; one band
// runs on the caller.
fn bands(ptr<bands_job_t> job, int threads, int work) {
    var rows = 0
    if job.stride > 0 { rows = job.len / job.stride }
    var plan = r.parallel_band_plan(rows, threads, work)
    if plan.count <= 1 {
        job.count = 1
        job.per = rows
        bands_f(job, 0, 0, job.len, 0)
        return
    }
    job.count = plan.count
    job.per = plan.per
    var run = r.parallel_job_t{run: bands_run as r.parallel_job_fn_t, ctx: job as anyptr}
    r.parallel_run(plan.count, &run)
}

fn bands_cover_every_row_exactly_once() {
    var stride = 1 << 11
    var rows = 2000
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, stride * rows + 7)
    var job = bands_job_t{px: &px[0], len: px.len(), stride: stride}
    bands(&job, 4, px.len())
    var ok = true
    var i = 0
    for i < px.len() {
        var y = i / stride
        if px[i] != (y + 1) as u32 {
            ok = false
            break
        }
        i += 1
    }
    tk.check(ok, tk.cat('bands_cover_every_row_exactly_once: row ', tk.itoa(i / stride)))
    px.deinit()
}

fn small_buffers_run_on_the_caller() {
    var caller = test_pthread_self()
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, 4096)
    var job = bands_job_t{px: &px[0], len: px.len(), stride: 64}
    bands(&job, 4, 4096)
    tk.check(job.first[0] == 0 && job.band_len[0] == 4096, 'small_buffers_run_on_the_caller: one band')
    tk.check(job.thread[0] == caller, 'small_buffers_run_on_the_caller: on the caller')
    px.deinit()
}

// concurrent_callers_all_finish: each caller counts its indices in its own slots, as each index
// of a run is claimed once (Rust adds to one atomic).
type caller_t = struct {
    [int; 8] counts
}

fn caller_index(anyptr ctx, int index):void {
    var c = ctx as ptr<caller_t>
    c.counts[index] += 1
}

fn caller_thread(anyptr arg):anyptr {
    var c = arg as ptr<caller_t>
    var job = r.parallel_job_t{run: caller_index as r.parallel_job_fn_t, ctx: c as anyptr}
    var i = 0
    for i < 50 {
        r.parallel_run(8, &job)
        i += 1
    }
    return 0 as anyptr
}

fn concurrent_callers_all_finish() {
    [caller_t; 4] callers = [caller_t{}, caller_t{}, caller_t{}, caller_t{}]
    [u64; 4] threads = [0, 0, 0, 0]
    var t = 0
    for t < 4 {
        threads[t] = r.parallel_thread_spawn(libc.to_cfn(caller_thread as anyptr), &callers[t] as anyptr)
        t += 1
    }
    t = 0
    for t < 4 {
        if threads[t] != 0 as u64 {
            r.parallel_thread_join(threads[t])
        } else {
            // No thread could be made: the caller runs its share itself.
            caller_thread(&callers[t] as anyptr)
        }
        t += 1
    }
    var total = 0
    t = 0
    for t < 4 {
        var i = 0
        for i < 8 {
            total += callers[t].counts[i]
            i += 1
        }
        t += 1
    }
    tk.check(total == 4 * 50 * 8, tk.cat('concurrent_callers_all_finish: ', tk.itoa(total)))
}

fn moving_rows_in_bands_matches_a_serial_copy() {
    var height = 1400
    var stride = 2016
    var initial = vec<u32>.alloc(&ac.heap, 0 as u32, height * stride)
    var i = 0
    for i < initial.len() {
        initial[i] = i as u32
        i += 1
    }
    var moved = vec<u32>.alloc(&ac.heap, 0 as u32, height * stride)
    var expected = vec<u32>.alloc(&ac.heap, 0 as u32, height * stride)
    [int; 4] x0s = [0, 0, 17, 17]
    [int; 4] widths = [2016, 2016, 1952, 1952]
    [int; 4] starts = [40, 77, 100, 125]
    [int; 4] ends = [1363, 1400, 1280, 1305]
    [i32; 4] dys = [-37, 37, -25, 25]
    var c = 0
    for c < 4 {
        libc.memcpy(&moved[0] as anyptr, &initial[0] as anyptr, (initial.len() * 4) as u64)
        libc.memcpy(&expected[0] as anyptr, &initial[0] as anyptr, (initial.len() * 4) as u64)
        var ok = r.parallel_move_rows(&moved[0], moved.len(), stride, 4, x0s[c], widths[c], starts[c], ends[c], dys[c])
        tk.check(ok, tk.cat('moving_rows_in_bands_matches_a_serial_copy: moved in bands, case ', tk.itoa(c)))
        var dy = dys[c] as int
        var x0 = x0s[c]
        var width = widths[c]
        if dy > 0 {
            var y = ends[c] - 1
            for y >= starts[c] {
                var from = (y - dy) * stride + x0
                libc.memmove(&expected[y * stride + x0] as anyptr, &expected[from] as anyptr, (width * 4) as u64)
                y -= 1
            }
        } else {
            var y = starts[c]
            for y < ends[c] {
                var from = (y - dy) * stride + x0
                libc.memmove(&expected[y * stride + x0] as anyptr, &expected[from] as anyptr, (width * 4) as u64)
                y += 1
            }
        }
        var same = libc.memcmp(&moved[0] as anyptr, &expected[0] as anyptr, (moved.len() * 4) as u64) == 0
        tk.check(same, tk.cat('moving_rows_in_bands_matches_a_serial_copy: case ', tk.itoa(c)))
        c += 1
    }
    initial.deinit()
    moved.deinit()
    expected.deinit()
}

fn main() {
    bands_cover_every_row_exactly_once()
    small_buffers_run_on_the_caller()
    concurrent_callers_all_finish()
    moving_rows_in_bands_matches_a_serial_copy()
    tk.report('u_parallel')
}
