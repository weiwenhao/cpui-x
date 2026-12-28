mod render

// Pure band-plan math from cpui-render/src/parallel.rs (thread pool and actual
// row moves are native/OS dependent and not yet ported).
pub const PARALLEL_MAX_THREADS = 4
pub const PARALLEL_MIN_BAND_PIXELS = 1048576
pub const PARALLEL_MIN_MOVE_PIXELS = 1048576
pub const PARALLEL_MAX_SEAM_PIXELS = 1048576

pub fn parallel_band_count(int rows, int threads, int work):int {
    if threads <= 0 || rows <= 0 { return 0 }
    var c = threads
    var bywork = work / PARALLEL_MIN_BAND_PIXELS
    if bywork < c { c = bywork }
    if rows < c { c = rows }
    if c < 0 { c = 0 }
    return c
}

// Returned `per` is rows per band (div_ceil(rows,count)); count <=1 means caller runs whole list.
pub type parallel_band_plan_t = struct {
    int count
    int per
}
pub fn parallel_band_plan(int rows, int threads, int work):parallel_band_plan_t {
    var count = parallel_band_count(rows, threads, work)
    if count <= 1 { return parallel_band_plan_t{count: count, per: rows} }
    return parallel_band_plan_t{count: count, per: (rows + count - 1) / count}
}
