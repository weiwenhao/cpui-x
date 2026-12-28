import allocator as ac
import libc
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/parallel.rs: multithreaded drawing matches single-threaded drawing pixel for
// pixel.
//
// Left out: the_gallery_is_identical_with_and_without_threads draws examples/common/gallery.rs,
// the Rust gallery app, which has no nax port to draw.

type rows_t:core.app_paint_t = struct {
    int unused
}

pub fn rows_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.heading('多线程绘制').show()
    ui.list(10000).row_height(24.0).style(core.style_column().fill()).show(fn(ptr<core.ui_core_t> ui, int i) {
        var stripe = r.color_hex(0xffffff)
        if i % 2 == 1 { stripe = r.color_hex(0xf6f8fa) }
        ui.container(core.style_row().fill().px(16.0).with_gap(12.0).bg(stripe)).children(fn(ptr<core.ui_core_t> ui) {
            var number = ui.text_mark()
            ui.write_int(i)
            ui.text_written(number).muted().show()
            var start = ui.text_mark()
            ui.write_str('第 ')
            ui.write_int(i)
            ui.write_str(' 行：文字与 emoji 😀 一起混合，English too')
            ui.text_written(start).show()
            ui.spacer()
            ui.custom_area(0 as u32, core.sizing_fixed(60.0), core.sizing_fixed(10.0)).show()
        })
    })
}

pub fn rows_t.paint(*self, u32 key, ptr<r.frame_t> frame, r.rect_t rect):void {
    frame.rounded(rect, 3.0, r.color_hex(0x3574f0))
}

// Each frame's pixels after scrolling, hovering and partial redraws.
fn frames(core.app_runner_app_t app, int threads):vec<vec<u32>> {
    var target = core.offscreen_new(1500.0, 1100.0, 2.0).with_threads(threads)
    var theme = tk.theme_light()
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(app, 1500.0, 1100.0, theme)
    runner.start()
    var out = vec<vec<u32>>.alloc(&ac.heap, vec<u32>.alloc(&ac.heap, 0 as u32, 0), 0)
    var step = 0
    for step < 6 {
        var input = &runner.ui.ctx.input
        if step == 1 {
            input.has_pointer = true
            input.pointer_x = 700.0
            input.pointer_y = 500.0
        } else if step == 2 {
            input.scroll = 130.0
        } else if step == 3 {
            input.has_pointer = true
            input.pointer_x = 300.0
            input.pointer_y = 200.0
        } else if step == 4 {
            target.invalidate()
        }
        target.frame(&runner, 1.0 + (step as f64) / 60.0)
        var pixels = target.snapshot().pixels
        var copy = vec<u32>.alloc(&ac.heap, 0 as u32, pixels.len())
        libc.memmove(&copy[0] as anyptr, &pixels[0] as anyptr, (pixels.len() * 4) as u64)
        out.push(copy)
        step += 1
    }
    target.target.pixels.deinit()
    return out
}

fn assert_same(vec<vec<u32>> serial, vec<vec<u32>> parallel, string name) {
    var i = 0
    for i < serial.len() {
        var a = serial[i]
        var b = parallel[i]
        var different = 0
        if a.len() != b.len() { different = 1 }
        var k = 0
        for different == 0 && k < a.len() {
            if a[k] != b[k] { different += 1 }
            k += 1
        }
        tk.check(different == 0, tk.cat3(name, ': frame ', tk.itoa(i)))
        i += 1
    }
}

fn free_frames(vec<vec<u32>> frames) {
    var i = 0
    for i < frames.len() {
        frames[i].deinit()
        i += 1
    }
    frames.deinit()
}

fn a_text_list_is_identical_with_and_without_threads() {
    var serial_app = rows_t{}
    var parallel_app = rows_t{}
    var serial = frames(core.app_runner_app_with_paint(&serial_app), 1)
    var parallel = frames(core.app_runner_app_with_paint(&parallel_app), 4)
    assert_same(serial, parallel, 'a text list with and without threads')
    free_frames(serial)
    free_frames(parallel)
}

fn main() {
    a_text_list_is_identical_with_and_without_threads()
    tk.report('parallel')
}
