import cpui.core as core
import cpui.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn dark_pixels(r.renderer_software_t rr, r.rect_t rect):int {
    var count = 0
    var x = rect.x as int
    var y = rect.y as int
    var right = rect.right() as int
    var bottom = rect.bottom() as int
    for y < bottom {
        for x < right {
            var pixel = rr.pixel_at(x, y)
            if ((pixel >> 16) & 255) < 80 && ((pixel >> 8) & 255) < 80 && (pixel & 255) < 80 { count += 1 }
            x += 1
        }
        x = rect.x as int
        y += 1
    }
    return count
}

fn check_animation(ptr<core.app_runner_native_t> native):f32 {
    var index = 0
    for index < native.runner.ui.elements.len() {
        var element = native.runner.ui.elements[index]
        if element.kind == core.UI_CORE_CONTENT_CHECK {
            var rect = native.runner.ui.tree.nodes[index].rect
            var pixel = native.renderer.pixel_at(rect.x as int + 3, rect.y as int + 3)
            var ink = core.paint_ink_of(native.runner.ui.theme)
            var fill = core.paint_choice_fill(ink, element.check_checked, element.check_hover)
            check(pixel == fill.argb(), 'checkbox fill matches the current animation frame')
            if element.check_checked == 1.0 {
                var mark = native.renderer.pixel_at((rect.x + rect.w * 0.44) as int, (rect.y + rect.h * 0.67) as int)
                check(((mark >> 16) & 255) > 180, 'checked tick has light foreground pixels')
            }
            return element.check_checked
        }
        index += 1
    }
    return -1.0 as f32
}

fn dims_path_suffix(string name):string {
    if core.platform_native_backend_name() == 'win32-user32' {
        if name == 'dims' { return 'Z:/Desktop/cpui-win-test/app_loop_dims.txt' }
        if name == 'png' { return 'Z:/Desktop/cpui-win-test/app_loop_snapshot.png' }
        return 'Z:/Desktop/cpui-win-test/example_dims.txt'
    }
    if name == 'dims' { return 'build/app_loop_dims.txt' }
    if name == 'png' { return 'build/app_loop_snapshot.png' }
    return 'build/example_dims.txt'
}

fn test_example_entry() {
    var path = dims_path_suffix('example')
    var ex = core.cpui_run_example(path, 4, 240.0 as f32, 160.0 as f32, false)
    var wrote = false
    if ex.wrote_dims { wrote = true }
    var woke = false
    if ex.woke { woke = true }
    check(ex.frames >= 3 && ex.ui_calls >= 3, 'cpui_run_example runs several painted frames')
    check(ex.width == 240 as u32 && ex.height == 160 as u32, 'cpui_run_example snapshot dimensions')
    check(woke, 'example wake timer reaches frame output')
    check(wrote, 'cpui_run_example writes snapshot dimensions file')
}

