import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/rounded_clip.rs: containers with `clip` and a corner radius clip their
// children to the rounded corners.

fn pixel(ptr<core.offscreen_t> target, u32 x, u32 y):u32 {
    var snap = target.snapshot()
    return snap.pixels[(y * snap.width + x) as int]
}

// A runner of `app` drawn into `target`, its clock its own.
type drawn_t = struct {
    core.app_runner_t runner
    f64 now
}

fn drawn(core.app_runner_app_t app, f32 w, f32 h):drawn_t {
    var d = drawn_t{runner: core.app_runner_new_theme(app, w, h, tk.theme_light()), now: 1.0}
    d.runner.start()
    return d
}

// Context::frame: a frame of the app into `target`.
fn drawn_t.frame(*self, ptr<core.offscreen_t> target):core.frame_output_t {
    self.now += 1.0 / 60.0
    return target.frame(&self.runner, self.now)
}

fn abs_diff(u32 a, u32 b):u32 {
    if a > b { return a - b }
    return b - a
}

// ---------------------------------------------------------------------------
// rounded_overflow_hidden_clips_children_borders_nested_and_toggling
// ---------------------------------------------------------------------------

type scene_t:core.app_paint_t = struct {
    bool clip
    f32 radius
    core.bitmap_t photo
    r.path_t path
}

pub fn scene_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var red = r.color_hex(0xdc2626)
    var blue = r.color_hex(0x2563eb)
    var green = r.color_hex(0x16a34a)
    var black = r.color_hex(0x111111)

    ui.column().p(8.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            // 1. Plain rounded clipped box with a square opaque child (must not hoist to base).
            var box1 = core.style_column().size(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).rounded(self.radius)
            if self.clip { box1 = box1.overflow_hidden() }
            ui.container(box1).children(fn(ptr<core.ui_core_t> ui) {
                ui.container(core.style_column().fill().bg(red)).show()
            })

            // 2. Bordered rounded clipped box with full-bleed child, image, text and path.
            ui.column().size(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).bg(blue).border(2.0, black).rounded(14.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.stack().fill().children(fn(ptr<core.ui_core_t> ui) {
                    ui.image(self.photo).size(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).show()
                    ui.canvas(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).paint(fn(ptr<core.painter_t> p) {
                        self.path.clear()
                        self.path.move_to(0.0, 0.0)
                        self.path.line_to(60.0, 0.0)
                        self.path.line_to(60.0, 60.0)
                        self.path.line_to(0.0, 60.0)
                        self.path.close()
                        p.fill_path(self.path, r.FILL_RULE_NON_ZERO, green.alpha(0.3))
                    })
                    ui.text('WWWW').text_size(24.0).text_color(r.color_hex(0xffffff)).show()
                })
            })

            // 3. Odd-dimension full circle clipping a square image.
            ui.column().size(core.sizing_fixed(41.0), core.sizing_fixed(41.0)).rounded_full().overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.image(self.photo).size(core.sizing_fixed(41.0), core.sizing_fixed(41.0)).show()
            })
        })

        ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            // 4. Nested rounded clips sharing the top-left corner.
            ui.column().size(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).bg(blue).rounded(16.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.column().size(core.sizing_fixed(36.0), core.sizing_fixed(36.0)).rounded(8.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                    ui.container(core.style_column().fill().bg(red)).show()
                })
            })

            // 5. Opaque custom area inside a rounded clip must keep the background in corners.
            ui.column().size(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).rounded(16.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.custom_area(1 as u32, core.sizing_fixed(60.0), core.sizing_fixed(60.0)).opaque().show()
            })

            // 6. Translucent rounded container must apply opacity once to its children.
            ui.column().size(core.sizing_fixed(40.0), core.sizing_fixed(40.0)).rounded(10.0).opacity(0.5).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.container(core.style_column().fill().bg(r.color_hex(0x000000))).show()
            })
        })
    })
}

pub fn scene_t.paint(*self, u32 key, ptr<r.frame_t> frame, r.rect_t rect):void {
    frame.rect(rect, r.color_hex(0xf59e0b))
}

type direct_t:core.app_t = struct {
    int unused
}

pub fn direct_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.container(core.style_column().size(core.sizing_fixed(60.0), core.sizing_fixed(60.0)).rounded(14.0).bg(r.color_hex(0xdc2626))).show()
    })
}

