mod bench

import allocator as ac
import libc
import cpui.core as core
import cpui.render as render

pub type bench_hello_measurement_t = struct {
    bench_result_t result
    int timed_frames
    int total_frames
    int skipped_frames
    int partial_frames
    int full_frames
    f32 layout_scale
    int heading_pixels
    int chinese_pixels
    bool snapshot_written
    render.rect_t first_button
    render.rect_t second_button
    render.rect_t input_rect
    int ui_calls
    u32 width
    u32 height
    bool drew_pixels
    bool timer_ok
    string font_path
    string failure
    f32 scroll_offset
    int first_row
    int end_row
    int input_len
    bool saw_hover
    int selected_index
    bool popup_open
}

fn bench_runner_empty_measurement(string reason):bench_hello_measurement_t {
    var res = bench_result_unmeasured(reason)
    return bench_hello_measurement_t{
        result: res,
        timed_frames: 0,
        total_frames: 0,
        ui_calls: 0,
        width: 0 as u32,
        height: 0 as u32,
        drew_pixels: false,
        timer_ok: false,
        font_path: '',
        failure: reason,
        scroll_offset: 0.0 as f32,
        first_row: 0,
        end_row: 0,
        input_len: 0,
        saw_hover: false,
        selected_index: -1,
        popup_open: false,
    }
}

pub fn bench_runner_scene_blocker(int scene):string {
    if scene >= 0 && scene <= 13 {
        return ''
    }
    return 'unknown benchmark scene'
}

fn bench_runner_timer_ready():bool {
    var a = bench_clock_now_ns()
    var b = bench_clock_now_ns()
    return a != 0 as u64 && b != 0 as u64 && b >= a
}

// With PHASES set, prints how long each phase of a frame took on average.
anyptr g_bench_phases = null

fn bench_runner_phases_start(ptr<core.app_runner_t> runner):void {
    [u8; 7] name = [80, 72, 65, 83, 69, 83, 0]
    if libc.getenv(&name[0] as anyptr as libc.cstr) as anyptr == (0 as anyptr) { return }
    runner.profile_enable()
    g_bench_phases = runner as anyptr
}

fn bench_runner_phases_reset():void {
    if g_bench_phases != null { (g_bench_phases as ptr<core.app_runner_t>).profile_reset() }
}

fn bench_runner_phases_print():void {
    if g_bench_phases == null { return }
    var p = (g_bench_phases as ptr<core.app_runner_t>).profile_snapshot()
    g_bench_phases = null
    var n = p.frames
    if n == 0 { return }
    println('PHASES|ns per frame|begin', p.begin_ns / n, 'build', p.build_ns / n, 'layout', p.layout_ns / n, 'damage', p.damage_ns / n, 'paint', (p.finish_ns - p.damage_ns) / n, 'all', p.frame_ns / n)
}

// With PIXHASH set, prints the FNV-1a hash of the pixels of the last frame: a change that should draw the same
// shows the same hashes.
fn bench_runner_pixel_hash(ptr<render.renderer_software_t> rr):void {
    bench_runner_phases_print()
    [u8; 8] name = [80, 73, 88, 72, 65, 83, 72, 0]
    if libc.getenv(&name[0] as anyptr as libc.cstr) as anyptr == (0 as anyptr) {
        return
    }
    var h = 1469598103934665603 as u64
    var j = 0
    var np = (*rr).pixels.len()
    for j < np {
        h = (h ^ ((*rr).pixels[j] as u64)) * (1099511628211 as u64)
        j += 1
    }
    println('PIXHASH|', h)
}

fn bench_runner_has_painted_pixels(ptr<render.renderer_software_t> rr):bool {
    bench_runner_pixel_hash(rr)
    var count = 0
    var j = 0
    var np = (*rr).pixels.len()
    for j < np {
        if (*rr).pixels[j] != 0xffffffff {
            count += 1
            if count > 100 {
                return true
            }
        }
        j += 1
    }
    return false
}