fn test_native_event_flow() {
    var s = core.example_app_state_t{}
    var app = core.example_app_new(&s as anyptr)
    var nat = core.app_runner_native_new(app, 240.0 as f32, 160.0 as f32, false)
    nat.runner.start()
    var out0 = nat.step(0.0)
    check(s.ui_calls >= 1 && s.button_id != 0 && s.checkbox_id != 0, 'example Ui declares button and checkbox')
    var snap0 = nat.snapshot()
    check(snap0.width == 240 && snap0.height == 160, 'initial software snapshot dimensions')
    var has_wake0 = false
    if out0.has_wake { has_wake0 = true }
    check(has_wake0 && out0.wake == 25.0, 'example schedules wake at 25 seconds')
    var br = nat.runner.ui.rect_of(s.button_id)
    var cr = nat.runner.ui.rect_of(s.checkbox_id)
    check(dark_pixels(nat.renderer, r.rect_new(0.0 as f32, 0.0 as f32, 220.0 as f32, 32.0 as f32)) > 0, 'native app frame paints title glyph pixels')
    check(dark_pixels(nat.renderer, br[1]) > 0, 'native app frame paints button label glyph pixels')
    check(dark_pixels(nat.renderer, cr[1]) > 0, 'native app frame paints checkbox label glyph pixels')
    var bx = br[1].x + (br[1].w / 2.0 as f32)
    var by = br[1].y + (br[1].h / 2.0 as f32)
    var cx = cr[1].x + (cr[1].w / 2.0 as f32)
    var cy = cr[1].y + (cr[1].h / 2.0 as f32)
    var win32 = false
    if core.platform_native_backend_name() == 'win32-user32' { win32 = true }
    var now = 0.0
    var step = (1.0 as f64) / (60.0 as f64)

    if win32 && nat.has_window {
        // Real posted Win32 messages -> platform pump -> normalized event ->
        // Context input -> Ui button/checkbox state.
        check(nat.post_win32_message(0x0200 as u32, 0 as u64, ((by as i64) << 16) | (bx as i64 & 0xFFFF)), 'post mouse move to button')
        now = 25.0
        nat.step(now)
        check(nat.runner.ui.ctx.has_hot && nat.runner.ui.ctx.hot == s.button_id, 'posted move hovers button after wake jump')
        check(nat.post_win32_message(0x0201 as u32, 1 as u64, ((by as i64) << 16) | (bx as i64 & 0xFFFF)), 'post button down')
        now = now + step
        nat.step(now)
        check(nat.post_win32_message(0x0202 as u32, 0 as u64, ((by as i64) << 16) | (bx as i64 & 0xFFFF)), 'post button up')
        now = now + step
        nat.step(now)
        check(s.clicks == 1, 'posted Win32 click increments example button')
        check(nat.post_win32_message(0x0200 as u32, 0 as u64, ((cy as i64) << 16) | (cx as i64 & 0xFFFF)), 'post move to checkbox')
        now = now + step
        nat.step(now)
        check(nat.post_win32_message(0x0201 as u32, 1 as u64, ((cy as i64) << 16) | (cx as i64 & 0xFFFF)), 'post checkbox down')
        now = now + step
        nat.step(now)
        check(nat.post_win32_message(0x0202 as u32, 0 as u64, ((cy as i64) << 16) | (cx as i64 & 0xFFFF)), 'post checkbox up')
        now = now + step
        nat.step(now)
        check(s.toggles == 1 && s.checked, 'posted Win32 click toggles example checkbox')
        // Real posted WM_SIZE resizes the loop's layout and software target.
        check(nat.post_win32_message(0x0005 as u32, 0 as u64, ((180 as i64) << 16) | 280), 'post WM_SIZE')
        now = now + step
        nat.step(now)
    } else {
        // Non-Win32 synthetic normalized events exercise the same mapping.
        var e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, a: bx as i32, b: by as i32}
        nat.apply_event(e)
        now = 25.0
        nat.step(now)
        check(nat.runner.ui.ctx.has_hot && nat.runner.ui.ctx.hot == s.button_id, 'synthetic move hovers button after wake jump')
        e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN, a: bx as i32, b: by as i32}
        nat.apply_event(e)
        now = now + step
        nat.step(now)
        e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_UP, a: bx as i32, b: by as i32}
        nat.apply_event(e)
        now = now + step
        nat.step(now)
        check(s.clicks == 1, 'synthetic click increments example button')
        e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_MOVE, a: cx as i32, b: cy as i32}
        nat.apply_event(e)
        now = now + step
        nat.step(now)
        e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN, a: cx as i32, b: cy as i32}
        nat.apply_event(e)
        now = now + step
        nat.step(now)
        e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_MOUSE_UP, a: cx as i32, b: cy as i32}
        nat.apply_event(e)
        now = now + step
        nat.step(now)
        check(s.toggles == 1 && s.checked, 'synthetic click toggles example checkbox')
        e = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_RESIZE, a: 280, b: 180}
        nat.apply_event(e)
        now = now + step
        nat.step(now)
    }
    check(nat.runner.ui.ctx.last_time == 25.0 || nat.runner.ui.ctx.last_time > 25.0, 'wake timer advanced frame clock')
    var anim = check_animation(&nat)
    check(anim > 0.0 && anim <= 1.0, 'checked transition advances through resize')
    var tick = 0
    for tick < 12 {
        now += step
        nat.step(now)
        var next = check_animation(&nat)
        check(next >= anim && next <= 1.0, 'checked transition never reverses')
        anim = next
        tick += 1
    }
    check(anim == 1.0 && s.checked && s.toggles == 1, 'checkbox settles in the checked state')
    check(nat.renderer.last_skipped && nat.runner.last_output.drawn && nat.runner.last_output.damaged == 0.0, 'settled checkbox retains a successful frame without painting')
    var snap1 = nat.snapshot()
    check(snap1.width == 280 && snap1.height == 180, 'resize grows software snapshot after loop frames')
    var dims_ok = core.app_runner_write_snapshot_dims(dims_path_suffix('dims'), snap1.width, snap1.height)
    check(dims_ok, 'native app loop writes snapshot dimensions')
    var png_ok = core.app_runner_write_snapshot_png(dims_path_suffix('png'), &nat.renderer)
    check(png_ok, 'native app loop writes snapshot png')
    println('SNAPSHOT_DIMENSIONS', snap1.width, snap1.height)
    // A few more painted frames, then close through the platform close path.
    var more = nat.run_for(now, step, 3)
    check(more == 3 && nat.frames_stepped > 3, 'run_for paints a few more frames')
    if win32 && nat.has_window {
        check(nat.post_win32_message(0x0010 as u32, 0 as u64, 0 as i64), 'post WM_CLOSE')
    } else {
        var close_ev = core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_CLOSE}
        nat.apply_event(close_ev)
    }
    var closer = nat.step(now + step)
    check(!nat.runner.window_open, 'platform close closes the native runner')
    nat.close_native_window()
}

