mod core

import allocator as ac
import libc
import cpui.src.render

// Reusable headless-safe Hello example on app_runner_native. The UI has a
// colored header, a clickable button, a checkbox and a one-shot wake timer;
// cpui_run_example drives a fixed number of painted frames and writes the
// snapshot dimensions to a file.

pub type example_app_state_t:app_t = struct {
    int clicks
    int toggles
    int ui_calls
    bool checked
    bool scheduled_wake
    u64 button_id
    u64 checkbox_id
    i18n_ui_t i18n_ui
}

pub fn example_app_state_t.ui(*self, ptr<ui_core_t> ui):void {
    self.ui_calls = self.ui_calls + 1
    var has_locale = self.i18n_ui.catalog.has_language()
    ui.row().w_px(220.0 as f32).h_px(32.0 as f32).p(8.0 as f32).bg(render.color_hex(0x2563eb)).rounded(6.0 as f32).children(fn(ptr<ui_core_t> ui) {
        if has_locale { self.i18n_ui.i18n_ui_title(ui, 'example_title').show() }
    })
    var b = ui_core_button_t{}
    if has_locale { b = self.i18n_ui.i18n_ui_button(ui, 'example_click') } else { b = ui.button('Click') }
    var br = b.w(sizing_fixed(120.0 as f32)).response()
    self.button_id = br.id
    if br.clicked { self.clicks = self.clicks + 1 }
    var cb = ui_core_checkbox_t{}
    if has_locale {
        var option = self.i18n_ui.text('example_option')
        cb = ui.checkbox_mut(&self.checked, option)
        option.deinit()
    } else {
        cb = ui.checkbox_mut(&self.checked, 'Option')
    }
    var cr = cb.response()
    self.checkbox_id = cr.id
    if cr.changed { self.toggles = self.toggles + 1 }
    if !self.scheduled_wake {
        self.scheduled_wake = true
        ui.wake_at(25.0)
    }
}

pub fn example_app_new(anyptr state):app_runner_app_t {
    var s = state as ptr<example_app_state_t>
    if !(*s).i18n_ui.catalog.has_language() {
        var tr = translations_new()
        tr = tr.add('en-US', 'example_title = Example\nexample_click = Click\nexample_option = Option')
        tr = tr.add('zh-CN', 'example_title = 示例\nexample_click = 点击\nexample_option = 选项')
        var pref = vec<string>.alloc(&ac.heap, '', 0)
        pref.push('en-US')
        (*s).i18n_ui = i18n_ui_new(tr, pref, 101 as u64)
        tr.deinit()
        pref.deinit()
    }
    return app_runner_app_for(s)
}

pub type example_run_result_t = struct {
    int frames
    int clicks
    int toggles
    int ui_calls
    u32 width
    u32 height
    bool wrote_dims
    bool woke
    bool closed
}

fn example_push_u32(ptr<vec<u8>> out, u32 v) {
    [u8; 16] tmp = []
    var n = 0
    var x = v
    if x == (0 as u32) {
        (*out).push(48 as u8)
        return
    }
    for x > (0 as u32) {
        tmp[n] = ((48 as u32) + (x % (10 as u32))) as u8
        n += 1
        x = x / (10 as u32)
    }
    for n > 0 {
        n -= 1
        (*out).push(tmp[n])
    }
}

pub fn app_runner_write_snapshot_dims(string path, u32 width, u32 height):bool {
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    example_push_u32(&buf, width)
    buf.push(120 as u8)
    example_push_u32(&buf, height)
    buf.push(10 as u8)
    var mode = 'w'
    var f = libc.fopen(path.to_cstr(), mode.to_cstr())
    if (f as anyptr) == (0 as anyptr) {
        buf.deinit()
        return false
    }
    var want = buf.len() as u64
    var written = libc.fwrite(&buf[0] as anyptr, 1 as u64, want, f)
    libc.fclose(f)
    buf.deinit()
    return written == want
}

pub fn app_runner_write_snapshot_png(string path, ptr<render.renderer_software_t> rr):bool {
    var png = (*rr).snapshot_png()
    if png.len() == 0 { png.deinit(); return false }
    var mode = 'wb'
    var f = libc.fopen(path.to_cstr(), mode.to_cstr())
    if (f as anyptr) == (0 as anyptr) {
        png.deinit()
        return false
    }
    var want = png.len() as u64
    var written = libc.fwrite(&png[0] as anyptr, 1 as u64, want, f)
    libc.fclose(f)
    png.deinit()
    return written == want
}

// Runs a small fixed budget of painted frames of the example app on the
// native/software runner, advances the simulated clock to requested wake
// times, and writes "<width>x<height>\n" to dims_path.
pub fn cpui_run_example(string dims_path, int frame_budget, f32 width, f32 height, bool show_window):example_run_result_t {
    var state = example_app_state_t{}
    var app = example_app_new(&state as anyptr)
    var nat = app_runner_native_new(app, width, height, show_window)
    nat.runner.start()
    var frames = 0
    var now = 0.0
    var step = (1.0 as f64) / (60.0 as f64)
    var saw_wake = false
    var keep_going = true
    for keep_going && frames < frame_budget && nat.runner.running && nat.runner.window_open && nat.runner.window_visible {
        var out = nat.step(now)
        frames += 1
        var has_wake = false
        if out.has_wake {
            has_wake = true
            saw_wake = true
        }
        var quit_now = out.quit
        if quit_now { keep_going = false }
        if !nat.runner.running || !nat.runner.window_open || !nat.runner.window_visible { keep_going = false }
        var next = now + step
        if has_wake {
            if out.wake > now { next = out.wake }
        }
        now = next
    }
    var snap = nat.snapshot()
    var wrote = app_runner_write_snapshot_dims(dims_path, snap.width, snap.height)
    var result = example_run_result_t{
        frames: frames,
        clicks: state.clicks,
        toggles: state.toggles,
        ui_calls: state.ui_calls,
        width: snap.width,
        height: snap.height,
        wrote_dims: wrote,
        woke: saw_wake,
        closed: !nat.runner.window_open,
    }
    nat.close_native_window()
    return result
}
