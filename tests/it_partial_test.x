import cpui.core as core
import cpui.render as r
import cpui.icons as icons
import cpui.testkit as tk
import allocator as ac

// tests/integration/partial.rs: partial redraws over rotating buffers match full redraws pixel for
// pixel. a_virtual_list_keeps_copying_across_rows and an_area_scrolling_both_ways_copies_diagonally
// are in tests/partial_scroll_test.x.

fn pixel_of(ptr<core.offscreen_t> target, u32 x, u32 y):u32 {
    var image = target.snapshot()
    return image.pixels[(y * image.width + x) as int]
}

// The pixels of `a` and `b` that differ.
fn differing(ptr<core.offscreen_t> a, ptr<core.offscreen_t> b):int {
    var pa = &a.target.pixels
    var pb = &b.target.pixels
    if pa.len() != pb.len() { return pa.len() + pb.len() }
    var differ = 0
    var i = 0
    for i < pa.len() {
        if (*pa)[i] != (*pb)[i] { differ += 1 }
        i += 1
    }
    return differ
}

fn runner(core.app_runner_app_t app, f32 w, f32 h, core.theme_t theme):core.app_runner_t {
    var out = core.app_runner_new_theme(app, w, h, theme)
    out.start()
    return out
}

// ---------------------------------------------------------------------------
// rebuilding_a_bitmap_from_reused_pixels_repaints_it
// ---------------------------------------------------------------------------

type picture_t:core.app_t = struct {
    vec<u8> pixels
    u8 red
}

pub fn picture_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // The previous frame's Bitmap has been dropped by the time this runs.
    self.pixels[0] = self.red
    var bitmap = core.bitmap_from_rgba(1, 1, &self.pixels[0] as anyptr, 4).bitmap
    ui.image(bitmap).size(core.sizing_fixed(16.0), core.sizing_fixed(16.0)).show()
}

fn rebuilding_a_bitmap_from_reused_pixels_repaints_it() {
    var target = core.offscreen_new(64.0, 64.0, 1.0)
    var app = picture_t{pixels: vec<u8>.alloc(&ac.heap, 0, 4), red: 0}
    app.pixels[2] = 255
    app.pixels[3] = 255
    var ctx = runner(core.app_runner_app_for(&app), 64.0, 64.0, tk.theme_light())
    target.frame(&ctx, 1.0)
    tk.check((target.snapshot().pixels[8 * 64 + 8] & 0xffffff) == 0x0000ff, 'bitmap: blue')
    app.red = 255
    target.frame(&ctx, 1.1)
    tk.check((target.snapshot().pixels[8 * 64 + 8] & 0xffffff) == 0xff00ff, 'bitmap: repainted from the reused pixels')
}

// ---------------------------------------------------------------------------
// The scene of partial_frames_match_full_frames
// ---------------------------------------------------------------------------

type scene_t:core.app_paint_t = struct {
    u32 count
    bool agree
    string name
    u64 level
    r.rect_t button
    r.rect_t input
    r.rect_t check
}

pub fn scene_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var muted = ui.theme.muted_foreground
    ui.container(core.style_column().p(16.0).with_gap(10.0).w_fill()).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('局部重画').show()
        var said = ui.text_mark()
        ui.write_str('点了 ')
        ui.write_int(self.count as int)
        ui.write_str(' 次，等级 ')
        ui.write_int(self.level as int)
        ui.text_written(said).text_color(muted).show()
        ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            var label = ui.text_mark()
            ui.write_str('点击 ')
            ui.write_int(self.count as int)
            var b = ui.button_written(label).response()
            self.button = b.rect()
            if b.clicked {
                self.count += 1
                self.level += 1
            }
            self.check = ui.checkbox_mut(&self.agree, '同意').response().rect()
            // A gradient and a dashed border with per-corner radii, which the checkbox turns.
            var tone = r.color_hex(0x2563eb)
            if self.agree { tone = r.color_hex(0x16a34a) }
            var fade = core.style_gradient_linear(90.0, tone, tone.alpha(0.0))
            ui.row().size(core.sizing_fixed(60.0), core.sizing_fixed(24.0)).rounded(8.0).rounded_br(0.0).bg_gradient(fade).show()
            var dashed = ui.row().size(core.sizing_fixed(60.0), core.sizing_fixed(24.0)).rounded(6.0).border(1.0, muted)
            dashed.when(self.agree, fn(core.ui_core_container_t row):core.ui_core_container_t {
                return row.border_dashed()
            }).show()
        })
        self.input = ui.text_input(&self.name).placeholder('输入文字').response().rect()
        ui.custom_area(1 as u32, core.sizing_fixed(120.0), core.sizing_fixed(40.0)).opaque().revision(self.level).show()
    })
    ui.list(500).row_height(22.0).style(core.style_column().fill()).show(fn(ptr<core.ui_core_t> ui, int i) {
        var bg = r.color_hex(0xffffff)
        if i % 2 == 0 { bg = r.color_hex(0xf0f3f6) }
        ui.container(core.style_row().fill().bg(bg)).children(fn(ptr<core.ui_core_t> ui) {
            var start = ui.text_mark()
            ui.write_str('第 ')
            ui.write_int(i)
            ui.write_str(' 行')
            ui.text_written(start).show()
        })
    })
}

