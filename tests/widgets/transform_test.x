import allocator as ac
import cpui.src.core
import cpui.src.render as r

// Container::scale / Container::translate (cpui ui/container.rs): the two layout tests of
// crates/cpui/src/layout/tests.rs and the parts of tests/integration/transform.rs that the nax
// harness covers (layout, painting, partial redraws, pointer and keys, drags, focus, scrolling,
// popups, the composed subtree scale and sanitized inputs), driven as the Rust harness drives them.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn same(r.rect_t a, f32 x, f32 y, f32 w, f32 h):bool {
    return a.x == x && a.y == y && a.w == w && a.h == h
}

// ---------------------------------------------------------------------------
// Harness: an app in a window, driven by pointer and key events
// ---------------------------------------------------------------------------

f64 g_now = 1.0
core.frame_output_t g_out = core.frame_output_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    g_out = runner.run_frame(g_now)
}

fn settle(ptr<core.app_runner_t> runner) {
    var i = 0
    for i < 4 {
        frame(runner)
        i += 1
    }
}

fn sized(anyptr state, core.app_runner_ui_fn_t ui, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    frame(&runner)
    frame(&runner)
    return runner
}

fn window(anyptr state, core.app_runner_ui_fn_t ui):core.app_runner_t {
    return sized(state, ui, 400.0, 300.0)
}

fn find(ptr<core.app_runner_t> runner, int role, string label):core.access_tree_node_t {
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && (label.len() == 0 || (tree.nodes[i].has_label && tree.nodes[i].label == label)) {
            return tree.nodes[i]
        }
        i += 1
    }
    return core.access_tree_node_t{}
}

fn has(ptr<core.app_runner_t> runner, int role, string label):bool {
    return find(runner, role, label).role == role
}

fn center(core.access_tree_node_t node):(f32, f32) {
    return (node.bounds.x + node.bounds.w / 2.0, node.bounds.y + node.bounds.h / 2.0)
}

fn move_to(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    frame(runner)
}

fn press_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
}

fn release_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    press_at(runner, x, y)
    release_at(runner, x, y)
}

fn click(ptr<core.app_runner_t> runner, int role, string label) {
    var c = center(find(runner, role, label))
    click_at(runner, c[0], c[1])
}

fn drag_at(ptr<core.app_runner_t> runner, f32 x0, f32 y0, f32 x1, f32 y1) {
    press_at(runner, x0, y0)
    move_to(runner, (x0 + x1) / 2.0, (y0 + y1) / 2.0)
    move_to(runner, x1, y1)
    release_at(runner, x1, y1)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

fn pixel(ptr<r.renderer_software_t> rr, int x, int y):u32 {
    return rr.pixel_at(x, y) & (0x00ffffff as u32)
}

fn same_pixels(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn abs_style(f32 left, f32 top):core.style_t {
    return core.style_column().set_absolute().left(left).top(top)
}

fn width(f32 w):core.sizing_t {
    return core.sizing_fixed(w)
}

// ---------------------------------------------------------------------------
// crates/cpui/src/layout/tests.rs
// ---------------------------------------------------------------------------

fn fixed(f32 w, f32 h):core.style_t {
    return core.style_default().w_px(w).h_px(h)
}

fn transform(f32 scale, f32 x, f32 y):core.layout_transform_t {
    return core.layout_transform_t{scale: scale, x: x, y: y}
}

fn scaled_and_translated_containers_size_and_transform_their_children() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_column().w_px(400.0).h_px(300.0).items_start())
    // Content-sized scaled row: two 40x20 children with gap 10 -> 90x20 local, 45x10 in parent.
    var s = core.style_row()
    s.gap = 10.0
    var fit_box = t.open(s.p(5.0))
    t.set_child_transform(fit_box, transform(0.5, 12.0, -4.0))
    var a = t.leaf(fixed(40.0, 20.0), 0.0, 0.0)
    var b = t.leaf(fixed(40.0, 20.0), 0.0, 0.0)
    // Absolute children are placed against the container's own box, padding excluded and
    // `translate` included, although the box itself is not transformed.
    var badge = t.leaf(fixed(10.0, 10.0).set_absolute().right(0.0).bottom(0.0), 0.0, 0.0)
    t.close()
    // Fixed viewport scaled by 0.5 gives its children 2x the local room.
    var view = t.open(core.style_row().w_px(200.0).h_px(100.0))
    t.set_child_transform(view, transform(0.5, 20.0, 10.0))
    var fill = t.leaf(core.style_default().w_fill().h_fill(), 0.0, 0.0)
    var abs = t.leaf(fixed(60.0, 30.0).set_absolute().left(100.0).top(40.0), 0.0, 0.0)
    // A float inside escapes the transform and stays in window space.
    var floating = t.open_float(fixed(50.0, 20.0), core.place_at(10.0, 15.0))
    t.close()
    t.close()
    t.close()
    t.layout()

    check(same(t.nodes[root].rect, 0.0, 0.0, 400.0, 300.0), 'layout: root')
    // Padding stays unscaled: 90 * 0.5 + 10 = 55 wide, 20 * 0.5 + 10 = 20 tall.
    check(same(t.nodes[fit_box].rect, 0.0, 0.0, 55.0, 20.0), 'layout: a scaled content-sized row fits its scaled children')
    check(same(t.window_rect(a as int), 17.0, 1.0, 20.0, 10.0), 'layout: content origin + translate + local * scale')
    check(same(t.window_rect(b as int), 42.0, 1.0, 20.0, 10.0), 'layout: second child at local x=50')
    check(same(t.window_rect(badge as int), 62.0, 11.0, 5.0, 5.0), 'layout: pinned to the bottom-right corner, moved by translate')
    check(same(t.nodes[view].rect, 0.0, 20.0, 200.0, 100.0), 'layout: the viewport sits below')
    check(same(t.nodes[fill].rect, 0.0, 0.0, 400.0, 200.0), 'layout: a filling child gets 1 / scale the room')
    check(same(t.window_rect(fill as int), 20.0, 30.0, 200.0, 100.0), 'layout: which maps back to the viewport')
    check(same(t.window_rect(abs as int), 70.0, 50.0, 30.0, 15.0), 'layout: an absolute child in local space')
    check(t.transform_of(floating as int).is_identity(), 'layout: a float escapes to identity')
    check(same(t.window_rect(floating as int), 10.0, 15.0, 50.0, 20.0), 'layout: at window coordinates')
}

