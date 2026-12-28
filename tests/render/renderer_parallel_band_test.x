import allocator as ac
import libc
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn now_ns():u64 {
    var ts = libc.timespec{}
    var rc = libc.timespec_get(&ts, libc.TIME_UTC)
    if rc != libc.TIME_UTC { return 0 as u64 }
    return (ts.tv_sec as u64) * 1000000000 as u64 + (ts.tv_nsec as u64)
}
type parallel_fill_job_t = struct {
    ptr<u32> pixels
    int stride
    r.irect_t area
    u32 color
}
fn parallel_fill_thread(anyptr arg):anyptr {
    var job = arg as ptr<parallel_fill_job_t>
    r.parallel_fill_rect(job.pixels, job.stride, job.area, job.color, 4)
    return 0 as anyptr
}

fn test_layered_fill() {
    var stride = 2048
    var length = stride * 2048 + 17
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, length + 1)
    var canvas = r.canvas_new_len(&pixels[0], length, 2045, 2049, stride)
    [r.rect_color_t; 3] layers = [
        r.rect_color_t{area: r.irect_new(-6, -5, 38, 2060), color: 0x73123456},
        r.rect_color_t{area: r.irect_new(12, 501, 2048, 1075), color: 0x551111aa},
        r.rect_color_t{area: r.irect_new(19, 1024, 4, 1), color: 0xff77bb00},
    ]
    var trial = 0
    for trial < 2 {
        canvas.alpha = trial == 0
        canvas.threads = 1 + trial * 3
        canvas.fill_layered(0x31234567, &layers[0], 3)
        var valid = pixels[length] == 0
        var index = 0
        for index < length {
            var column = index % stride
            var row = index / stride
            u32 expected = 0x31234567
            if column < 32 { expected = 0x73123456 }
            if row >= 501 && row < 1576 && column >= 12 && column < 2045 { expected = 0x551111aa }
            if row == 1024 && column >= 19 && column < 23 { expected = 0xff77bb00 }
            if !canvas.alpha { expected = expected | 0xff000000 }
            if pixels[index] != expected { valid = false; break }
            index += 1
        }
        check(valid, 'layered fill respects ordered overlaps, band edges, padding and short last row')
        trial += 1
    }
    pixels.deinit()
}

fn main() {
    check(r.parallel_threads_available(), 'Nax x-mode native thread FFI is available on this target')
    check(r.parallel_threads_count() >= 2, 'thread count backend reports helper threads')

    // Concurrent first use must initialize the shared pool once and keep
    // overlapping submissions on independent buffers.
    var n = 2048 * 2048
    var area = r.irect_new(0, 0, 2048, 2048)
    var concurrent_a = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var concurrent_b = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var job_a = parallel_fill_job_t{pixels: &concurrent_a[0], stride: 2048, area: area, color: 0xffaabbcc}
    var job_b = parallel_fill_job_t{pixels: &concurrent_b[0], stride: 2048, area: area, color: 0xff112233}
    var thread_a = r.parallel_thread_spawn(libc.to_cfn(parallel_fill_thread as anyptr), &job_a as anyptr)
    var thread_b = r.parallel_thread_spawn(libc.to_cfn(parallel_fill_thread as anyptr), &job_b as anyptr)
    check(thread_a != 0 as u64 && thread_b != 0 as u64, 'concurrent callers start before pool initialization')
    if thread_a != 0 as u64 { check(r.parallel_thread_join(thread_a), 'first concurrent fill caller completes') }
    if thread_b != 0 as u64 { check(r.parallel_thread_join(thread_b), 'second concurrent fill caller completes') }
    check(concurrent_a[0] == 0xffaabbcc && concurrent_a[n - 1] == 0xffaabbcc && concurrent_b[0] == 0xff112233 && concurrent_b[n - 1] == 0xff112233, 'concurrent first fills preserve independent job buffers')

    // 2048x2048 = 4 Mpx, four 1-Mpx bands per the shared parallel band plan.
    var px = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var workers = r.parallel_fill_rect(&px[0], 2048, area, 0xffaabbcc, 4)
    check(workers >= 1, 'parallel_fill_rect actually spawned helper threads')
    check(r.parallel_pool_ready() && r.parallel_pool_helpers() >= 1, 'persistent helper pool initialized once')
    var pool_workers = r.parallel_pool_helpers()
    var ok = px[0] == 0xffaabbcc && px[2047] == 0xffaabbcc && px[1024 * 2048 + 1024] == 0xffaabbcc && px[n - 1] == 0xffaabbcc
    var i = 0
    for i < n {
        if px[i] != 0xffaabbcc {
            ok = false
            break
        }
        i += 1
    }
    check(ok, 'all parallel row bands wrote disjoint pixels correctly')
    var workers2 = r.parallel_fill_rect(&px[0], 2048, area, 0xff112233, 4)
    check(workers2 == workers && r.parallel_pool_helpers() == pool_workers, 'second fill reuses persistent helpers without spawning')
    check(px[12345] == 0xff112233 && px[n - 1] == 0xff112233, 'reused pool fills second job correctly')
    test_layered_fill()

    // The planner's threshold path stays serial and still fills correctly.
    var sm = vec<u32>.alloc(&ac.heap, 0 as u32, 16 * 16)
    var small = r.irect_new(0, 0, 16, 16)
    var sw = r.parallel_fill_rect(&sm[0], 16, small, 0xff010203, 4)
    check(sw == 0, 'area below PARALLEL_MIN_BAND_PIXELS stays serial')
    check(sm[0] == 0xff010203 && sm[255] == 0xff010203, 'serial fill path writes pixels')

    // Renderer thread-count helper now sees the native helper pool.
    check(r.renderer_parallel_threads() >= 2, 'renderer_parallel_threads reports the FFI pool')
    check(r.renderer_thread_count(0, 8 * 1024 * 1024) >= 2, 'large frames request helpers')

    // Empirical comparison: same 2048x2048 fill, serial row loop vs persistent
    // pool. Warm up the pool, then average 12 fills each (printed, not asserted:
    // shared CI/VM load can affect absolute numbers).
    var warm = 0
    for warm < 2 {
        r.parallel_fill_rect(&px[0], 2048, area, 0xff445566, 4)
        warm += 1
    }
    var reps = 12
    var t0 = now_ns()
    var si = 0
    for si < reps {
        r.parallel_fill_rect(&px[0], 2048, area, 0xff445566, 1)
        si += 1
    }
    var t1 = now_ns()
    var pi = 0
    for pi < reps {
        r.parallel_fill_rect(&px[0], 2048, area, 0xff778899, 4)
        pi += 1
    }
    var t2 = now_ns()
    var serial_ms = ((t1 - t0) as f64) / 1000000.0 / (reps as f64)
    var parallel_ms = ((t2 - t1) as f64) / 1000000.0 / (reps as f64)
    println('parallel fill microbench 2048x2048: serial_ms=', serial_ms, 'parallel_ms=', parallel_ms)
    check(t1 > t0 && t2 > t1 && serial_ms > 0.0 && parallel_ms > 0.0, 'microbench clock advanced')
    println('renderer_parallel_band tests:', g_pass, 'passed,', g_fail, 'failed')
}
