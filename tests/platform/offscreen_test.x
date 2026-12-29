import cpui.src.core
import cpui.src.font.{font_set_default}
import cpui.src.render

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn offscreen_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    (*ui).text_place((*ui).text('Offscreen text'))
}

fn offscreen_dark_pixel_count(render.snapshot_t snapshot):int {
    var count = 0
    var index = 0
    for index < snapshot.pixels.len() {
        var pixel = snapshot.pixels[index]
        if ((pixel >> 16) & 255) < 80 && ((pixel >> 8) & 255) < 80 && (pixel & 255) < 80 { count += 1 }
        index += 1
    }
    return count
}

fn main() {
    // Renderer::offscreen semantics: physical size is width*scale truncated,
    // white background, grayscale antialias, first frame stale.
    var o = core.offscreen_new(200.0 as f32, 100.0 as f32, 2.0 as f32)
    var osz = o.snapshot_size()
    check(osz[0] == 400 as u32 && osz[1] == 200 as u32, 'new physical snapshot size')
    check(o.snapshot_width() == 400 as u32 && o.snapshot_height() == 200 as u32, 'snapshot width/height')
    check(!o.is_transparent(), 'new opaque')
    check(o.renderer_is_invalidated(), 'new starts stale')
    check(o.target.state.background == render.color_hex(0xffffff).argb(), 'white offscreen background')
    check(o.target.state.scale == 2.0 as f32, 'scale stored')
    var default_hinting = core.platform_native_backend_name() != 'appkit-dynamic'
    check(o.hinting == default_hinting && o.target.glyphs.hinting == default_hinting && o.buffers == 0 && !o.custom_fonts, 'default options')

    // Fractional sizes truncate like `(width * scale) as i32`.
    var frac = core.offscreen_new(200.9 as f32, 100.9 as f32, 1.0 as f32)
    check(frac.snapshot_width() == 200 as u32 && frac.snapshot_height() == 100 as u32, 'fractional physical truncates')
    var zero = core.offscreen_new(-3.0 as f32, 0.0 as f32, 2.0 as f32)
    check(zero.snapshot_width() == 0 as u32 && zero.snapshot_height() == 0 as u32, 'negative/zero clamps to empty')

    // new_transparent keeps alpha and still starts stale.
    var t = core.offscreen_new_transparent(320.0 as f32, 240.0 as f32, 2.0 as f32)
    check(t.is_transparent(), 'new_transparent sets flag')
    var tsz = t.snapshot_size()
    check(tsz[0] == 640 as u32 && tsz[1] == 480 as u32, 'transparent target size')
    check(t.renderer_is_invalidated(), 'transparent target starts stale')

    // transparent() builder toggles and marks redraw when the flag changes.
    t.target.state.stale = false
    var t2 = t.transparent(false)
    check(!t2.is_transparent(), 'transparent(false) clears flag')
    check(t2.renderer_is_invalidated(), 'changing transparency invalidates')
    t2.target.state.stale = false
    var t3 = t2.transparent(false)
    check(!t3.renderer_is_invalidated(), 'same transparency does not invalidate')
    check(t3.snapshot_width() == 640 as u32, 'builder preserves geometry')

    // invalidate() redraws all of the next frame.
    check(t.is_transparent(), 'original still transparent')
    t.target.state.stale = false
    t.invalidate()
    check(t.renderer_is_invalidated(), 'invalidate sets stale')

    // with_* rebuild options but preserve transparency and target geometry.
    var th = t.with_threads(1)
    check(th.target.state.threads == 1, 'with_threads sets renderer threads')
    var thsz = th.snapshot_size()
    check(th.is_transparent() && thsz[0] == 640 as u32, 'with_threads preserves target')
    var h = th.with_hinting(true)
    check(h.hinting && h.is_transparent() && h.snapshot_width() == 640 as u32, 'with_hinting preserves target')
    var buf = h.with_buffers(3)
    check(buf.buffers == 3 && buf.is_transparent(), 'with_buffers records buffers')
    check(t.buffers == 0 && t.target.state.threads == 0, 'builders do not mutate original')
    var tf = core.offscreen_with_fonts(160.0 as f32, 80.0 as f32, 1.5 as f32, font_set_default())
    check(tf.custom_fonts && !tf.is_transparent(), 'with_fonts custom flag opaque')
    var tfsz = tf.snapshot_size()
    check(tfsz[0] == 240 as u32 && tfsz[1] == 120 as u32, 'with_fonts physical size')

    var app = core.app_runner_app_new(null, offscreen_ui as core.app_runner_ui_fn_t)
    var runner = core.app_runner_new(app, 80.0 as f32, 40.0 as f32)
    runner.start()
    var target = core.offscreen_new(80.0 as f32, 40.0 as f32, 2.0 as f32)
    var frame0 = target.frame(&runner, 0.0)
    var image = target.snapshot()
    check(frame0.drawn && image.width == 160 && image.height == 80, 'offscreen frame returns a physical pixel snapshot')
    check(offscreen_dark_pixel_count(image) > 0, 'offscreen frame paints text with the font system')
    var frame1 = target.frame(&runner, 0.016667)
    check(frame1.drawn && frame1.damaged == 0.0 && target.target.last_skipped, 'unchanged offscreen frame succeeds without painting')
    var buffered = target.with_hinting(false).with_buffers(3)
    var redraw = buffered.frame(&runner, 0.033333)
    check(redraw.drawn && redraw.damaged > 0.0 && !buffered.target.glyphs.hinting, 'buffer change repaints and preserves hinting')
    check(offscreen_dark_pixel_count(buffered.snapshot()) > 0, 'new buffer contains glyphs even with unchanged UI')
    var alpha = buffered.transparent(true)
    var transparent_frame = alpha.frame(&runner, 0.05)
    check(transparent_frame.drawn && alpha.target.pixel_at(159, 79) == 0, 'transparent frame leaves untouched corner clear')
    var idle = alpha.frame(&runner, 0.066667)
    check(idle.drawn && idle.damaged == 0.0 && alpha.target.last_skipped, 'transparent frame skips unchanged content')

    println('offscreen tests:', g_pass, 'passed,', g_fail, 'failed')
}