fn nested_child_transforms_compose_and_sanitize_inputs() {
    check(core.layout_sanitize_scale(0.0) == 1.0, 'sanitize: 0 scale')
    check(core.layout_sanitize_scale(-2.0) == 1.0, 'sanitize: negative scale')
    var zero = 0.0 as f32
    check(core.layout_sanitize_scale(zero / zero) == 1.0, 'sanitize: NaN scale')
    check(core.layout_sanitize_scale(1.0 / zero) == 1.0, 'sanitize: infinite scale')
    check(core.layout_sanitize_scale(0.001) == core.layout_min_scale(), 'sanitize: tiny scale')
    check(core.layout_sanitize_scale(100.0) == core.layout_max_scale(), 'sanitize: huge scale')
    check(core.layout_sanitize_translate(zero / zero) == 0.0, 'sanitize: NaN translate')
    check(core.layout_sanitize_translate(-1.0 / zero) == 0.0, 'sanitize: infinite translate')

    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(400.0).h_px(300.0).items_start())
    var outer = t.open(core.style_stack().w_px(200.0).h_px(200.0))
    t.set_child_transform(outer, transform(0.5, 40.0, 20.0))
    var inner = t.open(core.style_column().set_absolute().left(20.0).top(10.0))
    t.set_child_transform(inner, transform(2.0, 6.0, 4.0))
    var leaf = t.leaf(fixed(30.0, 12.0), 0.0, 0.0)
    t.close()
    t.close()
    t.close()
    t.layout()
    // Inner at local (20, 10) -> (50, 25); its translate (6, 4) in outer-local space -> (53, 27);
    // the effective scale is 0.5 * 2 = 1.
    check(same(t.window_rect(leaf as int), 53.0, 27.0, 30.0, 12.0), 'layout: nested transforms compose')
}

// ---------------------------------------------------------------------------
// tests/integration/transform.rs
// ---------------------------------------------------------------------------

type box_app_t = struct {
    f32 scale
    f32 pan_x
    f32 pan_y
    r.color_t fill
}

fn box_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<box_app_t>
    var c = ui.stack().style(core.style_stack().fill().overflow_hidden()).scale(s.scale).translate(s.pan_x, s.pan_y)
    c.children(fn(ptr<core.ui_core_t> ui) {
        ui.container_begin(ui.row().style(core.style_row().set_absolute().left(20.0).top(10.0).w_px(80.0).h_px(40.0).bg(s.fill)))
        ui.container_end()
    })
}

fn scaled_and_translated_painting_matches_transformed_bounds() {
    var s = box_app_t{scale: 0.5, pan_x: 50.0, pan_y: 30.0, fill: r.color_hex(0x2563eb)}
    var h = sized(&s as anyptr, box_ui as core.app_runner_ui_fn_t, 300.0, 200.0)
    var rr = r.renderer_software_new(300.0, 200.0, 1.0, r.color_hex(0x101010))
    core.paint_ui_to_software(&rr, &h.ui)
    var expected = 0x2563eb as u32
    // Local (20, 10, 80, 40) at scale 0.5 + pan (50, 30) -> window (60, 35, 40, 20).
    check(pixel(&rr, 60, 35) == expected, 'paint: top-left of the scaled box')
    check(pixel(&rr, 99, 54) == expected, 'paint: bottom-right of the scaled box')
    check(pixel(&rr, 59, 45) != expected, 'paint: left of it')
    check(pixel(&rr, 100, 45) != expected, 'paint: right of it')
    check(pixel(&rr, 30, 20) != expected, 'paint: not at the unscaled place')

    // Zoom to 2x and pan so part is clipped at the viewport's right edge.
    s.scale = 2.0
    s.pan_x = 220.0
    s.pan_y = 10.0
    frame(&h)
    core.paint_ui_to_software(&rr, &h.ui)
    check(pixel(&rr, 260, 30) == expected, 'paint: zoomed top-left')
    check(pixel(&rr, 299, 109) == expected, 'paint: zoomed, clipped at the right edge')
    check(pixel(&rr, 259, 50) != expected, 'paint: zoomed, left of it')
    check(pixel(&rr, 70, 45) != expected, 'paint: zoomed, not at the old place')
}

type graph_t = struct {
    f32 scale
    f32 pan_x
    f32 pan_y
    f64 value
}

fn graph_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<graph_t>
    var c = ui.stack().style(core.style_stack().fill().overflow_hidden()).scale(s.scale).translate(s.pan_x, s.pan_y)
    c.children(fn(ptr<core.ui_core_t> ui) {
        var card = ui.card()
        card.style_value = card.style_value.set_absolute().left(20.0).top(20.0).w_px(180.0)
        card.children(fn(ptr<core.ui_core_t> ui) {
            ui.heading('Node').show()
            ui.slider_mut(&s.value, 0.0, 1.0, false).show()
            var strip = ui.row().h_px(24.0).rounded(6.0).bg(r.color_hex(0xeeeeee))
            strip.style_value.clip = true
            strip.children(fn(ptr<core.ui_core_t> ui) {
                ui.button('Apply').show()
            })
        })
    })
}

fn partial_redraws_during_zoom_and_pan_match_full_frames() {
    var s = graph_t{scale: 1.0, value: 0.25}
    var h = sized(&s as anyptr, graph_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var rr = r.renderer_software_new(400.0, 300.0, 1.0, r.color_hex(0xffffff))
    var full = r.renderer_software_new(400.0, 300.0, 1.0, r.color_hex(0xffffff))
    core.paint_runner_to_software(&rr, &h)
    [f32; 5] scales = [1.0, 0.5, 0.5, 1.75, 0.25]
    [f32; 5] pans_x = [0.0, 40.0, 85.5, -10.0, 100.0]
    [f32; 5] pans_y = [0.0, 30.0, 12.25, 5.0, 60.0]
    [f64; 5] values = [0.25, 0.25, 0.6, 0.9, 0.1]
    var i = 0
    for i < 5 {
        s.scale = scales[i]
        s.pan_x = pans_x[i]
        s.pan_y = pans_y[i]
        s.value = values[i]
        frame(&h)
        core.paint_runner_to_software(&rr, &h)
        core.paint_ui_to_software(&full, &h.ui)
        check(same_pixels(rr.pixels, full.pixels), 'partial frame matches the full frame while zooming and panning')
        i += 1
    }
}

type click_app_t = struct {
    f32 scale
    f32 pan_x
    f32 pan_y
    int clicks
    bool hovered
    r.rect_t button_rect
}

fn click_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<click_app_t>
    var c = ui.stack().style(core.style_stack().fill().overflow_hidden()).scale(s.scale).translate(s.pan_x, s.pan_y)
    c.children(fn(ptr<core.ui_core_t> ui) {
        ui.column().style(abs_style(40.0, 20.0)).children(fn(ptr<core.ui_core_t> ui) {
            var btn = ui.button('Trigger').w(width(120.0)).response()
            s.button_rect = btn.last_rect
            s.hovered = btn.hovered
            if btn.clicked { s.clicks += 1 }
        })
    })
}