fn bench_runner_apply_hello_input(ptr<core.app_runner_t> runner, ptr<bench_hello_state_t> state, int scene, int frame):void {
    var plan = bench_input_plan(scene, frame)
    if plan.pointer_kind == BENCH_POINTER_HELLO_BUTTON {
        var rect = (*state).button0
        if plan.pointer_slot == 1 {
            rect = (*state).button1
        }
        (*runner).ui.ctx.input.has_pointer = true
        (*runner).ui.ctx.input.pointer_x = rect.x + rect.w / (2.0 as f32)
        (*runner).ui.ctx.input.pointer_y = rect.y + rect.h / (2.0 as f32)
    } else if plan.pointer_kind == BENCH_POINTER_INPUT {
        var rect2 = (*state).input
        (*runner).ui.ctx.input.has_pointer = true
        (*runner).ui.ctx.input.pointer_x = rect2.x + rect2.w / (2.0 as f32)
        (*runner).ui.ctx.input.pointer_y = rect2.y + rect2.h / (2.0 as f32)
    }
    if plan.pressed {
        (*runner).ui.ctx.input.pressed = true
    }
    if plan.released {
        (*runner).ui.ctx.input.released = true
    }
    if plan.keys == BENCH_KEYS_END_AND_BACKSPACE {
        (*runner).ui.ctx.input.keys.push(core.KEY_END)
        var k = 0
        for k < 19 {
            (*runner).ui.ctx.input.keys.push(core.KEY_BACKSPACE)
            k += 1
        }
    } else if plan.keys == BENCH_KEYS_BACKSPACE {
        var k2 = 0
        for k2 < 19 {
            (*runner).ui.ctx.input.keys.push(core.KEY_BACKSPACE)
            k2 += 1
        }
    }
    if plan.push_char {
        var typed = bench_typed_char()
        (*runner).ui.ctx.input.push_text(typed)
    }
}

fn bench_runner_apply_list_input(ptr<core.app_runner_t> runner, int scene, int frame):void {
    var plan = bench_input_plan(scene, frame)
    if plan.pointer_kind == BENCH_POINTER_FIXED {
        (*runner).ui.ctx.input.has_pointer = true
        (*runner).ui.ctx.input.pointer_x = plan.pointer_x as f32
        (*runner).ui.ctx.input.pointer_y = plan.pointer_y as f32
    }
    if plan.scroll {
        (*runner).ui.ctx.input.scroll = plan.scroll_y as f32
    }
}

fn bench_runner_apply_notes_input(ptr<core.app_runner_t> runner, ptr<bench_notes_state_t> state, int scene, int frame):void {
    var plan = bench_input_plan(scene, frame)
    if plan.pointer_kind == BENCH_POINTER_INPUT {
        var rect = (*state).input
        (*runner).ui.ctx.input.has_pointer = true
        (*runner).ui.ctx.input.pointer_x = rect.x + rect.w / (2.0 as f32)
        (*runner).ui.ctx.input.pointer_y = rect.y + rect.h / (2.0 as f32)
    }
    if plan.pressed {
        (*runner).ui.ctx.input.pressed = true
    }
    if plan.released {
        (*runner).ui.ctx.input.released = true
    }
    if plan.keys == BENCH_KEYS_BACKSPACE || plan.keys == BENCH_KEYS_END_AND_BACKSPACE {
        var k = 0
        for k < 19 {
            (*runner).ui.ctx.input.keys.push(core.KEY_BACKSPACE)
            k += 1
        }
    }
    if plan.push_char {
        var typed = bench_typed_char()
        (*runner).ui.ctx.input.push_text(typed)
    }
}

