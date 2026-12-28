import allocator as ac
import cpui.src.core
import cpui.src.font.{text_antialias_system}
import cpui.src.testkit as tk

// Unit tests of crates/cpui/src/offscreen.rs: a context draws any target alike, and a transparent
// target keeps what an opaque one draws over the background.

type card_t:core.app_t = struct {
    int frames
}

pub fn card_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.frames += 1
    ui.column().p(24.0).children(fn(ptr<core.ui_core_t> ui) {
        var card = ui.column().p(12.0).rounded_md().shadow_md().bg_surface()
        card.children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Overlay').show()
        })
    })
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

fn copy_pixels(vec<u32> pixels):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var i = 0
    for i < pixels.len() {
        out.push(pixels[i])
        i += 1
    }
    return out
}

fn a_context_draws_a_new_target_as_it_drew_the_first() {
    var card = card_t{}
    // Context::new(Theme::dark()): one context for both targets.
    var ctx = core.app_runner_new_theme(core.app_runner_app_for(&card), 160.0, 100.0, tk.theme_dark())
    ctx.start()
    var target = core.offscreen_new(160.0, 100.0, 1.0)
    target.frame(&ctx, 1.0)
    var first = copy_pixels(target.snapshot().pixels)
    var again = core.offscreen_new(160.0, 100.0, 1.0)
    again.frame(&ctx, 1.0)
    tk.check(same_pixels(again.snapshot().pixels, first), 'a new target is drawn as the first')
}

fn abs_diff(u32 a, u32 b):u32 {
    if a > b { return a - b }
    return b - a
}

fn a_transparent_frame_over_the_background_is_the_opaque_frame() {
    var theme = tk.theme_dark()
    var card_a = card_t{}
    var drawn_ctx = core.app_runner_new_theme(core.app_runner_app_for(&card_a), 160.0, 100.0, theme)
    drawn_ctx.start()
    var opaque = core.offscreen_new(160.0, 100.0, 2.0)
    opaque.frame(&drawn_ctx, 1.0)
    var card_b = card_t{}
    var ctx = core.app_runner_new_theme(core.app_runner_app_for(&card_b), 160.0, 100.0, theme)
    ctx.start()
    var target = core.offscreen_new_transparent(160.0, 100.0, 2.0)
    target.frame(&ctx, 1.0)

    var drawn = opaque.snapshot()
    var kept = target.snapshot()
    tk.check((kept.pixels[0] >> 24) == 0, 'empty pixels are clear')
    var background = drawn.pixels[0]
    // Composited over the background; 8-bit premultiplied color is off by at most one.
    var matches = kept.pixels.len() == drawn.pixels.len()
    var i = 0
    for matches && i < kept.pixels.len() {
        var k = kept.pixels[i]
        var d = drawn.pixels[i]
        var alpha = k >> 24
        [u32; 3] shifts = [16, 8, 0]
        var j = 0
        for j < 3 {
            var c = (k >> shifts[j]) & 0xff
            var b = (background >> shifts[j]) & 0xff
            var e = (d >> shifts[j]) & 0xff
            if abs_diff(c + ((255 - alpha) * b + 127) / 255, e) > 1 { matches = false }
            j += 1
        }
        i += 1
    }
    tk.check(matches, 'the transparent frame over the background is the opaque frame')

    tk.check(target.frame(&ctx, 1.0).damaged == 0.0, 'an unchanged frame damages nothing')
    ctx.ui.ctx.set_text_antialias(text_antialias_system())
    tk.check(target.frame(&ctx, 1.0).damaged > 0.0, 'another text antialiasing redraws')
    target.invalidate()
    tk.check(target.frame(&ctx, 1.0).damaged > 0.0, 'an invalidated target redraws')
}

fn main() {
    a_context_draws_a_new_target_as_it_drew_the_first()
    a_transparent_frame_over_the_background_is_the_opaque_frame()
    tk.report('u_offscreen')
}
