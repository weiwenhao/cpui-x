mod core

// Fonts loaded on another thread, and glyphs made with them there, while the program does something else: the start of a program
// waits for the system most of the time. The window that is to have them gets them as options_t.early.

import allocator as ac
import libc
import cpui.src.font.{font_set_t}
import cpui.src.render

pub type fonts_early_t = struct {
    font_set_t fonts
    vec<render.glyph_ask_t> asks
    native_font_resources_t loaded
    u64 thread
}

fn fonts_early_run(anyptr p):anyptr {
    var e = p as ptr<fonts_early_t>
    if e.thread != 0 { render.parallel_thread_begin() }
    e.loaded = native_font_resources_load_set(platform_native_backend_name(), e.fonts)
    render.glyphs_make_early(&e.loaded.system, e.asks)
    return null
}

// Until the window is made nothing else may load or measure text. `asks` are what render.glyphs_noted gave the time before.
pub fn fonts_load_early(font_set_t fonts, vec<render.glyph_ask_t> asks):ptr<fonts_early_t> {
    var e = ac.new(fonts_early_t{fonts: fonts, asks: asks, thread: 1})
    var thread = 0 as u64
    if render.parallel_threads_available() { thread = render.parallel_thread_spawn(libc.to_cfn(fonts_early_run as anyptr), e as anyptr) }
    e.thread = thread
    return e
}

// Waits for it and frees it.
fn fonts_early_t.take(*self):native_font_resources_t {
    if self.thread == 0 { fonts_early_run(self as anyptr) } else { render.parallel_thread_join(self.thread) }
    var loaded = self.loaded
    self.asks.deinit()
    ac.free(self)
    return loaded
}
