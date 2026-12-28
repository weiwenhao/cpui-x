import cpui.bench as bench
import cpui.core as core

// Profiling loop for scene 0 (Hello): the bench's frame loop for about 8 seconds, without
// its per-frame samples. Prints the frame count, the mean and a histogram p50 in microseconds.
fn main() {
    var scene = 0
    var spec = bench.bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var state = bench.bench_hello_state_new()
    state.is_apple = is_macos
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, spec.width as f32, spec.height as f32, theme)
    runner.start()
    [int; 4096] bins = [0; 4096]
    var start = bench.bench_clock_now_ns()
    var total = 0 as u64
    var i = 0
    var going = true
    for going {
        var now = (bench.bench_frame_refresh_us(i) as f64) / 1000000.0
        state.now = now
        if scene == 1 {
            var r = state.button0
            if i % 2 == 1 {
                r = state.button1
            }
            runner.ui.ctx.input.has_pointer = true
            runner.ui.ctx.input.pointer_x = r.x + r.w / (2.0 as f32)
            runner.ui.ctx.input.pointer_y = r.y + r.h / (2.0 as f32)
        }
        var t0 = bench.bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench.bench_clock_now_ns()
        if i >= 20 {
            var d = t1 - t0
            total += d
            var b = (d / (10 as u64)) as int
            if b > 4095 {
                b = 4095
            }
            bins[b] += 1
        }
        i += 1
        if (i & 1023) == 0 && t1 - start > (8000000000 as u64) {
            going = false
        }
    }
    var n = i - 20
    var half = n / 2
    var acc = 0
    var k = 0
    for k < 4096 {
        acc += bins[k]
        if acc > half {
            break
        }
        k += 1
    }
    println('LOOP', scene, n, (total as f64) / (n as f64) / 1000.0, (k as f64) / 100.0)
}