fn rounded_overflow_hidden_clips_children_borders_nested_and_toggling() {
    [u8; 16] red4 = [220, 38, 38, 255, 220, 38, 38, 255, 220, 38, 38, 255, 220, 38, 38, 255]
    var photo = core.bitmap_from_rgba(2, 2, &red4[0] as anyptr, 16).bitmap
    var target = core.offscreen_new(220.0, 150.0, 1.0)
    var app = scene_t{clip: true, radius: 14.0, photo: photo, path: r.path_new()}
    var ctx = drawn(core.app_runner_app_with_paint(&app), 220.0, 150.0)
    ctx.frame(&target)
    var bg = pixel(&target, 1, 1)

    // 1. Box 1 at (8, 8): the same pixels as a rounded box of its child's color.
    var plain = direct_t{}
    var direct = core.offscreen_new(220.0, 150.0, 1.0)
    var dctx = drawn(core.app_runner_app_for(&plain), 220.0, 150.0)
    dctx.frame(&direct)
    var differ = 0
    u32 y = 8
    for y < 68 {
        u32 x = 8
        for x < 68 {
            if pixel(&target, x, y) != pixel(&direct, x, y) { differ += 1 }
            x += 1
        }
        y += 1
    }
    tk.check(differ == 0, 'rounded clip: box 1 matches a rounded rect')

    // 2. Bordered box at (76, 8, 60, 60): corners show backdrop, border stays intact over children.
    tk.check(pixel(&target, 77, 9) == bg, 'rounded clip: box 2 top left corner')
    tk.check(pixel(&target, 134, 66) == bg, 'rounded clip: box 2 bottom right corner')
    tk.check(pixel(&target, 106, 8) == 0xff111111, 'rounded clip: top border intact')
    tk.check(pixel(&target, 106, 67) == 0xff111111, 'rounded clip: bottom border intact')
    tk.check(pixel(&target, 76, 38) == 0xff111111, 'rounded clip: left border intact')
    tk.check(pixel(&target, 135, 38) == 0xff111111, 'rounded clip: right border intact')

    // 3. Odd 41×41 circle at (144, 18) (centered in the 60px row): corners show backdrop, center
    // shows the red photo.
    tk.check(pixel(&target, 145, 19) == bg, 'rounded clip: circle top left corner')
    tk.check(pixel(&target, 183, 57) == bg, 'rounded clip: circle bottom right corner')
    tk.check(pixel(&target, 164, 38) == 0xffdc2626, 'rounded clip: circle center')

    // 4. Nested rounded clips at (8, 76): outer top-left corner shows backdrop, inner bottom-right
    // corner shows outer blue, inner center shows red.
    tk.check(pixel(&target, 9, 77) == bg, 'rounded clip: nested outer corner')
    tk.check(pixel(&target, 43, 111) == 0xff2563eb, 'rounded clip: nested inner corner')
    tk.check(pixel(&target, 26, 94) == 0xffdc2626, 'rounded clip: nested inner center')

    // 5. Opaque custom area at (76, 76): corners show backdrop (not skipped by cover), center gold.
    tk.check(pixel(&target, 77, 77) == bg, 'rounded clip: custom area corner')
    tk.check(pixel(&target, 106, 106) == 0xfff59e0b, 'rounded clip: custom area center')

    // 6. Faded rounded container at (144, 76): corner clipped, child blended at 0.5 (not 0.25).
    tk.check(pixel(&target, 145, 77) == bg, 'rounded clip: faded corner')
    var mid = pixel(&target, 164, 96) & 0xff
    var bg_ch = bg & 0xff
    tk.check(abs_diff(mid, bg_ch / 2) <= 2, 'rounded clip: opacity applied once')

    // Toggling `clip` off and back on damages and updates the corners without a full invalidation.
    app.clip = false
    tk.check(ctx.frame(&target).damaged > 0.0, 'rounded clip: clip off damages')
    tk.check(pixel(&target, 9, 9) == 0xffdc2626, 'rounded clip: clip off shows the corner')

    app.clip = true
    tk.check(ctx.frame(&target).damaged > 0.0, 'rounded clip: clip on damages')
    tk.check(pixel(&target, 9, 9) == bg, 'rounded clip: clip on hides the corner')

    // Changing radius damages and updates the clip shape.
    app.radius = 24.0
    tk.check(ctx.frame(&target).damaged > 0.0, 'rounded clip: a new radius damages')
    tk.check(pixel(&target, 14, 14) == bg, 'rounded clip: a new radius clips')
}