pub fn scene_t.paint(*self, u32 key, ptr<r.frame_t> frame, r.rect_t rect):void {
    frame.rect(rect, r.color_hex(0x202830))
    var w = rect.w * ((self.level % 10 + 1) as f32) / 10.0
    frame.rounded(r.rect_new(rect.x + 4.0, rect.y + 8.0, w - 8.0, rect.h - 16.0), 4.0, r.color_hex(0x3574f0))
}

// `partial` redraws parts of three rotating buffers; `full` redraws every frame.
type pair_t = struct {
    core.offscreen_t partial
    core.app_runner_t partial_ctx
    core.offscreen_t full
    core.app_runner_t full_ctx
    int frame
    // Whether the targets keep alpha, which the frame compared must show.
    bool transparent
}

// Feeds both sides `input`, compares a frame and returns the partial side's output.
fn pair_t.step(*self, fn(ptr<core.context_core_t>):void input):core.frame_output_t {
    self.frame += 1
    // Shared 16.7 ms clock, so motion matches.
    var time = 1.0 + (self.frame as f64) * 0.016667
    input(&self.partial_ctx.ui.ctx)
    var out = self.partial.frame(&self.partial_ctx, time)
    input(&self.full_ctx.ui.ctx)
    self.full.invalidate()
    self.full.frame(&self.full_ctx, time)
    if self.transparent && self.frame == 1 {
        // Otherwise both sides could be opaque and still match: the run would prove nothing about
        // the path that keeps alpha.
        tk.check(pair_clear(&self.partial), 'partial: a target that keeps alpha leaves pixels clear')
        tk.check(pair_clear(&self.full), 'partial: a target that keeps alpha leaves pixels clear')
    }
    var differ = differing(&self.partial, &self.full)
    tk.check(differ == 0, tk.cat3('partial: frame ', tk.itoa(self.frame), tk.cat(' differing pixels ', tk.itoa(differ))))
    return out
}

fn pair_clear(ptr<core.offscreen_t> target):bool {
    var pixels = &target.target.pixels
    var i = 0
    for i < pixels.len() {
        if ((*pixels)[i] >> 24) == 0 { return true }
        i += 1
    }
    return false
}

fn nothing(ptr<core.context_core_t> c) {
}