fn pointer_hit_testing_hover_and_clicks_follow_scale_and_translate() {
    var s = click_app_t{scale: 0.5, pan_x: 100.0, pan_y: 60.0}
    var h = window(&s as anyptr, click_app_ui as core.app_runner_ui_fn_t)
    // Button is at local (40, 20), width 120 -> window (120, 70), width 60.
    var rect = s.button_rect
    check(rect.x == 120.0 && rect.y == 70.0 && rect.w == 60.0, 'pointer: the response rect is in the window')
    click_at(&h, 60.0, 30.0)
    check(s.clicks == 0, 'pointer: the unscaled place does not hit')
    move_to(&h, rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
    check(s.hovered, 'pointer: hovering the transformed center hovers')
    click(&h, core.ACCESS_ROLE_BUTTON, 'Trigger')
    check(s.clicks == 1, 'pointer: a click by the access bounds hits')
    [f32; 2] scales = [0.25, 2.0]
    [f32; 2] xs = [150.0, -40.0]
    [f32; 2] ys = [120.0, 10.0]
    var i = 0
    for i < 2 {
        s.scale = scales[i]
        s.pan_x = xs[i]
        s.pan_y = ys[i]
        frame(&h)
        var before = s.clicks
        click(&h, core.ACCESS_ROLE_BUTTON, 'Trigger')
        check(s.clicks == before + 1, 'pointer: clicks at 25% and 200%')
        i += 1
    }
}

type node_app_t = struct {
    f32 scale
    bool hovered
    int clicks
    f64 value
}

fn node_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<node_app_t>
    ui.row().children(fn(ptr<core.ui_core_t> ui) {
        // The container's own padding stays in parent coordinates; children and gap scale.
        ui.column().scale(s.scale).p(4.0).gap(6.0).children(fn(ptr<core.ui_core_t> ui) {
            var button = ui.button('Run').w(width(100.0)).response()
            s.hovered = button.hovered
            if s.hovered { ui.ctx.cursor = core.CURSOR_POINTER }
            if button.clicked { s.clicks += 1 }
            ui.slider_mut(&s.value, 0.0, 100.0, true).w(width(100.0)).show()
        })
        ui.button('Next').w(width(60.0)).show()
    })
}

fn scaling_moves_siblings_and_hit_targets_and_keeps_focus() {
    var s = node_app_t{scale: 2.0}
    var h = window(&s as anyptr, node_app_ui as core.app_runner_ui_fn_t)
    var run = find(&h, core.ACCESS_ROLE_BUTTON, 'Run')
    var rb = run.bounds
    check(rb.x == 4.0 && rb.w == 200.0, 'siblings: the scaled button')
    check(find(&h, core.ACCESS_ROLE_BUTTON, 'Next').bounds.x == 208.0, 'siblings: the next sibling moves')
    var slider = find(&h, core.ACCESS_ROLE_SLIDER, '').bounds
    check(slider.y == rb.y + rb.h + 12.0 && slider.h == 32.0, 'siblings: the gap scales')
    var at_x = rb.x + rb.w - 5.0
    var at_y = rb.y + rb.h / 2.0
    move_to(&h, at_x, at_y)
    check(g_out.cursor == core.CURSOR_POINTER && s.hovered, 'siblings: hovering the scaled edge')
    click_at(&h, at_x, at_y)
    check(s.clicks == 1, 'siblings: clicking the scaled edge')

    s.scale = 0.25
    settle(&h)
    check(find(&h, core.ACCESS_ROLE_BUTTON, 'Run').bounds.w == 25.0, 'siblings: shrunk')
    check(find(&h, core.ACCESS_ROLE_BUTTON, 'Next').bounds.x == 33.0, 'siblings: the next sibling follows')
    check(!s.hovered, 'siblings: the pointer is no longer over it')
    check(h.ui.ctx.focus.focus_set && h.ui.ctx.focus.focus == run.id, 'siblings: the focus stays')
    key(&h, core.KEY_SPACE)
    check(s.clicks == 2, 'siblings: Space presses the focused button')
    key(&h, core.KEY_TAB)
    check(h.ui.ctx.focus.focus == find(&h, core.ACCESS_ROLE_SLIDER, '').id, 'siblings: Tab reaches the slider')
    click_at(&h, at_x, at_y)
    check(s.clicks == 2, 'siblings: the old place no longer hits')
}

type slider_node_t = struct {
    f64 value
}

fn slider_node_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<slider_node_t>
    ui.column().scale(2.0).p(4.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.slider_mut(&s.value, 0.0, 100.0, true).w(width(100.0)).show()
    })
}

fn dragging_uses_the_scaled_thumb_and_keeps_capture_outside() {
    var s = slider_node_t{}
    var h = window(&s as anyptr, slider_node_ui as core.app_runner_ui_fn_t)
    var slider = find(&h, core.ACCESS_ROLE_SLIDER, '')
    // The thumb radius is 8 local -> 16 window at 2x; the track is (100 - 16) * 2 = 168 wide.
    var x = slider.bounds.x + 16.0
    var y = center(slider)[1]
    press_at(&h, x, y)
    move_to(&h, x + 42.0, y)
    check(s.value == 25.0, 'slider: a quarter of the scaled track')
    move_to(&h, x + 210.0, y)
    check(s.value == 100.0, 'slider: past the end')
    release_at(&h, x + 210.0, y)
    move_to(&h, x, y)
    check(s.value == 100.0, 'slider: a move after the release changes nothing')
}

type node_input_t = struct {
    f32 scale
    f32 pan_x
    f32 pan_y
    f64 gain
    string name
    r.rect_t slider_rect
    r.rect_t input_rect
}