// ---------------------------------------------------------------------------
// rounded_clips_and_scroll_areas_match_full_frames_on_partial_and_transparent
// ---------------------------------------------------------------------------

type feed_t:core.app_t = struct {
    u32 tick
    f32 opacity
}

pub fn feed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var accent = r.color_hex(0x16a34a)
    if self.tick % 2 == 0 { accent = r.color_hex(0x2563eb) }
    ui.column().fill().p(8.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        // 1. Rounded bordered scroll area with full-bleed colored rows.
        ui.scroll().w_fill().h_px(84.0).bordered().rounded(12.0).bg_surface().children(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < 12 {
                var bg = r.color_hex(0xf3f4f6)
                if i % 2 == 0 { bg = accent }
                ui.row().w_fill().h_px(24.0).px(8.0).bg(bg).children(fn(ptr<core.ui_core_t> ui) {
                    var start = ui.text_mark()
                    ui.write_str('Row ')
                    ui.write_int(i)
                    ui.write_str(' tick ')
                    ui.write_int(self.tick as int)
                    ui.text_written(start).show()
                })
                i += 1
            }
        })

        // 2. Opaque square scroll area nested inside a rounded-clipped parent (must not blit stale
        // rounded corners when scrolled).
        ui.column().w_fill().h_px(84.0).rounded(14.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
            ui.scroll().fill().bg_surface().children(fn(ptr<core.ui_core_t> ui) {
                var i = 0
                for i < 12 {
                    ui.column().w_fill().p(6.0).bg_surface().rounded_md().shadow_sm().children(fn(ptr<core.ui_core_t> ui) {
                        var start = ui.text_mark()
                        ui.write_str('Nested card ')
                        ui.write_int(i)
                        ui.text_written(start).show()
                    })
                    i += 1
                }
            })
        })

        // 3. Plain scroll area containing shadowed rounded-clipped cards (scroll-blit path).
        ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
            ui.column().w_fill().p(4.0).gap(6.0).children(fn(ptr<core.ui_core_t> ui) {
                var i = 0
                for i < 14 {
                    var card = ui.column().w_fill().h_px(44.0).rounded(10.0).bordered().shadow_sm().opacity(self.opacity).overflow_hidden()
                    card.children(fn(ptr<core.ui_core_t> ui) {
                        ui.row().fill().px(8.0).bg(accent).children(fn(ptr<core.ui_core_t> ui) {
                            var start = ui.text_mark()
                            ui.write_str('Card ')
                            ui.write_int(i)
                            ui.write_str(' (')
                            ui.write_int(self.tick as int)
                            ui.write_str(')')
                            ui.text_written(start).text_color(r.color_hex(0xffffff)).show()
                        })
                    })
                    i += 1
                }
            })
        })
    })
}

// The partial and full sides of one run.
type clip_pair_t = struct {
    core.offscreen_t partial
    core.app_runner_t partial_ctx
    core.offscreen_t full
    core.app_runner_t full_ctx
    int ms
    string name
}

fn clip_pair_t.input(*self, bool has_pointer, f32 x, f32 y, f32 dy) {
    var p = &self.partial_ctx.ui.ctx.input
    p.has_pointer = has_pointer
    p.pointer_x = x
    p.pointer_y = y
    p.scroll = dy
    var f = &self.full_ctx.ui.ctx.input
    f.has_pointer = has_pointer
    f.pointer_x = x
    f.pointer_y = y
    f.scroll = dy
}

fn clip_pair_t.step(*self) {
    self.ms += 16
    var now = 1.0 + (self.ms as f64) / 1000.0
    self.partial.frame(&self.partial_ctx, now)
    self.full.invalidate()
    self.full.frame(&self.full_ctx, now)
    var a = &self.partial.target.pixels
    var b = &self.full.target.pixels
    var differ = 0
    if a.len() != b.len() { differ = 1 }
    var i = 0
    for differ == 0 && i < a.len() {
        if (*a)[i] != (*b)[i] { differ += 1 }
        i += 1
    }
    tk.check(differ == 0, tk.cat3(self.name, ' at ms ', tk.itoa(self.ms)))
}