fn exercise(ptr<pair_t> p, ptr<scene_t> scene) {
    f32 window = 480.0 * 360.0
    var k = 0
    for k < 3 {
        p.step(nothing)
        k += 1
    }

    var idle = p.step(nothing)
    tk.check(idle.damaged == 0.0, 'partial: an idle frame redraws nothing')

    var at = tk.rect_center(scene.button)
    var hover = p.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = at[0]
        c.input.pointer_y = at[1]
    })
    tk.check(hover.damaged > 0.0 && hover.damaged < window * 0.05, 'partial: hover repaints a little')

    p.step(fn(ptr<core.context_core_t> c) {
        c.input.pressed = true
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.released = true
    })
    tk.check(scene.count == 1, 'partial: the button is clicked')
    k = 0
    for k < 3 {
        p.step(nothing)
        k += 1
    }

    var check = tk.rect_center(scene.check)
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = check[0]
        c.input.pointer_y = check[1]
        c.input.pressed = true
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.released = true
    })
    tk.check(scene.agree, 'partial: the checkbox is checked')
    var input = tk.rect_center(scene.input)
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = input[0]
        c.input.pointer_y = input[1]
        c.input.pressed = true
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.released = true
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.push_text('你好 CPUI')
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.preedit = 'shi\'jie'
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.preedit = ''
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.input.push_key(core.KEY_BACKSPACE)
    })
    tk.check(scene.name == '你好 CPU', 'partial: typed into the input')

    // Scroll far, then wait for every buffer to catch up.
    [f32; 5] dys = [37.0, 210.0, -15.0, 1000.0, 3.0]
    k = 0
    for k < 5 {
        var dy = dys[k]
        p.step(fn(ptr<core.context_core_t> c) {
            c.input.has_pointer = true
            c.input.pointer_x = 240.0
            c.input.pointer_y = 330.0
            c.input.scroll = dy
        })
        k += 1
    }
    k = 0
    for k < 4 {
        p.step(nothing)
        k += 1
    }

    p.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = 470.0
        c.input.pointer_y = 5.0
    })
    p.step(fn(ptr<core.context_core_t> c) {
        c.set_theme(tk.theme_dark())
    })
    p.step(nothing)
    p.step(fn(ptr<core.context_core_t> c) {
        c.set_theme(tk.theme_light())
    })
    k = 0
    for k < 4 {
        p.step(nothing)
        k += 1
    }
}

fn pair_new(ptr<scene_t> a, ptr<scene_t> b, bool transparent):pair_t {
    var partial = core.offscreen_new(480.0, 360.0, 2.0)
    var full = core.offscreen_new(480.0, 360.0, 2.0)
    if transparent {
        partial = core.offscreen_new_transparent(480.0, 360.0, 2.0)
        full = core.offscreen_new_transparent(480.0, 360.0, 2.0)
    }
    return pair_t{
        partial: partial.with_buffers(3),
        partial_ctx: runner(core.app_runner_app_with_paint(a), 480.0, 360.0, tk.theme_light()),
        full: full,
        full_ctx: runner(core.app_runner_app_with_paint(b), 480.0, 360.0, tk.theme_light()),
        transparent: transparent,
    }
}

fn partial_frames_match_full_frames() {
    var a = scene_t{}
    var b = scene_t{}
    var p = pair_new(&a, &b, false)
    exercise(&p, &a)
}

// A frame that keeps alpha redraws only what changed too, and its alpha stays recovered.
fn transparent_partial_frames_match_full_frames() {
    var a = scene_t{}
    var b = scene_t{}
    var p = pair_new(&a, &b, true)
    exercise(&p, &a)
}

// ---------------------------------------------------------------------------
// text_overflowing_its_squeezed_box_is_fully_redrawn
// ---------------------------------------------------------------------------

// Wrapped text squeezed shorter than its lines leaves no stale lines behind.
type squeezed_t:core.app_t = struct {
    string text
}

pub fn squeezed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(10.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.container(core.style_row().w_px(120.0).h_px(20.0).items_stretch()).children(fn(ptr<core.ui_core_t> ui) {
            ui.text(self.text).show()
        })
    })
}

fn text_overflowing_its_squeezed_box_is_fully_redrawn() {
    var first = 'aaaa bbbb cccc dddd eeee ffff gggg'
    var second = 'zzzz yyyy xxxx wwww vvvv uuuu tttt'
    var theme = tk.theme_light()
    theme.motion = 0.0
    var partial = core.offscreen_new(200.0, 120.0, 1.0)
    var app = squeezed_t{text: first}
    var ctx = runner(core.app_runner_app_for(&app), 200.0, 120.0, theme)
    partial.frame(&ctx, 1.0)
    partial.frame(&ctx, 1.016)
    app.text = second
    partial.frame(&ctx, 1.032)

    var full = core.offscreen_new(200.0, 120.0, 1.0)
    var again = squeezed_t{text: second}
    var fresh = runner(core.app_runner_app_for(&again), 200.0, 120.0, theme)
    full.frame(&fresh, 1.032)
    var differ = differing(&partial, &full)
    tk.check(differ == 0, tk.cat('squeezed text: stale pixels ', tk.itoa(differ)))
}