fn node_input_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<node_input_t>
    var c = ui.stack().style(core.style_stack().fill().overflow_hidden()).scale(s.scale).translate(s.pan_x, s.pan_y)
    c.children(fn(ptr<core.ui_core_t> ui) {
        var card = ui.card().gap(8.0)
        card.style_value = card.style_value.set_absolute().left(20.0).top(20.0).w_px(200.0)
        card.children(fn(ptr<core.ui_core_t> ui) {
            s.slider_rect = ui.slider_mut(&s.gain, 0.0, 100.0, false).w(width(160.0)).response().last_rect
            s.input_rect = ui.text_input(&s.name).w_px(160.0).placeholder('Label').response().last_rect
        })
    })
}

fn slider_text_input_ime_and_cursor_work_inside_transformed_subtree() {
    var s = node_input_t{scale: 0.5, pan_x: 60.0, pan_y: 40.0, name: 'abc'}
    var h = sized(&s as anyptr, node_input_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var sr = s.slider_rect
    check(sr.w == 80.0, 'input: the slider is scaled')
    var sy = sr.y + sr.h / 2.0
    drag_at(&h, sr.x + 4.0, sy, sr.x + sr.w / 2.0, sy)
    check(s.gain == 50.0, 'input: the midpoint of the scaled track')
    drag_at(&h, sr.x + sr.w / 2.0, sy, sr.x + sr.w - 4.0, sy)
    check(s.gain == 100.0, 'input: the end of the scaled track')

    var ir = s.input_rect
    move_to(&h, ir.x + ir.w / 2.0, ir.y + ir.h / 2.0)
    check(g_out.cursor == core.CURSOR_TEXT, 'input: the I-beam over the scaled input')
    click_at(&h, ir.x + ir.w - 4.0, ir.y + ir.h / 2.0)
    frame(&h)
    check(g_out.ime, 'input: the focused input takes text')
    check(g_out.has_ime_area && ir.contains(g_out.ime_area.x, g_out.ime_area.y), 'input: the IME area is in the transformed input')
    // Without fonts the unit tests measure no glyph advances, so End puts the caret at the end.
    key(&h, core.KEY_END)
    h.push_text_input('!')
    frame(&h)
    frame(&h)
    check(s.name == 'abc!', 'input: typing goes in at the end')
}

type panes_t = struct {
    f32 size
}

fn panes_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<panes_t>
    ui.column().scale(2.0).fill().children(fn(ptr<core.ui_core_t> ui) {
        var rest = ui.resizable(&s.size).min(20.0).first(fn(ptr<core.ui_core_t> ui) {
        })
        rest.second(fn(ptr<core.ui_core_t> ui) {
        })
    })
}

fn a_divider_drag_changes_the_pane_size_in_local_pixels() {
    var s = panes_t{size: 70.0}
    var h = window(&s as anyptr, panes_ui as core.app_runner_ui_fn_t)
    var c = center(find(&h, core.ACCESS_ROLE_SPLITTER, ''))
    drag_at(&h, c[0], c[1], c[0] + 40.0, c[1])
    check(s.size == 90.0, 'resizable: 40 window pixels are 20 local ones')
}

type scroll_node_t = struct {
    f32 scale
    int clicked
    r.rect_t scroll_rect
}

fn scroll_node_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<scroll_node_t>
    var c = ui.stack().style(core.style_stack().fill().overflow_hidden()).scale(s.scale).translate(30.0, 20.0)
    c.children(fn(ptr<core.ui_core_t> ui) {
        ui.column().style(abs_style(10.0, 10.0).w_px(180.0)).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            var area = ui.scroll().w_px(180.0).h_px(120.0).gap(4.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
                [string; 12] labels = ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4', 'Item 5', 'Item 6', 'Item 7', 'Item 8', 'Item 9', 'Item 10', 'Item 11']
                var i = 0
                for i < 12 {
                    if ui.button(labels[i]).w(core.sizing_fill()).clicked() { s.clicked = i }
                    i += 1
                }
            })
            s.scroll_rect = area.last_rect
        })
    })
}

fn keyboard_focus_and_scrolling_work_inside_transformed_subtree() {
    var s = scroll_node_t{scale: 0.5, clicked: -1}
    var h = sized(&s as anyptr, scroll_node_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var sr = s.scroll_rect
    check(sr.w == 90.0 && sr.h == 60.0, 'scroll: the area is scaled')
    var i = 0
    for i < 8 {
        key(&h, core.KEY_TAB)
        i += 1
    }
    key(&h, core.KEY_ENTER)
    check(s.clicked == 7, 'scroll: Tab reaches a hidden item and Enter presses it')
    var before = find(&h, core.ACCESS_ROLE_BUTTON, 'Item 0').bounds.y
    var area = h.ui.scroll_areas[0].id
    var offset = h.ui.ctx.scroll_offset(area)
    h.push_pointer_move(sr.x + sr.w / 2.0, sr.y + sr.h / 2.0)
    h.push_scroll(-20.0, 0.0, false)
    settle(&h)
    var after = find(&h, core.ACCESS_ROLE_BUTTON, 'Item 0').bounds.y
    check(after > before, 'scroll: the wheel over the scaled area scrolls it back up')
    // The wheel moves the content as far as the pointer moves on screen: 20 window pixels are
    // 40 local ones at 0.5.
    check(offset >= 40.0 && h.ui.ctx.scroll_offset(area) == offset - 40.0, 'scroll: the wheel delta is in window pixels')
}

type popup_app_t = struct {
    r.rect_t trigger_rect
    bool open
}

fn popup_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<popup_app_t>
    ui.stack().fill().scale(0.5).translate(100.0, 50.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().style(abs_style(40.0, 20.0)).children(fn(ptr<core.ui_core_t> ui) {
            var btn = ui.button('Options').w(width(120.0)).response()
            s.trigger_rect = btn.last_rect
            if btn.clicked { s.open = !s.open }
            if s.open {
                ui.popover(btn).children(fn(ptr<core.ui_core_t> ui) {
                    ui.button('Choice').w(width(100.0)).show()
                })
            }
        })
    })
}