fn bench_runner_apply_select_input(ptr<core.app_runner_t> runner, ptr<bench_select_state_t> state, int scene, int frame):void {
    var plan = bench_input_plan(scene, frame)
    if plan.pointer_kind == BENCH_POINTER_CHOICE_FIELD {
        var rect = (*state).field
        (*runner).ui.ctx.input.has_pointer = true
        (*runner).ui.ctx.input.pointer_x = rect.x + rect.w / (2.0 as f32)
        (*runner).ui.ctx.input.pointer_y = rect.y + rect.h / (2.0 as f32)
    } else if plan.pointer_kind == BENCH_POINTER_CHOICE_OPTION {
        var rect2 = (*state).field
        (*runner).ui.ctx.input.has_pointer = true
        (*runner).ui.ctx.input.pointer_x = rect2.x + 40.0 as f32
        (*runner).ui.ctx.input.pointer_y = rect2.y + rect2.h + 24.0 as f32 + (plan.pointer_slot as f32) * (32.0 as f32)
    }
    if plan.pressed {
        (*runner).ui.ctx.input.pressed = true
    }
    if plan.released {
        (*runner).ui.ctx.input.released = true
    }
}

fn bench_heading_pixels(ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target, int node, f32 prefix_width):int {
    if node <= 0 || node >= runner.ui.tree.nodes.len() { return 0 }
    var rect = runner.ui.tree.nodes[node].rect
    if prefix_width > 0.0 && prefix_width < rect.w { rect.w = prefix_width }
    var scale = runner.ui.layout_scale
    if rect.x < 0.0 || rect.y < 0.0 || rect.right() > runner.width || rect.bottom() > runner.height { return 0 }
    var count = 0
    var row = (rect.y * scale) as int
    for row < (rect.bottom() * scale) as int {
        var column = (rect.x * scale) as int
        for column < (rect.right() * scale) as int {
            var pixel = target.target.pixel_at(column, row)
            if ((pixel >> 16) & 255) < 80 && ((pixel >> 8) & 255) < 80 && (pixel & 255) < 80 { count += 1 }
            column += 1
        }
        row += 1
    }
    return count
}

pub fn bench_runner_measure_hello_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    return bench_runner_hello_frames(scene, warmup, timed_frames, '')
}

