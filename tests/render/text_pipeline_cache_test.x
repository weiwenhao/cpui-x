import allocator as ac
import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_KIND_UI, FONT_PLATFORM_WEB, RASTER_GRAYSCALE, font_catalog_new, font_set_default,
    font_sfnt_open, font_spec_path, font_system_load_catalog,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// Phase 8 cache/perf regression test: global shaped-layout cache hits,
// cache-key correctness, and hashed glyph
// sprite lookup after growth/promotion. Uses the embedded tiny Inter
// subset (A V e U+0301 space + GPOS).
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.004 }
const CACHE_FONT_LEN = 1628

fn main() {
    [u8; CACHE_FONT_LEN] font = [0,1,0,0,0,8,0,128,0,3,0,0,71,80,79,83,112,210,95,93,0,0,5,168,0,0,0,180,99,109,97,112,0,198,3,247,0,0,1,32,0,0,0,84,103,108,121,102,67,235,229,254,0,0,1,132,0,0,4,36,104,101,97,100,47,71,136,138,0,0,0,140,0,0,0,54,104,104,101,97,13,72,9,160,0,0,0,196,0,0,0,36,104,109,116,120,23,52,2,192,0,0,1,8,0,0,0,24,108,111,99,97,5,120,4,234,0,0,1,116,0,0,0,14,109,97,120,112,1,254,14,233,0,0,0,232,0,0,0,32,0,1,0,0,0,4,0,66,106,242,119,25,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,169,126,0,52,254,96,5,81,7,64,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,52,254,3,5,81,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,0,1,0,0,0,6,0,72,0,10,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,133,0,52,4,170,0,104,0,0,0,168,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,64,0,0,0,12,0,8,0,2,0,4,0,32,0,65,0,86,0,101,3,1,255,255,0,0,0,32,0,65,0,86,0,101,3,1,255,255,255,229,255,192,255,172,255,158,253,3,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,56,1,114,1,160,1,244,2,18,2,18,0,0,0,10,1,72,254,96,3,248,7,64,0,3,0,7,0,19,0,29,0,35,0,47,0,57,0,63,0,67,0,71,1,154,64,11,25,1,11,13,1,76,20,1,11,1,75,75,176,40,80,88,64,144,0,7,5,6,6,7,114,0,1,0,20,19,1,20,103,21,1,19,38,22,2,18,17,19,18,103,0,17,37,1,16,34,17,16,103,0,34,33,1,15,14,34,15,103,0,14,0,25,24,14,25,103,0,29,27,24,29,87,26,1,24,39,1,27,23,24,27,103,0,23,40,1,30,28,23,30,103,0,28,36,9,2,5,7,28,5,103,0,6,0,8,4,6,8,104,0,4,35,1,3,32,4,3,103,0,32,0,31,2,32,31,103,0,2,0,12,13,2,12,103,0,13,0,11,10,13,11,103,0,10,0,0,10,87,0,10,10,0,95,0,0,10,0,79,27,64,145,0,7,5,6,5,7,6,128,0,1,0,20,19,1,20,103,21,1,19,38,22,2,18,17,19,18,103,0,17,37,1,16,34,17,16,103,0,34,33,1,15,14,34,15,103,0,14,0,25,24,14,25,103,0,29,27,24,29,87,26,1,24,39,1,27,23,24,27,103,0,23,40,1,30,28,23,30,103,0,28,36,9,2,5,7,28,5,103,0,6,0,8,4,6,8,104,0,4,35,1,3,32,4,3,103,0,32,0,31,2,32,31,103,0,2,0,12,13,2,12,103,0,13,0,11,10,13,11,103,0,10,0,0,10,87,0,10,10,0,95,0,0,10,0,79,89,64,94,58,58,48,48,36,36,30,30,8,8,4,4,71,70,69,68,67,66,65,64,58,63,58,63,62,61,60,59,48,57,48,57,56,55,54,53,52,51,50,49,36,47,36,47,46,45,44,43,42,41,40,39,38,37,30,35,30,35,34,33,32,31,29,28,27,26,24,23,22,21,8,19,8,19,18,17,16,15,14,13,12,11,10,9,4,7,4,7,18,17,16,41,6,25,43,1,33,17,33,1,17,33,17,1,17,33,17,35,21,51,53,51,21,35,53,3,21,33,53,35,55,53,33,21,51,3,21,33,53,35,53,39,21,33,53,35,53,51,53,33,21,51,21,3,21,51,53,51,53,33,21,51,21,7,21,33,53,35,21,17,35,53,51,3,35,53,51,3,248,253,80,2,176,254,8,1,64,254,192,1,64,192,64,64,192,64,1,64,215,215,254,192,216,216,1,64,128,192,1,64,144,144,254,192,112,112,192,128,254,192,128,128,1,64,64,192,192,128,64,64,254,96,8,224,250,0,255,0,1,0,1,128,255,0,1,0,128,64,128,192,252,128,64,64,127,65,64,5,192,224,64,160,128,64,64,96,64,64,96,253,192,64,160,64,64,96,128,64,224,160,253,64,128,3,224,96,0,0,2,0,52,0,0,5,81,5,210,0,7,0,16,0,44,64,41,13,1,4,0,1,76,0,4,0,2,1,4,2,104,0,0,0,86,77,5,3,2,1,1,87,1,78,0,0,9,8,0,7,0,7,17,17,17,6,11,25,43,51,1,51,1,35,3,33,3,19,33,3,38,38,39,6,6,7,52,2,29,220,2,36,200,149,253,154,144,202,1,241,108,27,68,48,47,70,24,5,210,250,46,1,160,254,96,2,70,1,46,75,217,162,165,220,69,0,1,0,52,0,0,5,81,5,210,0,12,0,33,64,30,6,1,2,0,1,76,1,1,0,0,86,77,3,1,2,2,87,2,78,0,0,0,12,0,12,24,17,4,11,24,43,33,1,51,1,22,22,23,54,54,55,1,51,1,2,88,253,220,200,1,59,25,71,47,47,71,24,1,51,202,253,226,5,210,252,140,69,223,160,164,219,69,3,116,250,46,0,2,0,104,255,232,4,70,4,108,0,24,0,32,0,59,64,56,22,21,2,3,2,1,76,0,4,0,2,3,4,2,103,0,5,5,1,97,0,1,1,95,77,0,3,3,0,97,6,1,0,0,96,0,78,1,0,30,28,26,25,19,17,15,14,9,7,0,24,1,24,7,11,22,43,5,34,38,2,53,52,18,54,51,50,30,2,21,21,33,22,22,51,50,54,55,23,6,6,1,33,38,38,35,34,6,6,2,116,162,235,127,124,227,152,89,173,141,84,252,216,7,187,149,99,143,31,174,39,237,253,255,2,112,13,153,138,96,139,80,24,144,1,2,172,172,1,6,148,59,131,214,155,75,175,187,87,85,48,127,157,2,162,143,179,90,146,0,0,1,0,168,4,240,1,253,6,22,0,3,0,31,177,6,100,68,64,20,0,0,1,0,133,2,1,1,1,118,0,0,0,3,0,3,17,3,11,23,43,177,6,0,68,19,19,51,3,168,140,201,194,4,240,1,38,254,218,0,0,1,0,0,0,10,0,60,0,88,0,4,68,70,76,84,0,26,99,121,114,108,0,38,103,114,101,107,0,38,108,97,116,110,0,38,0,4,0,0,0,0,255,255,0,1,0,1,0,4,0,0,0,0,255,255,0,1,0,0,0,2,107,101,114,110,0,14,107,101,114,110,0,20,0,0,0,1,0,0,0,0,0,2,0,0,0,0,0,1,0,4,0,9,0,8,0,1,0,8,0,1,0,2,0,0,0,8,0,2,0,40,0,4,0,0,0,50,0,60,0,3,0,4,0,0,0,0,255,187,255,152,0,0,0,0,0,30,255,116,0,0,255,152,255,116,0,30,0,1,0,3,0,1,0,2,0,3,0,1,0,1,0,2,0,1,0,2,0,1,0,1,0,3,0,2,0,3,0,1]
    var face = font_sfnt_open(&font[0] as anyptr, CACHE_FONT_LEN, 0 as u32)
    var face_fonts = tk.font_system_of(&font[0] as anyptr, CACHE_FONT_LEN)
    r.text_layout_cache_clear()
    check(r.text_layout_cache_entries() == 0 && r.text_layout_cache_hits_total() == 0 && r.text_layout_cache_misses_total() == 0, 'cache cleared')

    // Single-face layout cache: second identical layout is a hit with same width/metrics.
    var l1 = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAVAVAV')
    var l2 = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAVAVAV')
    check(l1.status == 1 && l2.status == 1 && near(l1.width, l2.width) && l1.line.glyphs.len() == l2.line.glyphs.len(), 'face cache hit returns same shaped layout')
    check(r.text_layout_cache_misses_total() == 1 && r.text_layout_cache_hits_total() == 1 && r.text_layout_cache_entries() == 1, 'face cache miss once then hit')
    var before = r.text_layout_cache_hits_total()
    var x = 0
    for x < 50 {
        var lx = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAVAVAV')
        if lx.status != 1 { check(false, 'repeat layout valid') }
        x += 1
    }
    check(r.text_layout_cache_hits_total() - before == 50, '50 repeated layouts are 50 cache hits')
    check(near(face_fonts.measure_text(FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAVAVAV').width, l1.width), 'measure_text uses cached layout')
    check(r.text_layout_cache_misses_total() == 1, 'measure calls do not re-shape')

    // Keys include size and text.
    var l_big = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 24.0, 'AVAVAVAVAVAVAVAVAVAV')
    var l_other = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AV')
    check(l_big.status == 1 && l_big.width > l1.width && l_other.width < l1.width, 'cache key separates size/text')
    var l1_again = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAVAVAV')
    check(near(l1_again.width, l1.width), 'original key still hits after other entries')
    check(r.text_layout_cache_entries() == 3, 'three distinct face entries cached')

    // System layout cache across FontSystem + glyph_for/script shaping path.
    var cat = font_catalog_new()
    var at = cat.add_face('/fonts/TinyPerf.ttf', &font[0] as anyptr, CACHE_FONT_LEN, 0 as u32)
    var fset = font_set_default()
    fset.ui.push(font_spec_path('/fonts/TinyPerf.ttf'))
    var sys = font_system_load_catalog(fset, cat, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'zh-cn', false, '')
    r.text_layout_cache_clear()
    var s1 = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAV')
    var s2 = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAV')
    check(at == 0 && sys.ok && s1.status == 1 && s2.status == 1 && near(s1.width, s2.width), 'system layout cached')
    check(r.text_layout_cache_misses_total() == 1 && r.text_layout_cache_hits_total() == 1, 'system layout miss then hit')
    var sys_hits = r.text_layout_cache_hits_total()
    var y = 0
    for y < 50 {
        var sy = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAV')
        if sy.status != 1 { check(false, 'repeat system layout valid') }
        y += 1
    }
    check(r.text_layout_cache_hits_total() - sys_hits == 50, '50 repeated system layouts hit cache')
    var sm = sys.measure_text(FONT_KIND_UI, 0, 20.0, 'AVAVAVAVAVAVAVAV')
    check(sm.status == 1 && near(sm.width, s1.width), 'system measure uses cached layout')
    // glyphs.rs: what was laid out with one revision of the faces is never taken
    // for another's, nor for the slots after a weight is derived.
    var extra = sys.slots[sys.primary_slot(FONT_KIND_UI, 0)]
    var misses = r.text_layout_cache_misses_total()
    var original = r.text_system_measure_ref(&sys, FONT_KIND_UI, 0, 20.0, 'AV')
    var other = sys
    other.revision = sys.revision + (1000 as u64)
    r.text_system_measure_ref(&other, FONT_KIND_UI, 0, 20.0, 'AV')
    var derived = sys
    derived.slots.push(extra)
    r.text_system_measure_ref(&derived, FONT_KIND_UI, 0, 20.0, 'AV')
    check(sys.revision != 0 && r.text_layout_cache_misses_total() == misses + 3, 'font key tracks the revision of the faces and the slots derived')
    var restored = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AV')
    check(restored.status == 1 && near(restored.width, original.width) && r.text_layout_cache_misses_total() == misses + 3, 'layout reuses the measured entry for the same faces')

    // Hashed glyph sprite cache: grow past initial bucket size, find all keys.
    var gc2 = r.glyph_cache_new(false)
    var data = vec<u8>.alloc(&ac.heap, 255 as u8, 1)
    var spr = r.glyph_sprite_t{width: 1, height: 1, left: 0, top: 1, format: r.GLYPH_FORMAT_COVERAGE, data: data}
    var gi = 0
    for gi < 150 {
        var key = r.glyph_key_t{slot: 1, glyph: gi as u16, size: 80, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, hinted: false}
        gc2.store_glyph(key, 0 as i16, spr)
        gi += 1
    }
    var all_ok = true
    gi = 0
    for gi < 150 {
        var key2 = r.glyph_key_t{slot: 1, glyph: gi as u16, size: 80, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, hinted: false}
        var got = gc2.lookup_glyph(key2, 0 as i16)
        if !got.ok { all_ok = false }
        gi += 1
    }
    check(all_ok, 'hashed glyph sprite lookup finds all 150 grown entries')
    check(!gc2.lookup_glyph(r.glyph_key_t{slot: 1, glyph: 999 as u16, size: 80, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, hinted: false}, 0 as i16).ok, 'hashed glyph lookup misses unknown key')
    // Promotion from old generation rebuilds buckets after removal.
    var gc3 = r.glyph_cache_new(false)
    var kp = r.glyph_key_t{slot: 1, glyph: 5 as u16, size: 80, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, hinted: false}
    gc3.store_glyph(kp, 0 as i16, spr)
    gc3.glyphs.new_gen.bytes = 2097153
    gc3.new_frame()
    gc3.store_glyph(kp, 0 as i16, spr)
    check(gc3.glyphs.old_gen.entries[0].gone && gc3.glyphs.new_gen.entries.len() == 1 && gc3.lookup_glyph(kp, 0 as i16).ok, 'promotion moves the old entry to the new generation')
    // A lookup also moves an old glyph back (Generations::get_or_insert_with), counting its bytes again.
    var gc4 = r.glyph_cache_new(false)
    gc4.store_glyph(kp, 0 as i16, spr)
    gc4.glyphs.new_gen.bytes = 2097153
    gc4.new_frame()
    var gen_bytes = gc4.glyphs.new_gen.bytes
    var hit = gc4.lookup_glyph(kp, 0 as i16)
    check(hit.ok && gc4.glyphs.new_gen.entries.len() == 1 && gc4.glyphs.old_gen.entries[0].gone && gc4.glyphs.new_gen.bytes > gen_bytes, 'lookup moves an old glyph back')
    gc4.glyphs.new_gen.bytes = 2097153
    gc4.new_frame()
    check(gc4.lookup_glyph(kp, 0 as i16).ok, 'a glyph looked up survives the next rotation')

    // Line cache generations (LineCache): lines stay in the new generation for the frame, which rotates at the next
    // frame start once past text_line_entries(); a line found in the old generation moves back.
    r.text_layout_cache_clear()
    var li = 0
    for li < 600 {
        r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 10.0 + (li as f32) * 0.25, 'AV')
        li += 1
    }
    check(r.text_layout_cache_entries() == 600, 'lines stay in the new generation during the frame')
    var clears0 = r.text_layout_cache_clears_total()
    // through GlyphCache::new_frame, which starts the frame of the line and word caches
    var gcl = r.glyph_cache_new(false)
    gcl.new_frame()
    check(r.text_layout_cache_clears_total() == clears0 + 1 && r.text_layout_cache_entries() == 0, 'frame start rotates past text_line_entries()')
    var hits0 = r.text_layout_cache_hits_total()
    var misses0 = r.text_layout_cache_misses_total()
    var back = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 10.0, 'AV')
    check(back.status == 1 && r.text_layout_cache_hits_total() == hits0 + 1 && r.text_layout_cache_misses_total() == misses0 && r.text_layout_cache_entries() == 1, 'old line moves back to the new generation')
    r.text_layout_cache_new_frame()
    check(r.text_layout_cache_clears_total() == clears0 + 1, 'no rotation under text_line_entries()')
    r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 10.0, 'AV')
    check(r.text_layout_cache_hits_total() == hits0 + 2, 'moved line hits in the new generation')
    // Past text_line_hard_limit() lines in one frame the generations rotate at once.
    r.text_layout_cache_clear()
    var clears1 = r.text_layout_cache_clears_total()
    li = 0
    for li < 2100 {
        r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 10.0 + (li as f32) * 0.25, 'AV')
        li += 1
    }
    check(r.text_layout_cache_clears_total() == clears1 + 1 && r.text_layout_cache_entries() == 2100 - r.text_line_hard_limit(), 'hard limit rotates within the frame')
    var hits1 = r.text_layout_cache_hits_total()
    var first = r.text_system_layout(face_fonts, FONT_KIND_UI, 0, 10.0, 'AV')
    check(first.status == 1 && r.text_layout_cache_hits_total() == hits1 + 1, 'line from before the hard rotation still hits')

    // Word cache generations (line.rs WordCache): byte counted, an old word moves back.
    r.text_word_cache_clear()
    r.text_layout_cache_clear()
    check(r.text_word_cache_used() == 0, 'word cache cleared')
    var w1 = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AVe VA')
    var wb = r.text_word_cache_used()
    check(w1.status == 1 && wb > 0, 'shaped words count their bytes')
    gcl.new_frame()
    check(r.text_word_cache_used() == wb, 'word generation kept under the byte cap')
    r.text_word_cache_rotate()
    check(r.text_word_cache_used() == 0, 'rotation empties the new word generation')
    r.text_layout_cache_clear()
    var wh = r.text_word_cache_hits_total()
    var w2 = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AVe VA')
    check(w2.status == 1 && near(w2.width, w1.width) && w2.line.glyphs.len() == w1.line.glyphs.len() && r.text_word_cache_used() == wb && r.text_word_cache_hits_total() > wh, 'old words move back with their bytes')
    r.text_word_cache_rotate()
    r.text_word_cache_rotate()
    r.text_layout_cache_clear()
    wh = r.text_word_cache_hits_total()
    var w3 = r.text_system_layout(sys, FONT_KIND_UI, 0, 20.0, 'AVe VA')
    check(w3.status == 1 && near(w3.width, w1.width) && r.text_word_cache_used() == wb && r.text_word_cache_hits_total() == wh, 'words dropped two rotations ago shape again')

    check(r.text_layout_cache_clears_total() >= 0 && r.text_layout_cache_entries() >= 0, 'cache counters readable')
    println('text_pipeline_cache tests:', g_pass, 'passed,', g_fail, 'failed')
}