// ---------------------------------------------------------------------------
// Twins
// ---------------------------------------------------------------------------

// Two copies of an application given the same input: one drawn with partial redraws into rotating
// buffers, the other redrawn whole every frame. Twins::each is the test changing both apps.
type twins_t = struct {
    core.offscreen_t partial
    core.app_runner_t partial_ctx
    core.offscreen_t full
    core.app_runner_t full_ctx
    int ms
    string name
}

fn twins(core.app_runner_app_t a, core.app_runner_app_t b, f32 w, f32 h, f32 scale, int buffers, string name):twins_t {
    return twins_t{
        partial: core.offscreen_new(w, h, scale).with_buffers(buffers),
        partial_ctx: runner(a, w, h, tk.theme_light()),
        full: core.offscreen_new(w, h, scale),
        full_ctx: runner(b, w, h, tk.theme_light()),
        name: name,
    }
}

fn twins_t.each(*self, fn(ptr<core.context_core_t>):void f) {
    f(&self.partial_ctx.ui.ctx)
    f(&self.full_ctx.ui.ctx)
}

// Draws both 16 ms after the last frame, after `input`, and checks that they match.
fn twins_t.step(*self, fn(ptr<core.context_core_t>):void input):core.frame_output_t {
    self.ms += 16
    var time = 1.0 + (self.ms as f64) / 1000.0
    self.each(input)
    var out = self.partial.frame(&self.partial_ctx, time)
    self.full.invalidate()
    self.full.frame(&self.full_ctx, time)
    var differ = differing(&self.partial, &self.full)
    tk.check(differ == 0, tk.cat3(self.name, tk.cat(': stale pixels ', tk.itoa(differ)), tk.cat(' at ms ', tk.itoa(self.ms))))
    return out
}

// Drags a finger at (x, y) by `dy`.
fn twins_t.drag(*self, f32 x, f32 y, f32 dy):core.frame_output_t {
    return self.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = x
        c.input.pointer_y = y
        c.input.scroll = dy
        c.input.touch_scroll = true
        c.input.down = true
    })
}

// Lifts the finger and lets the fling run out.
fn twins_t.lift(*self) {
    self.step(fn(ptr<core.context_core_t> c) {
        c.input.released = true
        c.input.down = false
    })
    var k = 0
    for k < 40 {
        self.step(fn(ptr<core.context_core_t> c) {
            c.input.has_pointer = false
        })
        k += 1
    }
}

// Scrolls the wheel by each of `steps` at (x, y), then moves the pointer away.
fn twins_t.wheel(*self, f32 x, f32 y, vec<f32> steps) {
    var i = 0
    for i < steps.len() {
        var dy = steps[i]
        self.step(fn(ptr<core.context_core_t> c) {
            c.input.has_pointer = true
            c.input.pointer_x = x
            c.input.pointer_y = y
            c.input.scroll = dy
        })
        i += 1
    }
    var k = 0
    for k < 6 {
        self.step(fn(ptr<core.context_core_t> c) {
            c.input.has_pointer = false
        })
        k += 1
    }
}

fn twins_t.deinit(*self) {
    self.partial.target.pixels.deinit()
    self.full.target.pixels.deinit()
}

// ---------------------------------------------------------------------------
// tight_text_is_fully_redrawn_when_its_color_changes
// ---------------------------------------------------------------------------

// Glyphs taller than their lines or tightly tracked still repaint completely on a color change.
type tight_t:core.app_t = struct {
    r.color_t color
}

pub fn tight_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).gap(24.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Ågjpqy').text_size(28.0).line_height(8.0).text_color(self.color).show()
        ui.text('Wi').text_size(16.0).letter_spacing(-25.0).text_color(self.color).show()
    })
}

fn tight_text_is_fully_redrawn_when_its_color_changes() {
    var a = tight_t{color: r.color_hex(0x111111)}
    var b = tight_t{color: r.color_hex(0x111111)}
    var t = twins(core.app_runner_app_for(&a), core.app_runner_app_for(&b), 480.0, 360.0, 2.0, 1, 'tight text')
    t.step(nothing)
    a.color = r.color_hex(0x2563eb)
    b.color = r.color_hex(0x2563eb)
    t.step(nothing)
    t.deinit()
}