fn popups_open_in_window_coordinates_anchored_to_transformed_triggers() {
    var s = popup_app_t{}
    var h = window(&s as anyptr, popup_app_ui as core.app_runner_ui_fn_t)
    click(&h, core.ACCESS_ROLE_BUTTON, 'Options')
    settle(&h)
    check(s.open, 'popup: the trigger opens it')
    var trigger = s.trigger_rect
    var choice = find(&h, core.ACCESS_ROLE_BUTTON, 'Choice').bounds
    // The popover is unscaled with 16 px padding and opens 4 px below the transformed trigger.
    check(choice.w == 100.0, 'popup: unscaled')
    check(choice.x == trigger.x + 16.0, 'popup: anchored to the trigger in the window')
    check(choice.y == trigger.y + trigger.h + 4.0 + 16.0, 'popup: below the transformed trigger')
}

type nested_app_t = struct {
    int clicks
    r.rect_t btn_rect
    int bad
}

fn nested_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<nested_app_t>
    if ui.subtree_scale() != 1.0 { s.bad += 1 }
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().scale(0.5).translate(20.0, 10.0).children(fn(ptr<core.ui_core_t> ui) {
            if ui.subtree_scale() != 0.5 { s.bad += 1 }
            ui.column().scale(2.0).translate(10.0, 4.0).children(fn(ptr<core.ui_core_t> ui) {
                if ui.subtree_scale() != 1.0 { s.bad += 1 }
                var btn = ui.button('Deep').w(width(80.0)).response()
                s.btn_rect = btn.last_rect
                if btn.clicked { s.clicks += 1 }
            })
            if ui.subtree_scale() != 0.5 { s.bad += 1 }
        })
    })
    if ui.subtree_scale() != 1.0 { s.bad += 1 }
}

fn nested_transforms_and_scroll_outer_compose() {
    var s = nested_app_t{}
    var h = window(&s as anyptr, nested_app_ui as core.app_runner_ui_fn_t)
    // 0.5 * 2 = 1 -> 80 wide; origin (20 + 10 * 0.5, 10 + 4 * 0.5) = (25, 12).
    var r0 = s.btn_rect
    check(r0.x == 25.0 && r0.y == 12.0 && r0.w == 80.0, 'nested: the transforms compose')
    click(&h, core.ACCESS_ROLE_BUTTON, 'Deep')
    check(s.clicks == 1, 'nested: the deep button clicks')
    check(s.bad == 0, 'nested: subtree_scale at each level')
}

type layers_t = struct {
    f32 a
    f32 b
    int bad
}

fn layers_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<layers_t>
    if ui.subtree_scale() != 1.0 { s.bad += 1 }
    ui.column().scale(s.a).children(fn(ptr<core.ui_core_t> ui) {
        if ui.subtree_scale() != s.a { s.bad += 1 }
        ui.row().scale(s.b).children(fn(ptr<core.ui_core_t> ui) {
            var expected = core.layout_clamp_scale(s.a * s.b)
            if ui.subtree_scale() != expected { s.bad += 1 }
            ui.button('Inner').w(width(40.0)).show()
            ui.overlay(core.place_at(200.0, 20.0)).children(fn(ptr<core.ui_core_t> ui) {
                if ui.subtree_scale() != 1.0 { s.bad += 1 }
                ui.button('Popup').w(width(80.0)).show()
            })
        })
        if ui.subtree_scale() != s.a { s.bad += 1 }
    })
    if ui.subtree_scale() != 1.0 { s.bad += 1 }
}

fn subtree_scale_reports_composed_factor_and_resets_in_overlays() {
    var s = layers_t{a: 2.0, b: 0.75}
    var h = window(&s as anyptr, layers_ui as core.app_runner_ui_fn_t)
    check(find(&h, core.ACCESS_ROLE_BUTTON, 'Inner').bounds.w == 60.0, 'subtree: composed 1.5')
    var popup = find(&h, core.ACCESS_ROLE_BUTTON, 'Popup').bounds
    check(popup.x == 200.0 && popup.y == 20.0 && popup.w == 80.0, 'subtree: an overlay is unscaled')
    s.a = 8.0
    s.b = 4.0
    frame(&h)
    frame(&h)
    // Composed 8 * 4 = 32 clamps to 16 -> 40 * 16 = 640.
    check(find(&h, core.ACCESS_ROLE_BUTTON, 'Inner').bounds.w == 640.0, 'subtree: the composed scale is clamped')
    check(s.bad == 0, 'subtree: subtree_scale at each level')
}

type edge_app_t = struct {
    f32 scale
    f32 pan_x
    f32 pan_y
}

fn edge_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<edge_app_t>
    ui.column().scale(s.scale).translate(s.pan_x, s.pan_y).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('OK').w(width(100.0)).show()
    })
}

fn non_finite_and_out_of_range_transform_values_are_sanitized() {
    var zero = 0.0 as f32
    var s = edge_app_t{scale: zero / zero, pan_x: zero / zero, pan_y: 1.0 / zero}
    var h = window(&s as anyptr, edge_app_ui as core.app_runner_ui_fn_t)
    var b = find(&h, core.ACCESS_ROLE_BUTTON, 'OK').bounds
    check(b.x == 0.0 && b.y == 0.0 && b.w == 100.0, 'sanitize: NaN and infinity count as identity')
    s.scale = 0.001
    frame(&h)
    frame(&h)
    check(find(&h, core.ACCESS_ROLE_BUTTON, 'OK').bounds.w == 5.0, 'sanitize: the scale is clamped to 0.05')
}

fn ignored_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    ui.scroll().w_px(200.0).h_px(100.0).scale(0.5).translate(80.0, 40.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('InsideScroll').w(width(100.0)).show()
    })
}

fn scroll_areas_ignore_scale_and_translate_on_themselves() {
    var h = window(null, ignored_ui as core.app_runner_ui_fn_t)
    var b = find(&h, core.ACCESS_ROLE_BUTTON, 'InsideScroll').bounds
    check(b.w == 100.0 && b.x == 0.0 && b.y == 0.0, 'scroll: a scroll area ignores its own transform')
}

type tab_app_t = struct {
    f32 scale
    int tab
}

fn tab_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tab_app_t>
    ui.column().fill().scale(s.scale).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(220.0).p(8.0).children(fn(ptr<core.ui_core_t> ui) {
            var tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
            tabs.push(core.ui_tab(0, 'One'))
            tabs.push(core.ui_tab(1, 'Two'))
            tabs.push(core.ui_tab(2, 'Three'))
            ui.tabs(&s.tab, tabs).response()
            tabs.deinit()
        })
    })
}