pub type content_state_t = struct {
    core.app_runner_app_t example
    core.bitmap_t image
    // The radio's group value: 1 selects it.
    int choice
    string label
}

fn content_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var content = state as ptr<content_state_t>
    var scroll = (*ui).scroll().style(core.style_column().w_px(230.0).h_px(150.0)).scrollbar(core.SCROLLBAR_NEVER)
    (*ui).container_begin(scroll)
    var example = content.example
    example.ui_fn(example.state, ui, requests)
    var image = (*ui).image(content.image).size(core.sizing_fixed(8.0), core.sizing_fixed(4.0))
    (*ui).image_place(image)
    (*ui).radio(&content.choice, 1, 'Choice').show()
    ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        t.text(content.label)
    }).show()
    (*ui).leaf(core.style_default().w_px(1.0).h_px(100.0), 0.0, 0.0, core.ui_core_content_box())
    (*ui).container_end()
}

fn content_rect(ptr<core.app_runner_native_t> native, int kind):r.rect_t {
    var index = 0
    for index < native.runner.ui.elements.len() {
        if native.runner.ui.elements[index].kind == kind { return native.runner.ui.tree.nodes[index].rect }
        index += 1
    }
    return r.rect_t{}
}

fn matches_full_paint(ptr<core.app_runner_native_t> native):bool {
    var full = r.renderer_software_unhinted(native.runner.width, native.runner.height, native.runner.scale, native.runner.ui.theme.background)
    full.glyphs.use_platform_hinting()
    core.paint_ui_to_software_system(&full, &native.runner.ui, &native.font_system, 4)
    var equal = full.pixels.len() == native.renderer.pixels.len()
    var index = 0
    for equal && index < full.pixels.len() {
        if full.pixels[index] != native.renderer.pixels[index] { equal = false }
        index += 1
    }
    full.pixels.deinit()
    return equal
}

fn test_content_frames() {
    [u8; 8] rgba = [255, 0, 0, 255, 0, 255, 0, 255]
    var bitmap = core.bitmap_from_rgba(2, 1, &rgba[0] as anyptr, 8)
    var base = core.example_app_state_t{}
    var state = content_state_t{example: core.example_app_new(&base as anyptr), image: bitmap.bitmap, label: 'WWWW'}
    var app = core.app_runner_app_new(&state as anyptr, content_ui as core.app_runner_ui_fn_t)
    var native = core.app_runner_native_new(app, 240.0, 180.0, false)
    native.runner.start()
    native.step(0.0)
    var image = content_rect(&native, core.UI_CORE_CONTENT_IMAGE)
    var radio = content_rect(&native, core.UI_CORE_CONTENT_RADIO)
    var rich = content_rect(&native, core.UI_CORE_CONTENT_RICH)
    var left = native.renderer.pixel_at(image.x as int, image.y as int)
    var right = native.renderer.pixel_at((image.right() as int) - 1, image.y as int)
    check(image.w == 8.0 && left == 0xffff0000 && right == 0xff00ff00, 'native app paints both image colors')
    var wide = dark_pixels(native.renderer, rich)
    check(wide > 0, 'native app paints rich text glyphs')
    check(matches_full_paint(&native), 'initial composite matches full paint')
    native.step(0.016667)
    state.label = 'iiii'
    var changed = native.step(0.033333)
    var narrow = dark_pixels(native.renderer, rich)
    check(changed.drawn && changed.damaged > 0.0 && narrow > 0 && narrow < wide, 'equal byte count rich edit changes glyph pixels')
    check(matches_full_paint(&native), 'rich edit removes old ink exactly')
    state.choice = 1
    var tick = 0
    for tick < 14 {
        native.step(0.05 + (tick as f64) / 60.0)
        tick += 1
    }
    var accent = native.renderer.pixel_at((radio.x + 2.0) as int, (radio.y + radio.h / 2.0) as int)
    check(radio.w > 0.0 && accent == native.runner.ui.theme.accent.argb(), 'radio selection paints the accent circle')
    check(matches_full_paint(&native), 'radio change matches full paint')
    var area = native.runner.ui.scroll_areas[0].id
    native.runner.ui.scroll_to(area, 12.0)
    var scrolled = native.step(0.35)
    check(scrolled.drawn && content_rect(&native, core.UI_CORE_CONTENT_IMAGE).y < image.y && matches_full_paint(&native), 'scrolled content matches full paint')
    native.apply_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_RESIZE, a: 280, b: 200})
    var resized = native.step(0.4)
    check(resized.drawn && native.renderer.width == 280 && matches_full_paint(&native), 'resized content matches full paint')
    native.close_native_window()
}

fn main() {
    test_example_entry()
    test_native_event_flow()
    test_content_frames()
    println('app_loop tests:', g_pass, 'passed,', g_fail, 'failed')
}