fn clip_run(f32 scale, bool transparent, int buffers) {
    var a = feed_t{opacity: 0.75}
    var b = feed_t{opacity: 0.75}
    var make_partial = core.offscreen_new(240.0, 320.0, scale)
    var make_full = core.offscreen_new(240.0, 320.0, scale)
    if transparent {
        make_partial = core.offscreen_new_transparent(240.0, 320.0, scale)
        make_full = core.offscreen_new_transparent(240.0, 320.0, scale)
    }
    var p = clip_pair_t{
        partial: make_partial.with_buffers(buffers),
        partial_ctx: core.app_runner_new_theme(core.app_runner_app_for(&a), 240.0, 320.0, tk.theme_light()),
        full: make_full,
        full_ctx: core.app_runner_new_theme(core.app_runner_app_for(&b), 240.0, 320.0, tk.theme_light()),
        name: tk.cat3('rounded clips and scroll areas: scale ', tk.itoa((scale * 10.0) as int), tk.cat(' buffers ', tk.itoa(buffers))),
    }
    p.partial_ctx.start()
    p.full_ctx.start()
    var k = 0
    for k <= buffers {
        p.step()
        k += 1
    }
    // Scroll the rounded scroll area itself.
    [f32; 3] first = [11.0, 19.0, -7.0]
    k = 0
    for k < 3 {
        a.tick += 1
        b.tick += 1
        p.input(true, 120.0, 48.0, first[k])
        p.step()
        k += 1
    }
    // Scroll the opaque scroll area inside the rounded-clipped parent.
    [f32; 3] second = [17.0, 29.0, -13.0]
    k = 0
    for k < 3 {
        p.input(true, 120.0, 140.0, second[k])
        p.step()
        k += 1
    }
    // Scroll the feed of shadowed rounded-clipped cards.
    [f32; 3] third = [15.5, 23.0, -9.5]
    k = 0
    for k < 3 {
        a.tick += 1
        b.tick += 1
        p.input(true, 120.0, 250.0, third[k])
        p.step()
        k += 1
    }
    k = 0
    for k <= buffers {
        p.input(false, 0.0, 0.0, 0.0)
        p.step()
        k += 1
    }
    p.partial.target.pixels.deinit()
    p.full.target.pixels.deinit()
}

fn rounded_clips_and_scroll_areas_match_full_frames_on_partial_and_transparent() {
    clip_run(1.0, false, 3)
    clip_run(1.5, false, 2)
    clip_run(2.0, true, 3)
}

// ---------------------------------------------------------------------------
// translucent_rounded_borders_blend_each_pixel_once_at_any_position
// ---------------------------------------------------------------------------

type borders_t:core.app_t = struct {
    int unused
}

pub fn borders_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().children(fn(ptr<core.ui_core_t> ui) {
        [f32; 4] xs = [10.0, 10.33, 10.5, 10.7]
        var k = 0
        for k < 4 {
            ui.row().h_px(50.0).pl(xs[k]).items_start().children(fn(ptr<core.ui_core_t> ui) {
                var half = r.color_hex(0x000000).alpha(0.5)
                ui.row().size(core.sizing_fixed(60.0), core.sizing_fixed(40.0)).rounded(6.0).border(2.0, half).show()
            })
            k += 1
        }
    })
}

fn translucent_rounded_borders_blend_each_pixel_once_at_any_position() {
    [f32; 2] scales = [1.0, 1.25]
    var s = 0
    for s < 2 {
        var scale = scales[s]
        var target = core.offscreen_new(100.0, 200.0, scale)
        var app = borders_t{}
        var ctx = drawn(core.app_runner_app_for(&app), 100.0, 200.0)
        ctx.frame(&target)
        [f32; 4] xs = [10.0, 10.33, 10.5, 10.7]
        var row = 0
        for row < 4 {
            var x = xs[row]
            // Along the inner row of the top border, which starts on the nearest pixel, across
            // where the corners meet it.
            var y = ((row as f32) * 50.0 * scale + 0.5) as u32 + 1
            var from = ((x + 5.0) * scale) as u32
            var to = ((x + 55.0) * scale) as u32
            var bad = 0
            var px = from
            for px < to {
                var shade = pixel(&target, px, y) & 0xff
                if shade < 120 || shade > 135 { bad += 1 }
                px += 1
            }
            tk.check(bad == 0, tk.cat3('translucent borders: row ', tk.itoa(row), tk.cat(' scale x100 ', tk.itoa((scale * 100.0) as int))))
            row += 1
        }
        target.target.pixels.deinit()
        s += 1
    }
}

