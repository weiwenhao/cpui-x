import allocator as ac
import cpui.benchmark.bench
import cpui.src.font.{
    font_sfnt_glyph, font_sfnt_make_tag, font_sfnt_open, font_system_new, font_system_slot_t, font_system_t,
    shaper_glyph_info_t, shaper_settings_t, text_utf8_at,
}
import cpui.src.render.{text_pipeline_is_mark}

fn sample(font_system_t system, string text, string tag) {
    var infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    var offset = 0
    var cluster = 0
    for offset < text.len() {
        var scalar = text_utf8_at(text, offset)
        if !text_pipeline_is_mark(scalar[0]) { cluster = offset }
        var glyph = font_sfnt_glyph(system.slots[0].sfnt, scalar[0])
        infos.push(shaper_glyph_info_t{id: glyph, codepoint: scalar[0], cluster: cluster as u32})
        offset = scalar[1]
    }
    var settings = shaper_settings_t{script: font_sfnt_make_tag(tag) as int, rtl: tag == 'arab', ligatures: true, kerning: true}
    var shaped = system.shape_infos(settings, infos)
    if settings.rtl { println('RightToLeft', text) } else { println('LeftToRight', text) }
    var index = 0
    for index < shaped.infos.len() {
        var info = shaped.infos[index]
        var pos = shaped.positions[index]
        println(info.id, info.cluster, pos.advance, pos.x_offset, pos.y_offset)
        index += 1
    }
    infos.deinit()
    shaped.infos.deinit()
    shaped.positions.deinit()
}

fn main() {
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if !bench.bench_font_load_file('build/shaping.ttf', &bytes) { println('missing build/shaping.ttf'); return }
    var face = font_sfnt_open(&bytes[0] as anyptr, bytes.len(), 0)
    if !face.ok { println('invalid build/shaping.ttf'); return }
    var system = font_system_new()
    system.slots.push(ac.new(font_system_slot_t{has_loaded: true, sfnt: face}))
    sample(system, 'AVATAR', 'latn')
    sample(system, 'To Wa Yo', 'latn')
    sample(system, 'office fi fl', 'latn')
    sample(system, '0123456789', 'latn')
    sample(system, 'سلام', 'arab')
    sample(system, 'لام', 'arab')
    sample(system, 'مسلم', 'arab')
    sample(system, 'مرحبا بالعالم', 'arab')
    bytes.deinit()
}
