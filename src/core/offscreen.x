mod core

import cpui.src.font.{font_catalog_t, font_set_t, font_system_t, text_antialias_t}
import cpui.src.render

// Offscreen { renderer }: target.state is the renderer's state, the one copy of it.
pub type offscreen_t = struct {
    render.renderer_software_t target
    font_catalog_t font_catalog
    font_system_t font_system
    bool initialized
    // Offscreen::with_hinting (platform default is off on macOS, on elsewhere).
    bool hinting
    // Offscreen::with_buffers: 0 keeps the renderer default.
    int buffers
    // True when built through Offscreen::with_fonts (font set still owned by
    // the renderer's font system; the target state is otherwise identical).
    bool custom_fonts
    // Renderer::set_font_system: the fonts of another renderer this one draws with, so that
    // replacing them there replaces them here too; null draws with `font_system`.
    ptr<font_system_t> shared
    // What its frames paint text with: the system fonts, `system` set each frame.
    paint_text_source_t text_source
}

// Takes `fonts` over. Apart from its caller, as app_runner_new_theme.
#inline never
fn offscreen_create(f32 width, f32 height, f32 scale, native_font_resources_t fonts, bool custom):offscreen_t {
    var target = render.renderer_software_unhinted(width, height, scale, render.color_hex(0xffffff))
    target.glyphs.use_platform_hinting()
    return offscreen_t{
        target: target,
        text_source: paint_text_source_system(0 as anyptr as ptr<font_system_t>, 4),
        initialized: true,
        hinting: target.glyphs.hinting,
        custom_fonts: custom,
        font_catalog: fonts.catalog,
        font_system: fonts.system,
    }
}

// Frees the picture, what drawing it kept, and the fonts unless another holds them. A renderer that was given them
// (set_font_system) goes first.
pub fn offscreen_t.deinit(*self):void {
    self.target.deinit()
    self.font_system.release()
}

pub fn offscreen_new(f32 width, f32 height, f32 scale):offscreen_t {
    var fonts = native_font_resources_load(platform_native_backend_name())
    fonts.system.hold()
    return offscreen_create(width, height, scale, fonts, false)
}

pub fn offscreen_new_transparent(f32 width, f32 height, f32 scale):offscreen_t {
    var o = offscreen_new(width, height, scale)
    o.target.state.set_transparent(true)
    return o
}

pub fn offscreen_with_fonts(f32 width, f32 height, f32 scale, font_set_t fonts):offscreen_t {
    var loaded = native_font_resources_load_set(platform_native_backend_name(), fonts)
    return offscreen_create(width, height, scale, loaded, true)
}

// Renderer::set_fonts: text from then on is shaped and drawn with `fonts`; the glyphs and lines of
// the fonts before are not taken for theirs (each loaded set has its own revision).
pub fn offscreen_t.set_fonts(*self, font_set_t fonts):void {
    var loaded = native_font_resources_load_set(platform_native_backend_name(), fonts)
    self.font_catalog = loaded.catalog
    // Renderers sharing the fonts take the new ones up on their next frame (sync_fonts).
    var system = self.fonts()
    system.release()
    *system = loaded.system
    self.custom_fonts = true
    if self.initialized {
        self.target.glyphs.set_fonts()
        self.target.glyphs.fonts_revision = loaded.system.revision
    }
    self.invalidate()
}

// Renderer::font_system: the fonts this renderer draws with, shared with renderers given them
// through set_font_system.
pub fn offscreen_t.fonts(*self):ptr<font_system_t> {
    if self.shared != null { return self.shared }
    return &self.font_system
}

// Renderer::set_font_system: draws with `fonts` from now on, those of another renderer, so that
// replacing them there (set_fonts) replaces them here too. `fonts` must outlive this renderer.
pub fn offscreen_t.set_font_system(*self, ptr<font_system_t> fonts):void {
    self.shared = fonts
    self.invalidate()
}

// Renderer::offscreen's background: the color the image is cleared to.
pub fn offscreen_t.background(self, render.color_t color):offscreen_t { var o = self; o.target.state.set_background(color); return o }

// Renderer::set_text_antialias, on the renderer and its target.
pub fn offscreen_t.set_text_antialias(*self, text_antialias_t antialias):void {
    self.target.state.set_text_antialias(antialias)
}

// Renderer::draw's start, for drawing a frame by hand: the glyphs take up what the fonts changed
// since the last frame, and the frame draws text with the fonts. End it with offscreen_t.end.
pub fn offscreen_t.begin(*self):render.frame_t {
    var fonts = self.fonts()
    if self.target.glyphs.sync_fonts(fonts) { self.target.state.stale = true }
    var frame = self.target.begin()
    frame.fonts = fonts
    return frame
}