// ---------------------------------------------------------------------------
// a_moving_box_shadow_leaves_no_stale_pixels
// ---------------------------------------------------------------------------

type panel_t:core.app_t = struct {
    bool hide_shadow
    f32 top
}

pub fn panel_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var shadow = core.box_shadow_new(6.0, ui.theme.shadow)
    var scroll = ui.scroll().size(core.sizing_fixed(192.0), core.sizing_fixed(120.0)).p(20.0).scrollbar(core.SCROLLBAR_NEVER)
    scroll.children(fn(ptr<core.ui_core_t> ui) {
        var card = ui.row().size(core.sizing_fixed(120.0), core.sizing_fixed(48.0)).bg_surface().bordered().rounded_md()
        var response = card.when(!self.hide_shadow, fn(core.ui_core_container_t card):core.ui_core_container_t {
            return card.box_shadow(shadow.with_offset(-12.0, -4.0).with_spread(7.0)).hover(fn(core.style_t s):core.style_t {
                return s.box_shadow(shadow.with_offset(22.0, -4.0).with_spread(-3.0))
            })
        }).children_with_response(fn(ptr<core.ui_core_t> ui) {})
        self.top = response.rect().y
        ui.row().h_px(170.0).show()
    })
}

fn a_moving_box_shadow_leaves_no_stale_pixels() {
    var a = panel_t{}
    var b = panel_t{}
    var t = twins(core.app_runner_app_for(&a), core.app_runner_app_for(&b), 320.0, 240.0, 1.5, 3, 'moving shadow')
    t.step(nothing)
    // The pixel on the left sees the horizontal move; the one above the center sees spread.
    var left = pixel_of(&t.partial, 6, 66)
    var above = pixel_of(&t.partial, 120, 12)
    var to_card = fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = 80.0
        c.input.pointer_y = 45.0
    }
    t.step(to_card)
    var moving = t.step(to_card)
    tk.check(moving.damaged < 320.0 * 240.0 / 2.0, 'moving shadow: partial redraw')
    tk.check(pixel_of(&t.partial, 6, 66) != left, 'moving shadow: the shadow moves')
    tk.check(pixel_of(&t.partial, 120, 12) != above, 'moving shadow: spread changes')

    t.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = true
        c.input.pointer_x = 80.0
        c.input.pointer_y = 45.0
        c.input.scroll = 34.0
    })
    tk.check(a.top < 0.0, 'moving shadow: the box crosses the scroll clip')
    a.hide_shadow = true
    b.hide_shadow = true
    t.step(fn(ptr<core.context_core_t> c) {
        c.input.has_pointer = false
    })
    t.deinit()
}

// ---------------------------------------------------------------------------
// custom_paint_runs_only_for_what_is_redrawn
// ---------------------------------------------------------------------------

// A custom area with a revision, and a square elsewhere that may reach into it.
type chart_t:core.app_paint_t = struct {
    f32 square_x
    f32 square_y
    u32 revision
    int painted
}

pub fn chart_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var square = core.style_default().set_absolute().left(self.square_x).top(self.square_y).size(core.sizing_fixed(8.0), core.sizing_fixed(8.0))
    ui.container(core.style_stack().fill()).children(fn(ptr<core.ui_core_t> ui) {
        ui.custom_area(0 as u32, core.sizing_fixed(60.0), core.sizing_fixed(40.0)).revision(self.revision as u64).show()
        ui.container(square.bg(r.color_hex(0x28538b))).children(fn(ptr<core.ui_core_t> ui) {})
    })
}

pub fn chart_t.paint(*self, u32 tag, ptr<r.frame_t> frame, r.rect_t rect):void {
    self.painted += 1
    frame.rect(rect, r.color_hex(0x438af2 + self.revision))
}