fn tabs_switch_selection_inside_scaled_subtree() {
    [f32; 2] scales = [2.0, 0.5]
    var i = 0
    for i < 2 {
        var s = tab_app_t{scale: scales[i]}
        var h = sized(&s as anyptr, tab_app_ui as core.app_runner_ui_fn_t, 500.0, 200.0)
        click(&h, core.ACCESS_ROLE_TAB, 'Three')
        settle(&h)
        check(s.tab == 2, 'tabs: Three inside a scaled subtree')
        click(&h, core.ACCESS_ROLE_TAB, 'Two')
        settle(&h)
        check(s.tab == 1, 'tabs: Two inside a scaled subtree')
        i += 1
    }
}

type order_item_t = struct {
    string name
    u64 key
}

type order_app_t = struct {
    vec<order_item_t> items
}

fn order_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<order_app_t>
    ui.column().fill().scale(2.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(160.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.reorderable().w_fill().gap(4.0).show(&s.items, fn(ptr<order_item_t> t):u64 {
                return t.key
            }, fn(ptr<core.ui_core_t> ui, ptr<order_item_t> t, ptr<core.ui_core_response_t> resp) {
                ui.row().w_fill().h_px(28.0).px(8.0).bg(r.color_hex(0xeeeeee)).children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(t.name).show()
                })
            })
        })
    })
}

fn reorderable_reorders_items_inside_scaled_subtree() {
    var s = order_app_t{items: vec<order_item_t>.alloc(&ac.heap, order_item_t{}, 0)}
    s.items.push(order_item_t{name: 'First', key: 1})
    s.items.push(order_item_t{name: 'Second', key: 2})
    s.items.push(order_item_t{name: 'Third', key: 3})
    var h = sized(&s as anyptr, order_app_ui as core.app_runner_ui_fn_t, 400.0, 400.0)
    // Each row is 28 local (56 window) tall, gap 4 local (8 window).
    press_at(&h, 60.0, 28.0)
    move_to(&h, 60.0, 44.0)
    move_to(&h, 60.0, 156.0)
    release_at(&h, 60.0, 156.0)
    settle(&h)
    check(s.items[0].key == 2 && s.items[1].key == 3 && s.items[2].key == 1, 'reorderable: the first item moves to the end')
}

// scaled_widgets_match_equivalent_display_scale_pixel_for_pixel: a widget zoomed by a container is
// drawn as the same widget at that much more display scale.
type showcase_t = struct {
    int widget
    f32 zoom
    bool on
    f64 value
    string name
    f32 split
}

fn showcase_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<showcase_t>
    ui.column().fill().scale(s.zoom).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(180.0).p(8.0).gap(6.0).children(fn(ptr<core.ui_core_t> ui) {
            if s.widget == 0 {
                ui.button('Run').show()
            } else if s.widget == 1 {
                ui.checkbox(s.on, 'Guides').show()
            } else if s.widget == 2 {
                ui.switch(s.on, 'Sync').show()
            } else if s.widget == 3 {
                ui.slider_mut(&s.value, 0.0, 1.0, false).show()
            } else if s.widget == 4 {
                ui.text_input(&s.name).show()
            } else if s.widget == 5 {
                ui.progress(0.5).show()
            } else if s.widget == 6 {
                ui.card().children(fn(ptr<core.ui_core_t> ui) {
                    ui.text('Card').show()
                })
            } else if s.widget == 7 {
                ui.scroll().h_px(60.0).children(fn(ptr<core.ui_core_t> ui) {
                    var i = 0
                    for i < 10 {
                        ui.text('Line').show()
                        i += 1
                    }
                })
            } else if s.widget == 8 {
                ui.row().w_px(160.0).h_px(60.0).children(fn(ptr<core.ui_core_t> ui) {
                    var rest = ui.resizable(&s.split).min(30.0).first(fn(ptr<core.ui_core_t> ui) {
                        ui.text('Left').show()
                    })
                    rest.second(fn(ptr<core.ui_core_t> ui) {
                        ui.text('Right').show()
                    })
                })
            }
        })
    })
}

fn showcase_pixels(int widget, f32 w, f32 h, f32 dpi, f32 zoom):vec<u32> {
    var s = showcase_t{widget: widget, zoom: zoom, on: true, value: 0.5, name: 'abc', split: 70.0}
    var app = core.app_runner_app_new(&s as anyptr, showcase_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, w, h)
    runner.scale = dpi
    runner.start()
    settle(&runner)
    var rr = r.renderer_software_new(w, h, dpi, r.color_hex(0xffffff))
    core.paint_ui_to_software(&rr, &runner.ui)
    return rr.pixels
}

fn scaled_widgets_match_equivalent_display_scale_pixel_for_pixel() {
    [f32; 3] ws = [400.0, 200.0, 500.0]
    [f32; 3] hs = [300.0, 150.0, 375.0]
    [f32; 3] dpis = [1.0, 2.0, 1.0]
    [f32; 3] zooms = [2.0, 0.5, 1.25]
    var k = 0
    for k < 3 {
        var widget = 0
        for widget < 9 {
            var zoom = zooms[k]
            var reference = showcase_pixels(widget, ws[k] / zoom, hs[k] / zoom, dpis[k] * zoom, 1.0)
            var zoomed = showcase_pixels(widget, ws[k], hs[k], dpis[k], zoom)
            if !same_pixels(reference, zoomed) {
                println('  widget', widget, 'dpi', dpis[k], 'zoom', zoom)
            }
            check(same_pixels(reference, zoomed), 'pixels: a zoomed widget matches the display scale')
            widget += 1
        }
        k += 1
    }
}

fn all_bounds(ptr<core.app_runner_t> runner, int role):vec<r.rect_t> {
    var out = vec<r.rect_t>.alloc(&ac.heap, r.rect_t{}, 0)
    var tree = runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { out.push(tree.nodes[i].bounds) }
        i += 1
    }
    return out
}

fn near1(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d <= 1.0
}

type drag_app_t = struct {
    r.rect_t source
    r.rect_t target
    int dropped
}

fn drag_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<drag_app_t>
    ui.stack().fill().scale(0.5).translate(40.0, 20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().style(core.style_row().set_absolute().left(20.0).top(20.0)).gap(40.0).children(fn(ptr<core.ui_core_t> ui) {
            var src = ui.button('Source').w(width(100.0)).response()
            s.source = src.last_rect
            ui.drag_source(&src, fn():u32 {
                return 7 as u32
            })
            var dst = ui.button('Target').w(width(100.0)).response()
            s.target = dst.last_rect
            var target = ui.drop_target<u32>(&dst)
            var v = target.drop<u32>()
            if v != null { s.dropped = *v as int }
        })
    })
}