// ---------------------------------------------------------------------------
// a_rounded_clip_border_matches_the_display_scale_under_a_subtree_scale
// ---------------------------------------------------------------------------

// A fractional rounded-clip border draws the same width under a subtree scale as at the same
// display scale.
type box_app_t:core.app_t = struct {
    f32 zoom
    bool child
    f32 width
}

pub fn box_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.stack().fill().scale(self.zoom).children(fn(ptr<core.ui_core_t> ui) {
        var style = core.style_column().size(core.sizing_fixed(100.0), core.sizing_fixed(60.0)).rounded(8.0).overflow_hidden().bg(r.color_hex(0xffffff)).border(self.width, r.color_hex(0xff0000))
        ui.container(style).children(fn(ptr<core.ui_core_t> ui) {
            if self.child { ui.row().size(core.sizing_fixed(1.0), core.sizing_fixed(1.0)).show() }
        })
    })
}

fn box_draw(f32 dpi, f32 zoom, bool child, f32 width):vec<u32> {
    var app = box_app_t{zoom: zoom, child: child, width: width}
    var setup = tk.setup_new().size(240.0 / dpi, 160.0 / dpi).scale(dpi)
    var h = tk.harness_with(setup, core.app_runner_app_for(&app))
    h.settle()
    return h.snapshot().pixels
}

fn box_diff(bool child, f32 width):int {
    var a = box_draw(2.0, 1.0, child, width)
    var b = box_draw(1.0, 2.0, child, width)
    tk.check(a.len() == b.len(), 'rounded clip border: the same size')
    var differ = 0
    var i = 0
    for i < a.len() && i < b.len() {
        if a[i] != b[i] { differ += 1 }
        i += 1
    }
    return differ
}

fn a_rounded_clip_border_matches_the_display_scale_under_a_subtree_scale() {
    tk.check(box_diff(true, 0.5) == 0, 'rounded clip border: half a pixel under a subtree scale')
    tk.check(box_diff(true, 1.5) == 0, 'rounded clip border: a pixel and a half under a subtree scale')
}

// ---------------------------------------------------------------------------
// a_rounded_clip_keeps_its_inset_focus_ring_over_its_children
// ---------------------------------------------------------------------------

// A rounded clip keeps its inset focus ring over its children at the window edge.
type card_t:core.app_t = struct {
    bool child
    f32 strength
}

pub fn card_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var style = core.style_column().size(core.sizing_fixed(100.0), core.sizing_fixed(60.0)).rounded(8.0).overflow_hidden().bg(r.color_hex(0xffffff)).focus_ring(ui.theme, self.strength)
    ui.container(style).children(fn(ptr<core.ui_core_t> ui) {
        if self.child { ui.row().size(core.sizing_fixed(1.0), core.sizing_fixed(1.0)).show() }
    })
}

fn card_sample(bool child, f32 strength):u32 {
    var app = card_t{child: child, strength: strength}
    var h = tk.harness_with(tk.setup_new().size(240.0, 160.0), core.app_runner_app_for(&app))
    h.settle()
    return h.snapshot().pixels[50]
}

fn a_rounded_clip_keeps_its_inset_focus_ring_over_its_children() {
    tk.check(card_sample(false, 0.0) != card_sample(false, 1.0), 'focus ring: shown without children')
    tk.check(card_sample(true, 0.0) != card_sample(true, 1.0), 'focus ring: shown over children')
}

fn main() {
    rounded_overflow_hidden_clips_children_borders_nested_and_toggling()
    rounded_clips_and_scroll_areas_match_full_frames_on_partial_and_transparent()
    translucent_rounded_borders_blend_each_pixel_once_at_any_position()
    a_rounded_clip_border_matches_the_display_scale_under_a_subtree_scale()
    a_rounded_clip_keeps_its_inset_focus_ring_over_its_children()
    tk.report('rounded_clip')
}