fn custom_paint_runs_only_for_what_is_redrawn() {
    var a = chart_t{square_x: 120.0, square_y: 20.0}
    var b = chart_t{square_x: 120.0, square_y: 20.0}
    var t = twins(core.app_runner_app_with_paint(&a), core.app_runner_app_with_paint(&b), 200.0, 100.0, 1.25, 1, 'custom paint')
    t.step(nothing)
    // A change elsewhere, one reaching into the area and leaving it, and the area's own.
    [f32; 4] xs = [150.0, 56.0, 150.0, 150.0]
    [f32; 4] ys = [70.0, 36.0, 70.0, 70.0]
    [u32; 4] revisions = [0, 0, 0, 1]
    [int; 4] painted = [0, 1, 1, 1]
    var k = 0
    for k < 4 {
        a.square_x = xs[k]
        a.square_y = ys[k]
        a.revision = revisions[k]
        a.painted = 0
        b.square_x = xs[k]
        b.square_y = ys[k]
        b.revision = revisions[k]
        b.painted = 0
        t.step(nothing)
        tk.check(a.painted == painted[k], tk.cat('custom paint: painted only when redrawn, case ', tk.itoa(k)))
        k += 1
    }
    t.deinit()
}

// ---------------------------------------------------------------------------
// scrolled_content_matches_full_frames
// ---------------------------------------------------------------------------

// Cards with shadows, which cost more to draw again than to copy, one of them changing.
type feed_t:core.app_t = struct {
    u32 tick
    bool on
    r.rect_t toggle
}

pub fn feed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().w_fill().h_px(36.0).px(12.0).bg(r.color_hex(0xf3f4f6)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('动态 Feed').show()
    })
    // Tags, scrolled sideways.
    ui.scroll().flex_row().w_fill().h_px(64.0).p(8.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 12 {
            var tag = ui.row().w_px(96.0).h_px(40.0).px(8.0).bg_surface().rounded_md()
            tag.shadow_sm().children(fn(ptr<core.ui_core_t> ui) {
                var start = ui.text_mark()
                ui.write_str('标签 ')
                ui.write_int(k)
                ui.text_written(start).show()
            })
            k += 1
        }
    })
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(12.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < 18 {
                // Sixths of a pixel put edges and text on half physical pixels at 3×.
                var pad = 10.0 + ((i % 5) as f32) / 6.0
                var card = ui.column().w_fill().p(pad).gap(4.0).bg_surface().rounded_md()
                card.shadow_sm().children(fn(ptr<core.ui_core_t> ui) {
                    var title = ui.text_mark()
                    ui.write_str('卡片 Card ')
                    ui.write_int(i)
                    ui.heading_from(core.ui_core_range_t{start: title, end: ui.text_mark()}).show()
                    if i == 2 {
                        var tick = ui.text_mark()
                        ui.write_str('Tick ')
                        ui.write_int(self.tick as int)
                        ui.text_written(tick).show()
                    } else {
                        ui.text('中文测试内容').show()
                    }
                    if i % 3 == 0 {
                        var action = ui.text_mark()
                        ui.write_str('Action ')
                        ui.write_int(i)
                        ui.button_written(action).show()
                    }
                    if i == 1 { self.toggle = ui.switch_mut(&self.on, '开关').response().rect() }
                })
                i += 1
            }
            ui.scroll().w_fill().h_px(90.0).children(fn(ptr<core.ui_core_t> ui) {
                var j = 0
                for j < 12 {
                    var start = ui.text_mark()
                    ui.write_str('Nested 嵌套 ')
                    ui.write_int(j)
                    ui.text_written(start).show()
                    j += 1
                }
            })
        })
    })
}