// Renderer::draw's end for a frame begun with offscreen_t.begin.
pub fn offscreen_t.end(*self):void {
    self.target.end(true)
}

// Renderer::draw_transparent: draws `paint` once on a clear canvas of `width` × `height` logical
// pixels that keeps alpha, and returns it premultiplied.
pub fn offscreen_t.draw_transparent(*self, f32 width, f32 height, fn(ptr<render.frame_t>):void paint):render.snapshot_t {
    return self.target.draw_transparent(width, height, self.fonts(), paint)
}

// FontPreload: fonts loaded ahead, on any thread, for a renderer made later
// (offscreen_with_preload). `ok` is false when no usable font was found.
pub type font_preload_t = struct {
    bool ok
    native_font_resources_t loaded
}

// The renderers made with the fonts keep them.
pub fn font_preload_t.deinit(*self):void { self.loaded.system.release() }

// FontPreload::new: loads `fonts` as a renderer would.
pub fn font_preload_new(font_set_t fonts):font_preload_t {
    var loaded = native_font_resources_load_set(platform_native_backend_name(), fonts)
    return font_preload_t{ok: loaded.system.ok, loaded: loaded}
}

// Renderer::offscreen_with_preload: an offscreen renderer cleared to `background` that draws with
// fonts loaded ahead.
pub fn offscreen_with_preload(f32 width, f32 height, f32 scale, render.color_t background, font_preload_t preload):offscreen_t {
    var fonts = preload.loaded
    fonts.system.hold()
    return offscreen_create(width, height, scale, fonts, true).background(background)
}

// Offscreen::transparent(mut self, transparent) -> Offscreen.
pub fn offscreen_t.transparent(self, bool transparent):offscreen_t { var o = self; o.target.state.set_transparent(transparent); return o }

pub fn offscreen_t.is_transparent(self):bool {
    return self.target.state.is_transparent()
}

pub fn offscreen_t.invalidate(*self):void {
    self.target.state.invalidate()
}

pub fn offscreen_t.renderer_is_invalidated(self):bool {
    return self.target.state.is_invalidated()
}

pub fn offscreen_t.snapshot(self):render.snapshot_t {
    return self.target.snapshot()
}

pub fn offscreen_t.frame(*self, ptr<app_runner_t> runner, f64 now):frame_output_t {
    if !self.initialized {
        var state = self.target.state
        self.target = render.renderer_software_unhinted(state.width as f32 / state.scale, state.height as f32 / state.scale, state.scale, render.color_hex(0xffffff))
        self.target.glyphs.use_platform_hinting()
        self.target.state = state
        self.text_source = paint_text_source_system(0 as anyptr as ptr<font_system_t>, 4)
        self.initialized = true
    }
    var fonts = self.fonts()
    if self.target.glyphs.sync_fonts(fonts) { self.target.state.stale = true }
    self.text_source.system = fonts
    return (*runner).run_frame_on_target(now, &self.target, &self.text_source, false, platform_native_handle_none())
}

pub fn offscreen_t.snapshot_width(self):u32 {
    if self.target.state.width <= 0 { return 0 as u32 }
    return self.target.state.width as u32
}

pub fn offscreen_t.snapshot_height(self):u32 {
    if self.target.state.height <= 0 { return 0 as u32 }
    return self.target.state.height as u32
}

pub fn offscreen_t.snapshot_size(self):(u32, u32) {
    return (self.snapshot_width(), self.snapshot_height())
}

// Offscreen::with_hinting(self, hinting) -> Offscreen. As in Rust, `self` goes into what is returned, here and in with_buffers.
pub fn offscreen_t.with_hinting(self, bool hinting):offscreen_t {
    var o = self
    if hinting != o.hinting {
        o.hinting = hinting
        o.target.glyphs.deinit()
        o.target.glyphs = render.glyph_cache_new(hinting)
        o.invalidate()
    }
    return o
}

// Offscreen::with_threads(self, threads) -> Offscreen.
pub fn offscreen_t.with_threads(self, int threads):offscreen_t { var o = self; o.target.state.with_threads(threads); return o }

// Offscreen::with_buffers(self, buffers) -> Offscreen.
pub fn offscreen_t.with_buffers(self, int buffers):offscreen_t {
    var o = self
    o.buffers = buffers
    if o.initialized {
        var before = o.target
        var scale = before.state.scale
        o.target = render.renderer_software_with_buffers(before.width as f32 / scale, before.height as f32 / scale, scale, render.color_hex(0xffffff), buffers)
        // The new one takes the state over, and what it was made with goes with the old one.
        var made = o.target.state
        o.target.state = before.state
        before.state = made
        before.deinit()
        o.target.glyphs.hinting = o.hinting
        o.invalidate()
    }
    return o
}