fn drag_and_drop_work_inside_transformed_subtree() {
    var s = drag_app_t{}
    var h = window(&s as anyptr, drag_app_ui as core.app_runner_ui_fn_t)
    var a = s.source
    var b = s.target
    drag_at(&h, a.x + a.w / 2.0, a.y + a.h / 2.0, b.x + b.w / 2.0, b.y + b.h / 2.0)
    check(s.dropped == 7, 'drag: dropped on the scaled target')
}

type board_t = struct {
    bool dropped
}

fn board_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<board_t>
    ui.column().scale(2.0).children(fn(ptr<core.ui_core_t> ui) {
        var card = ui.button('Card').w(width(80.0)).response()
        ui.drag_source(&card, fn():u8 {
            return 1 as u8
        })
    })
    var bin = ui.button('Bin').response()
    var target = ui.drop_target<u8>(&bin)
    var v = target.drop<u8>()
    if v != null && *v == 1 { s.dropped = true }
}

fn a_drag_can_leave_the_scaled_subtree() {
    var s = board_t{}
    var h = window(&s as anyptr, board_ui as core.app_runner_ui_fn_t)
    var card = center(find(&h, core.ACCESS_ROLE_BUTTON, 'Card'))
    var bin = center(find(&h, core.ACCESS_ROLE_BUTTON, 'Bin'))
    press_at(&h, card[0] + 40.0, card[1])
    move_to(&h, bin[0], bin[1])
    check(g_out.cursor == core.CURSOR_GRABBING, 'drag: grabbing outside the scaled subtree')
    release_at(&h, bin[0], bin[1])
    check(s.dropped, 'drag: dropped outside the scaled subtree')
}

fn fruits():vec<core.select_option_t> {
    var o = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    o.push(core.select_option(1, 'Apple'))
    o.push(core.select_option(2, 'Banana'))
    o.push(core.select_option(3, 'Cherry'))
    return o
}

type pickers_t = struct {
    f32 scale
    int picked
    int single
    vec<int> multi
    vec<core.select_option_t> options
}

fn pickers_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<pickers_t>
    ui.column().fill().scale(s.scale).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().p(8.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.select_box(&s.picked, s.options).w(width(160.0)).show()
            ui.combobox(&s.single, s.options).w(width(160.0)).placeholder('Single').show()
            ui.multi_combobox(&s.multi, s.options).w(width(160.0)).placeholder('Multi').show()
        })
    })
}

fn select_and_combobox_work_inside_scaled_subtree() {
    [f32; 2] scales = [2.0, 0.4]
    var k = 0
    for k < 2 {
        var scale = scales[k]
        var s = pickers_t{scale: scale, picked: 1, single: 1, multi: vec<int>.alloc(&ac.heap, 0, 0), options: fruits()}
        s.multi.push(1)
        var h = sized(&s as anyptr, pickers_ui as core.app_runner_ui_fn_t, 500.0, 400.0)
        var controls = all_bounds(&h, core.ACCESS_ROLE_COMBO_BOX)
        check(controls.len() == 3, 'pickers: three controls')
        check(near1(controls[0].w, 160.0 * scale), 'pickers: the select trigger is scaled')
        [string; 3] options = ['Banana', 'Cherry', 'Banana']
        var i = 0
        for i < 3 {
            var c = controls[i]
            click_at(&h, c.x + c.w / 2.0, c.y + c.h / 2.0)
            settle(&h)
            var list = find(&h, core.ACCESS_ROLE_LIST_BOX, '').bounds
            if !near1(list.w, 160.0) { println('  scale', scale, 'control', i, 'list width', list.w) }
            check(near1(list.w, 160.0), 'pickers: the list is as wide as the control in local pixels, unscaled')
            click(&h, core.ACCESS_ROLE_LIST_BOX_OPTION, options[i])
            settle(&h)
            i += 1
        }
        check(s.picked == 2, 'pickers: the select picks')
        check(s.single == 3, 'pickers: the combobox picks')
        check(s.multi.len() == 2 && s.multi[0] == 1 && s.multi[1] == 2, 'pickers: the multi combobox adds')
        k += 1
    }
}

type fold_t = struct {
    f32 zoom
    bool open
}

fn fold_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<fold_t>
    ui.column().fill().scale(s.zoom).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(180.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.collapsible('More').open(&s.open).children(fn(ptr<core.ui_core_t> ui) {
                var i = 0
                for i < 6 {
                    ui.text('Line').show()
                    i += 1
                }
            })
            ui.button('Below').show()
        })
    })
}

fn fold_sample(f32 w, f32 h, f32 dpi, f32 zoom, ptr<vec<f32>> ys):bool {
    var s = fold_t{zoom: zoom}
    var app = core.app_runner_app_new(&s as anyptr, fold_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, w, h)
    runner.scale = dpi
    runner.start()
    settle(&runner)
    ys.push(find(&runner, core.ACCESS_ROLE_BUTTON, 'Below').bounds.y / zoom)
    click(&runner, core.ACCESS_ROLE_BUTTON, 'More')
    var i = 0
    for i < 8 {
        g_now += 0.032
        g_out = runner.run_frame(g_now)
        ys.push(find(&runner, core.ACCESS_ROLE_BUTTON, 'Below').bounds.y / zoom)
        i += 1
    }
    g_now += 2.0
    settle(&runner)
    ys.push(find(&runner, core.ACCESS_ROLE_BUTTON, 'Below').bounds.y / zoom)
    return s.open
}