fn scrolled_content_matches_full_frames() {
    var w = 360.0 as f32
    var h = 520.0 as f32
    // A top inset of a fraction of a pixel puts the edges of the scroll areas inside pixels.
    [f32; 5] scales = [1.0, 2.0, 2.0, 1.5, 3.0]
    [f32; 5] tops = [0.0, 0.0, 0.25, 0.4, 0.0]
    var s = 0
    for s < 5 {
        var scale = scales[s]
        var top = tops[s]
        var buffers = 1
        for buffers <= 3 {
            var a = feed_t{}
            var b = feed_t{}
            var name = tk.cat3('scrolled content: scale case ', tk.itoa(s), tk.cat(' buffers ', tk.itoa(buffers)))
            var t = twins(core.app_runner_app_for(&a), core.app_runner_app_for(&b), w, h, scale, buffers, name)
            t.each(fn(ptr<core.context_core_t> c) {
                c.set_insets(core.edges_t{top: top})
            })
            var k = 0
            for k <= buffers {
                t.step(nothing)
                k += 1
            }
            // Pixels are copied at any scale, whatever the edges of the scroll areas.
            [f32; 4] dxs = [30.0, 45.0, -20.0, 60.0]
            k = 0
            for k < 4 {
                var dx = dxs[k]
                var damaged = t.step(fn(ptr<core.context_core_t> c) {
                    c.input.has_pointer = true
                    c.input.pointer_x = 180.0
                    c.input.pointer_y = 70.0
                    c.input.scroll_x = dx
                }).damaged
                tk.check(damaged < w * 64.0 / 2.0, tk.cat(name, ': the tags scroll by copying'))
                k += 1
            }
            // Drag the switch just above the area, under the 36 high bar and the 64 high tags: the
            // knob's shadow still reaches into it.
            var dy = a.toggle.y + a.toggle.h - (100.0 + top) + 0.5 / scale
            t.drag(180.0, 300.0, dy)
            [f32; 8] drags = [18.0, 23.4, 41.7, -12.1, -35.6, 55.0, -28.0, 28.0]
            k = 0
            for k < 8 {
                a.tick += 1
                b.tick += 1
                var damaged = t.drag(180.0, 300.0, drags[k]).damaged
                tk.check(damaged < w * h * 0.45, tk.cat(name, ': the cards scroll by copying'))
                k += 1
            }
            t.lift()
            var wheel = vec<f32>.alloc(&ac.heap, 0.0, 0)
            wheel.push(24.0)
            wheel.push(30.0)
            wheel.push(-26.0)
            wheel.push(-18.0)
            wheel.push(40.0)
            t.wheel(120.0, 260.0, wheel)
            t.deinit()
            buffers += 1
        }
        s += 1
    }
}

// ---------------------------------------------------------------------------
// content_on_half_pixels_scrolls_past_the_window_top_as_drawn_again
// ---------------------------------------------------------------------------

// Quarters of logical pixels put edges and icons on half physical pixels at 2×.
type quarters_t:core.app_t = struct {
    int unused
}

pub fn quarters_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(1.25).gap(0.75).children(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < 40 {
                var card = ui.row().w_fill().p(1.25).gap(4.0).bg_surface()
                card.rounded_md().shadow_sm().children(fn(ptr<core.ui_core_t> ui) {
                    ui.icon(icons.ICON_FILE).show()
                    var start = ui.text_mark()
                    ui.write_str('Row ')
                    ui.write_int(i)
                    ui.write_str(' crosses the top of the window')
                    ui.text_written(start).show()
                })
                i += 1
            }
        })
    })
}

fn content_on_half_pixels_scrolls_past_the_window_top_as_drawn_again() {
    var w = 320.0 as f32
    var h = 480.0 as f32
    var buffers = 1
    for buffers <= 3 {
        var a = quarters_t{}
        var b = quarters_t{}
        var name = tk.cat('half pixels: buffers ', tk.itoa(buffers))
        var t = twins(core.app_runner_app_for(&a), core.app_runner_app_for(&b), w, h, 2.0, buffers, name)
        var k = 0
        for k <= buffers {
            t.step(nothing)
            k += 1
        }
        // Three physical pixels at a time: each row crosses the top in view, and is copied.
        k = 0
        for k < 32 {
            var damaged = t.drag(160.0, 240.0, 1.5).damaged
            tk.check(damaged < w * h / 10.0, tk.cat(name, ': copied as it scrolls'))
            k += 1
        }
        t.lift()
        t.deinit()
        buffers += 1
    }
}

fn main() {
    rebuilding_a_bitmap_from_reused_pixels_repaints_it()
    partial_frames_match_full_frames()
    transparent_partial_frames_match_full_frames()
    text_overflowing_its_squeezed_box_is_fully_redrawn()
    tight_text_is_fully_redrawn_when_its_color_changes()
    a_moving_box_shadow_leaves_no_stale_pixels()
    custom_paint_runs_only_for_what_is_redrawn()
    scrolled_content_matches_full_frames()
    content_on_half_pixels_scrolls_past_the_window_top_as_drawn_again()
    tk.report('partial')
}