pub fn bench_runner_hello_frames(int scene, int warmup, int timed_frames, string snapshot_path):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene < 0 || scene > 3 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true

    var spec = bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    var system = target.font_system
    if !system.ok || !system.glyph_for(render.FONT_KIND_UI, 0, false, false, 0x4f60).found {
        out.failure = 'no platform font for the Hello heading'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[system.primary_slot(render.FONT_KIND_UI, 0)].files[0].path

    var is_macos = false
    if core.platform_native_backend_name() == 'appkit-dynamic' {
        is_macos = true
    }
    var theme = core.theme_light(is_macos)
    var state = bench_hello_state_new()
    state.is_apple = is_macos
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, spec.width as f32, spec.height as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    var saw_hover = false
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        state.now = now
        bench_runner_apply_hello_input(&runner, &state, scene, i)
        if spec.full_redraw {
            target.invalidate()
        }
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if runner.ui.ctx.has_hot {
            saw_hover = true
        }
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn || (target.target.last_skipped && (spec.full_redraw || frame.damaged != 0.0)) {
            ok = false
            out.failure = 'Hello Ui build/layout or software paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    out.first_button = state.button0
    out.second_button = state.button1
    out.input_rect = state.input
    out.input_len = state.name.len()
    if saw_hover {
        out.saw_hover = true
    }
    out.heading_pixels = bench_heading_pixels(&runner, &target, state.heading_node, 0.0)
    if state.heading_node > 0 && state.heading_node < runner.ui.elements.len() {
        var size = runner.ui.elements[state.heading_node].font.size
        var prefix = system.measure_ui_text(size, '你好')
        if prefix.width > 0.0 { out.chinese_pixels = bench_heading_pixels(&runner, &target, state.heading_node, prefix.width) }
    }
    out.drew_pixels = out.chinese_pixels > 0 && out.heading_pixels > out.chinese_pixels
    bench_runner_pixel_hash(&target.target)
    if ok && snapshot_path.len() > 0 {
        out.snapshot_written = core.app_runner_write_snapshot_png(snapshot_path, &target.target)
    }
    target.target.pixels.deinit()
    if ok && (!out.drew_pixels || out.layout_scale != 2.0) {
        ok = false
        out.failure = 'Hello heading pixels missing or layout scale differs from target'
    }
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

pub fn bench_runner_measure_hello(int warmup, int timed_frames):bench_hello_measurement_t {
    return bench_runner_measure_hello_scene(0, warmup, timed_frames)
}

// Runs a real List scene (5, 9, 10, 11) with 100,000 labels in ui.list
// and a real ui_core scroll container driving the offset. viewport height is
// the scene height minus the fixed header allowance (50 logical px). The
// renderer is software at 800×600 or 2764×1660 logical, scale 2.
pub fn bench_runner_measure_list_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene != 5 && scene != 9 && scene != 10 && scene != 11 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true

    var spec = bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    if spec.subpixel {
        target.set_text_antialias(render.text_antialias_subpixel(render.SUBPIXEL_RGB))
    }
    var system = target.font_system
    if !system.ok {
        out.failure = 'no platform font for List scene'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[system.primary_slot(render.FONT_KIND_UI, 0)].files[0].path

    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var viewport = (spec.height - 50.0) as f32
    var state = bench_list_state_new(viewport)
    var app = core.app_runner_app_with_paint(&state)
    var runner = core.app_runner_new_theme(app, spec.width as f32, spec.height as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        bench_runner_apply_list_input(&runner, scene, i)
        if spec.full_redraw {
            target.invalidate()
        }
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during list measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn {
            ok = false
            out.failure = 'List Ui build/layout or software paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    out.scroll_offset = state.last_offset
    out.first_row = state.first_row
    out.end_row = state.end_row
    out.drew_pixels = bench_runner_has_painted_pixels(&target.target) && state.paint_calls > 0
    bench_list_state_deinit(&state)
    target.target.pixels.deinit()
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'list measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

// Runs the Notes scene (8): the real multiline text area initialized with the
// deterministic 10,000-line Notes text and the same press/typing/backspace
// schedule as the reference Notes app.
pub fn bench_runner_measure_notes_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene != 8 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true

    var spec = bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    var system = target.font_system
    var sid = system.primary_slot(render.FONT_KIND_UI, 0)
    if !system.ok || sid < 0 || sid >= system.slots.len() || !system.slots[sid].has_loaded || !system.slots[sid].sfnt.ok {
        out.failure = 'no platform font loaded for Notes'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[sid].files[0].path

    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var state = bench_notes_state_new()
    state.is_apple = is_macos
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, spec.width as f32, spec.height as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        state.now = now
        bench_runner_apply_notes_input(&runner, &state, scene, i)
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during Notes measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn {
            ok = false
            out.failure = 'Notes Ui build/layout or software paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    out.scroll_offset = state.last_scroll
    out.first_row = state.first_line
    out.end_row = state.first_line + state.visible_lines
    out.input_len = state.text.len()
    out.drew_pixels = bench_runner_has_painted_pixels(&target.target)
    bench_notes_state_deinit(&state)
    target.target.pixels.deinit()
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'notes measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

// Runs the Arabic full-frame scene (4) through FontSystem + text_system_draw
// with the real Arabic/Hebrew strings from bench/data.x, on the platform's
// default fonts as every scene of the Rust bench is (Offscreen::new).
pub fn bench_runner_measure_arabic_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene != 4 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true
    var spec = bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    if !target.font_system.ok {
        // No platform fonts (Linux without fontconfig): Noto Sans with its Arabic and Hebrew faces.
        target.target.pixels.deinit()
        var fset = render.font_set_default()
        fset.ui.push(render.font_spec_path(BENCH_LINUX_SANS))
        fset.ui.push(render.font_spec_path(BENCH_LINUX_ARABIC))
        fset.ui.push(render.font_spec_path(BENCH_LINUX_HEBREW))
        target = core.offscreen_with_fonts(spec.width as f32, spec.height as f32, 2.0 as f32, fset)
    }
    var system = target.font_system
    if !system.ok {
        out.failure = 'FontSystem failed to load the platform fonts'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[system.primary_slot(render.FONT_KIND_UI, 0)].files[0].path
    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var state = bench_arabic_state_new()
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, 800.0 as f32, 600.0 as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        if spec.full_redraw {
            target.invalidate()
        }
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during Arabic measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn {
            ok = false
            out.failure = 'Arabic Ui build/layout or FontSystem paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    out.drew_pixels = bench_runner_has_painted_pixels(&target.target)
    target.target.pixels.deinit()
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'Arabic measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

// Files tree scene (6): a tree of 10,100 items in a scroll area, with real wheel scroll.
pub fn bench_runner_measure_tree_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene != 6 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true
    var spec = bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    var system = target.font_system
    if !system.ok {
        out.failure = 'no platform font for tree labels'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[system.primary_slot(render.FONT_KIND_UI, 0)].files[0].path
    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var state = bench_tree_state_new(spec.height as f32)
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, spec.width as f32, spec.height as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        bench_runner_apply_list_input(&runner, scene, i)
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during tree measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn {
            ok = false
            out.failure = 'tree Ui build/layout or software paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    var report = bench_tree_report(&runner.ui)
    out.scroll_offset = report.offset
    out.first_row = report.first_row
    out.end_row = report.end_row
    out.drew_pixels = bench_runner_has_painted_pixels(&target.target)
    bench_tree_state_deinit(&state)
    target.target.pixels.deinit()
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'tree measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

// Choices scene (7): Ui::select of 1,000 options, real open click + option hover.
pub fn bench_runner_measure_select_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene != 7 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true
    var spec = bench_scene(scene)
    var target = core.offscreen_new(800.0 as f32, 600.0 as f32, 2.0 as f32)
    var system = target.font_system
    if !system.ok {
        out.failure = 'no platform font for select options'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[system.primary_slot(render.FONT_KIND_UI, 0)].files[0].path
    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var state = bench_select_state_new()
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, 800.0 as f32, 600.0 as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        bench_runner_apply_select_input(&runner, &state, scene, i)
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during select measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn {
            ok = false
            out.failure = 'select Ui build/layout or software paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    out.selected_index = state.value
    out.popup_open = bench_select_open(&runner)
    out.drew_pixels = bench_runner_has_painted_pixels(&target.target)
    bench_select_state_deinit(&state)
    target.target.pixels.deinit()
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'select measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

// Cards scenes (12, 13): 200 cards with surface background, rounded 6 and
// theme shadow (blur 12, offset 2) inside a real ui_core scroll column.
pub fn bench_runner_measure_cards_scene(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    var out = bench_runner_empty_measurement('not run')
    if scene != 12 && scene != 13 {
        out.failure = bench_runner_scene_blocker(scene)
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if warmup < 0 || timed_frames <= 0 {
        out.failure = 'invalid warmup/timed frame counts'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    if !bench_runner_timer_ready() {
        out.failure = 'monotonic clock unavailable'
        out.result = bench_result_unmeasured(out.failure)
        return out
    }
    out.timer_ok = true
    var spec = bench_scene(scene)
    var target = core.offscreen_new(spec.width as f32, spec.height as f32, 2.0 as f32)
    var system = target.font_system
    if !system.ok {
        out.failure = 'no platform font for cards'
        out.result = bench_result_unmeasured(out.failure)
        target.target.pixels.deinit()
        return out
    }
    out.font_path = system.slots[system.primary_slot(render.FONT_KIND_UI, 0)].files[0].path
    var is_macos = core.platform_native_backend_name() == 'appkit-dynamic'
    var theme = core.theme_light(is_macos)
    var state = bench_cards_state_new()
    var app = core.app_runner_app_for(&state)
    var runner = core.app_runner_new_theme(app, spec.width as f32, spec.height as f32, theme)
    runner.start()
    bench_runner_phases_start(&runner)
    var samples = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var total = warmup + timed_frames
    var i = 0
    var ok = true
    for i < total {
        var now = (bench_frame_refresh_us(i) as f64) / 1000000.0
        bench_runner_apply_list_input(&runner, scene, i)
        if i == warmup { bench_runner_phases_reset() }
        var t0 = bench_clock_now_ns()
        var frame = target.frame(&runner, now)
        var t1 = bench_clock_now_ns()
        if t0 == 0 as u64 || t1 == 0 as u64 || t1 < t0 {
            ok = false
            out.failure = 'high-resolution clock stopped during cards measurement'
            break
        }
        if !runner.last_build_ok || !frame.drawn {
            ok = false
            out.failure = 'cards Ui build/layout or software paint failed'
            break
        }
        if target.target.last_skipped {
            out.skipped_frames += 1
        } else if target.target.last_partial {
            out.partial_frames += 1
        } else {
            out.full_frames += 1
        }
        bench_frame_dump(scene, i, &target)
        if i >= warmup {
            var ms = ((t1 - t0) as f64) / 1000000.0
            samples.push(ms)
        }
        i += 1
    }
    out.total_frames = i
    out.ui_calls = state.ui_calls
    out.width = target.snapshot_width()
    out.height = target.snapshot_height()
    out.layout_scale = runner.ui.layout_scale
    out.scroll_offset = state.last_offset
    out.drew_pixels = bench_runner_has_painted_pixels(&target.target)
    target.target.pixels.deinit()
    if !ok {
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    if i != total || samples.len() != timed_frames {
        out.failure = 'cards measurement loop did not collect the requested timed frames'
        out.result = bench_result_unmeasured(out.failure)
        samples.deinit()
        return out
    }
    out.timed_frames = samples.len()
    var res = bench_result_from_samples(samples)
    samples.deinit()
    out.result = res
    out.failure = ''
    return out
}

pub fn bench_runner_measure_scene_with(int scene, int warmup, int timed_frames):bench_hello_measurement_t {
    if scene >= 0 && scene <= 3 {
        return bench_runner_measure_hello_scene(scene, warmup, timed_frames)
    }
    if scene == 5 || scene == 9 || scene == 10 || scene == 11 {
        return bench_runner_measure_list_scene(scene, warmup, timed_frames)
    }
    if scene == 8 {
        return bench_runner_measure_notes_scene(scene, warmup, timed_frames)
    }
    if scene == 4 {
        return bench_runner_measure_arabic_scene(scene, warmup, timed_frames)
    }
    if scene == 7 {
        return bench_runner_measure_select_scene(scene, warmup, timed_frames)
    }
    if scene == 6 {
        return bench_runner_measure_tree_scene(scene, warmup, timed_frames)
    }
    if scene == 12 || scene == 13 {
        return bench_runner_measure_cards_scene(scene, warmup, timed_frames)
    }
    var reason = bench_runner_scene_blocker(scene)
    return bench_runner_empty_measurement(reason)
}

pub fn bench_runner_measure_scene(int scene):bench_hello_measurement_t {
    return bench_runner_measure_scene_with(scene, BENCH_WARMUP, BENCH_FRAMES)
}

// One result per scenario id: wired scenes are actually measured when their
// loop succeeds; remaining scenes are explicit unmeasured blocker rows.
pub fn bench_runner_run_all():vec<bench_result_t> {
    var empty = bench_result_unmeasured('')
    var results = vec<bench_result_t>.alloc(&ac.heap, empty, 0)
    var i = 0
    for i < bench_scene_count() {
        var m = bench_runner_measure_scene(i)
        results.push(m.result)
        i += 1
    }
    return results
}