fn same_floats(vec<f32> a, vec<f32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn collapsible_animates_along_scaled_trajectory() {
    var base = vec<f32>.alloc(&ac.heap, 0.0, 0)
    var zoomed = vec<f32>.alloc(&ac.heap, 0.0, 0)
    var half = vec<f32>.alloc(&ac.heap, 0.0, 0)
    var open_base = fold_sample(200.0, 300.0, 2.0, 1.0, &base)
    var open_2x = fold_sample(400.0, 600.0, 1.0, 2.0, &zoomed)
    var open_half = fold_sample(100.0, 150.0, 4.0, 0.5, &half)
    check(open_base && open_2x && open_half, 'collapsible: opened')
    check(base[base.len() - 1] > base[0], 'collapsible: the button below moves down')
    check(same_floats(base, zoomed), 'collapsible: zoomed 2x follows the same trajectory')
    check(same_floats(base, half), 'collapsible: zoomed 0.5x follows the same trajectory')
}

type list_app_t = struct {
    f32 zoom
    int clicked
}

fn list_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<list_app_t>
    ui.column().fill().scale(s.zoom).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(180.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.list(1000).row_height(20.0).h_px(100.0).show(fn(ptr<core.ui_core_t> ui, int row) {
                var m = ui.text_mark()
                ui.write_str('Row ')
                ui.write_int(row)
                ui.text_written(m).show()
                if ui.button('Pick').w(core.sizing_fill()).clicked() { s.clicked = row }
            })
        })
    })
}

fn list_run(f32 w, f32 h, f32 dpi, f32 zoom, f32 wheel, ptr<vec<u32>> pixels):int {
    var s = list_app_t{zoom: zoom, clicked: -1}
    var app = core.app_runner_app_new(&s as anyptr, list_app_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, w, h)
    runner.scale = dpi
    runner.start()
    settle(&runner)
    var at = (50.0 as f32) * zoom
    runner.push_pointer_move(at, at)
    runner.push_scroll(wheel * zoom, 0.0, false)
    settle(&runner)
    click_at(&runner, at, at)
    settle(&runner)
    var rr = r.renderer_software_new(w, h, dpi, r.color_hex(0xffffff))
    core.paint_ui_to_software(&rr, &runner.ui)
    var i = 0
    for i < rr.pixels.len() {
        pixels.push(rr.pixels[i])
        i += 1
    }
    return s.clicked
}

fn virtual_list_scrolls_and_clicks_rows_inside_scaled_subtree() {
    [f32; 3] wheels = [0.0, 60.0, 2000.0]
    var k = 0
    for k < 3 {
        var base_px = vec<u32>.alloc(&ac.heap, 0, 0)
        var zoom_px = vec<u32>.alloc(&ac.heap, 0, 0)
        var half_px = vec<u32>.alloc(&ac.heap, 0, 0)
        var base = list_run(200.0, 150.0, 2.0, 1.0, wheels[k], &base_px)
        var zoomed = list_run(400.0, 300.0, 1.0, 2.0, wheels[k], &zoom_px)
        var half = list_run(100.0, 75.0, 4.0, 0.5, wheels[k], &half_px)
        if base != zoomed || base != half { println('  wheel', wheels[k], 'rows', base, zoomed, half) }
        check(base >= 0, 'list: a row is clicked')
        check(base == zoomed && base == half, 'list: the same row is clicked at each zoom')
        check(same_pixels(base_px, zoom_px), 'list: zoomed 2x draws as display scale 2')
        k += 1
    }
}

type data_app_t = struct {
    core.tree_option_t picked
    int row_clicks
    vec<core.table_column_t> columns
}

fn data_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<data_app_t>
    ui.column().fill().scale(2.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(220.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.table(s.columns, 30).row_height(24.0).h_px(80.0).show(fn(ptr<core.ui_table_row_t> row, int i) {
                row.text('Item').show()
                var cell = row.cell_begin()
                if cell.button('Open').clicked() { s.row_clicks += 1 }
                row.cell_end()
            })
            ui.tree_view(&s.picked).children(fn(ptr<core.tree_ui_t> tree) {
                tree.item(0, 'src').default_open(false).children(fn(ptr<core.tree_ui_t> tree) {
                    tree.item(1, 'main.rs').show()
                })
                tree.item(2, 'README').show()
            })
        })
    })
}

fn table_and_tree_interact_inside_scaled_subtree() {
    var s = data_app_t{columns: vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)}
    s.columns.push(core.table_column_new('Name'))
    s.columns.push(core.table_column_new('Action').w_px(80.0))
    var h = sized(&s as anyptr, data_app_ui as core.app_runner_ui_fn_t, 600.0, 500.0)
    click(&h, core.ACCESS_ROLE_BUTTON, 'Open')
    check(s.row_clicks == 1, 'table: a button in a scaled row clicks')
    check(!has(&h, core.ACCESS_ROLE_TREE_ITEM, 'main.rs'), 'tree: the folder starts closed')
    var src = find(&h, core.ACCESS_ROLE_TREE_ITEM, 'src').bounds
    click_at(&h, src.x + 16.0, src.y + src.h / 2.0)
    settle(&h)
    click(&h, core.ACCESS_ROLE_TREE_ITEM, 'main.rs')
    settle(&h)
    check(s.picked.has && s.picked.value == 1, 'tree: a child of the scaled tree is picked')
}

fn main() {
    scaled_and_translated_containers_size_and_transform_their_children()
    nested_child_transforms_compose_and_sanitize_inputs()
    scaled_and_translated_painting_matches_transformed_bounds()
    partial_redraws_during_zoom_and_pan_match_full_frames()
    pointer_hit_testing_hover_and_clicks_follow_scale_and_translate()
    scaling_moves_siblings_and_hit_targets_and_keeps_focus()
    dragging_uses_the_scaled_thumb_and_keeps_capture_outside()
    slider_text_input_ime_and_cursor_work_inside_transformed_subtree()
    a_divider_drag_changes_the_pane_size_in_local_pixels()
    keyboard_focus_and_scrolling_work_inside_transformed_subtree()
    popups_open_in_window_coordinates_anchored_to_transformed_triggers()
    nested_transforms_and_scroll_outer_compose()
    subtree_scale_reports_composed_factor_and_resets_in_overlays()
    non_finite_and_out_of_range_transform_values_are_sanitized()
    scroll_areas_ignore_scale_and_translate_on_themselves()
    tabs_switch_selection_inside_scaled_subtree()
    reorderable_reorders_items_inside_scaled_subtree()
    scaled_widgets_match_equivalent_display_scale_pixel_for_pixel()
    drag_and_drop_work_inside_transformed_subtree()
    a_drag_can_leave_the_scaled_subtree()
    select_and_combobox_work_inside_scaled_subtree()
    collapsible_animates_along_scaled_trajectory()
    virtual_list_scrolls_and_clicks_rows_inside_scaled_subtree()
    table_and_tree_interact_inside_scaled_subtree()
    println('ui_transform tests:', g_pass, 'passed,', g_fail, 'failed')
}
