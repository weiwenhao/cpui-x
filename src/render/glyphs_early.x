mod render

// Glyphs made before a frame asks for them: a program that shows nearly the same at every start notes the glyphs its first
// frame made (glyphs_note), and has them made on another thread at the next start, while the system makes its window
// (glyphs_make_early). Renderers keep glyphs apart, so what was made waits here for the first one that wants it.

import allocator as ac
import cpui.src.font.{font_system_t}

// All that a glyph depends on besides the fonts.
pub type glyph_ask_t = struct {
    glyph_key_t key
    i16 optical
    f32 size_px
}

bool g_glyphs_noting = false
vec<glyph_ask_t> g_glyphs_noted = []
// Null where nothing waits.
ptr<glyph_cache_t> g_glyphs_early = null

// From here on what is made is written down, until glyphs_noted.
pub fn glyphs_note():void {
    g_glyphs_noted = vec<glyph_ask_t>.alloc(&ac.heap, glyph_ask_t{}, 0)
    g_glyphs_noting = true
}

// What was made since glyphs_note, the caller's to free. Glyphs that were made early and not wanted go.
pub fn glyphs_noted():vec<glyph_ask_t> {
    g_glyphs_noting = false
    if g_glyphs_early != null {
        g_glyphs_early.deinit()
        ac.free(g_glyphs_early)
        g_glyphs_early = null
    }
    var noted = g_glyphs_noted
    g_glyphs_noted = vec<glyph_ask_t>.alloc(&ac.heap, glyph_ask_t{}, 0)
    return noted
}

// How many wait for the frame that wants them.
pub fn glyphs_early_waiting():int {
    if g_glyphs_early == null { return 0 }
    var n = 0
    var made = &g_glyphs_early.glyphs.new_gen
    for i in 0..made.entries.len() { if !made.entries[i].gone { n += 1 } }
    return n
}

// Makes glyphs of `system`, which nothing else uses meanwhile.
pub fn glyphs_make_early(ptr<font_system_t> system, vec<glyph_ask_t> asks):void {
    if asks.len() == 0 { return }
    var made = ac.new(glyph_cache_unhinted())
    made.fonts = system
    for i in 0..asks.len() {
        var a = &asks[i]
        var slot = a.key.slot as int
        if slot >= system.slots.len() { continue }
        system.ensure_loaded(slot)
        text_system_make_key(made, system, a.key, a.optical, a.size_px, 4)
    }
    made.free_outlines()
    made.fonts = null
    g_glyphs_early = made
}

// Whether the glyph was made early: `cache` has it then.
fn glyph_take_early(ptr<glyph_cache_t> cache, glyph_key_t key, i16 optical, f32 size_px):bool {
    if g_glyphs_noting { g_glyphs_noted.push(glyph_ask_t{key: key, optical: optical, size_px: size_px}) }
    if g_glyphs_early == null { return false }
    var from = &g_glyphs_early.glyphs.new_gen
    var at = from.find(key, optical)
    if at < 0 { return false }
    if cache.pending != null { cache.pending.flush() }
    var to = &cache.glyphs.new_gen
    var e = from.take_at(at)
    to.add_entry(e)
    to.bytes += e.cost()
    return true
}
