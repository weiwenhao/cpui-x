mod render

import allocator as ac
import reflect.{vec_t}
import cpui.src.font.{
    OT_SCRIPT_COMMON, OT_SCRIPT_HAN, OT_SCRIPT_HIRAGANA, OT_SCRIPT_KATAKANA, OT_SCRIPT_LATIN, TEXT_DIRECTION_LTR,
    font_quantize, font_sfnt_glyph, font_system_t, shaper_glyph_info_t, shaper_settings_t, text_simple_at,
    text_simple_char_t,
}

// Lines of the text most interfaces are made of: printable ASCII, Han, kana and the punctuation written with them, from
// left to right. Each character is a cluster of its own and none of them joins or orders the ones around it, so that
// the line is made in one go; text_system_layout_features gives the same line after asking of each character what else
// it might do.

// The glyphs of a slot for the ASCII characters, 0 for those it has none for.
type text_ascii_glyphs_t = struct {
    u64 revision
    u8 slot
    [u16; 128] ids
}

const TEXT_ASCII_SLOTS = 8

type text_simple_t = struct {
    bool ready
    vec<text_ascii_glyphs_t> slots
    int turn
    vec<text_simple_char_t> chars
    // What a word not kept yet is shaped from and into.
    vec<shaper_glyph_info_t> infos
    text_system_out_t outs
}

text_simple_t g_text_simple = text_simple_t{}

// For checks: off lays every text out the other way; how many lines were made here.
bool g_text_simple_off = false
int g_text_simple_lines = 0
pub fn text_simple_set_off(bool off):void { g_text_simple_off = off }
pub fn text_simple_lines():int { return g_text_simple_lines }

fn text_ascii_glyphs(ptr<font_system_t> system, u8 slot):ptr<text_ascii_glyphs_t> {
    var a = &g_text_simple
    var i = 0
    for i < TEXT_ASCII_SLOTS {
        var known = &a.slots[i]
        if known.revision == system.revision && known.slot == slot { return known }
        i += 1
    }
    var t = &a.slots[a.turn]
    a.turn = (a.turn + 1) % TEXT_ASCII_SLOTS
    t.revision = system.revision
    t.slot = slot
    var c = 0
    for c < 128 {
        t.ids[c] = font_sfnt_glyph(system.slots[slot as int].sfnt, c)
        c += 1
    }
    return t
}

// The script of a character of these lines, 0 for one that all scripts share, 1 for others that may not be in them.
fn text_simple_script(int c):u32 {
    if c >= 0x4e00 && c <= 0x9fff { return OT_SCRIPT_HAN as u32 }
    if c < 0x3001 { return 1 }
    if c <= 0x301b {
        if c <= 0x3003 || (c >= 0x3008 && c != 0x3012 && c != 0x3013) { return 0 }
        return 1
    }
    if c >= 0x3041 && c <= 0x3096 { return OT_SCRIPT_HIRAGANA as u32 }
    if c >= 0x30a1 && c <= 0x30fa { return OT_SCRIPT_KATAKANA as u32 }
    if (c >= 0xff01 && c <= 0xff20) || (c >= 0xff3b && c <= 0xff40) || (c >= 0xff5b && c <= 0xff65) { return 0 }
    return 1
}

fn text_simple_glyph(ptr<font_system_t> system, u8 slot, int c):u16 {
    if c < 128 { return text_ascii_glyphs(system, slot).ids[c] }
    return font_sfnt_glyph(system.slots[slot as int].sfnt, c)
}

fn text_simple_word_in(ptr<text_kept_t> words, u64 hash, u64 font_id, u8 slot, u32 optical_key, u8 flags, u32 script, ptr<text_simple_char_t> chars, int count, int n):ptr<text_kept_place_t> {
    var p = words.find(hash, null)
    for p != null {
        var e = p.at as ptr<text_word_entry_t>
        if e.font_id == font_id && e.slot == slot && e.optical_key == optical_key && e.flags == flags && e.script == script && e.end as int == n && e.chars as int == count {
            var i = 0
            for i < count {
                var c = text_simple_at(chars, i)
                var own = e.char_at(i)
                if own.codepoint as int != c.c || own.id != c.glyph { break }
                i += 1
            }
            if i == count { return p }
        }
        p = words.find(hash, p)
    }
    return null
}

// Numbers change all the time, and hardly one is met twice: one of up to sixteen characters is put together from the
// shapes of the characters where the font has nothing to say about them side by side, as it is without kerning.
const TEXT_SIMPLE_DIGITS = 16
// Finding that out takes longer than to shape the numbers of a few frames: a program starts without.
const TEXT_SIMPLE_FRAMES = 2
type text_simple_digits_t = struct {
    [text_word_glyph_t; 16] glyphs
}

// Finds the glyph of each character of a number; false for a word that is to be shaped as a whole.
fn text_simple_apart(ptr<font_system_t> system, u64 font_id, u8 slot, i16 optical, u32 script, ptr<text_simple_char_t> chars, int count, bool marks, ptr<text_simple_digits_t> out):bool {
    if count > TEXT_SIMPLE_DIGITS || g_text_frames < TEXT_SIMPLE_FRAMES { return false }
    for i in 0..count {
        var c = text_simple_at(chars, i).c
        if c <= 32 || c >= 64 { return false }
    }
    var settings = shaper_settings_t{slot: slot, optical: optical, script: script as int, tabular: g_text_tabular, features: g_text_features}
    if !system.shapes_alone(settings, chars, count) { return false }
    for i in 0..count {
        var one = text_simple_word(system, font_id, slot, optical, script, text_simple_at(chars, i), 1, 1, false, false, marks)
        if one == null || one.glyphs != 1 || one.clusters != 1 { return false }
        out.glyphs[i] = *one.glyph(0)
    }
    return true
}

// Appends what text_system_shape_append_at does for a number of these glyphs.
fn text_simple_put(ptr<text_system_out_t> out, u8 slot, ptr<text_simple_digits_t> digits, int count):void {
    for i in 0..count {
        out.c_start.push(i)
        out.c_end.push(i + 1)
        out.c_rtl.push(false)
        out.c_slot.push(slot)
        out.c_widen.push(0)
        out.c_gstart.push(i)
        var g = &digits.glyphs[i]
        out.g_id.push(g.id)
        out.g_dx.push(g.dx)
        out.g_dy.push(g.dy)
        out.g_adv.push(g.adv)
    }
}

// The word of `count` characters and `n` bytes among the words kept (text_system_shape_word's), shaped if it was not
// there. The characters' glyphs are those of `slot`. Null for one that can not be kept.
fn text_simple_word(ptr<font_system_t> system, u64 font_id, u8 slot, i16 optical, u32 script, ptr<text_simple_char_t> chars, int count, int n, bool ligatures, bool kerning, bool marks):ptr<text_word_entry_t> {
    var flags = 0 as u8
    if ligatures { flags = flags | (1 as u8) }
    if kerning { flags = flags | (2 as u8) }
    if marks { flags = flags | (4 as u8) }
    var optical_key = (optical as u16) as u32
    var hash = text_cache_mix(font_id, ((n as u64) << 48) | ((flags as u64) << 40) | ((slot as u64) << 32) | (optical_key as u64))
    hash = text_cache_mix(hash, script as u64)
    var i = 0
    for i < count {
        hash = text_cache_mix(hash, text_simple_at(chars, i).c as u64)
        i += 1
    }
    var c = &g_text_word_cache
    if c.bytes > text_word_cache_bytes() * 4 { text_word_cache_rotate() }
    var p = text_simple_word_in(&c.words, hash, font_id, slot, optical_key, flags, script, chars, count, n)
    if p != null {
        g_text_word_cache_hits += 1
        return p.at as ptr<text_word_entry_t>
    }
    p = text_simple_word_in(&c.old, hash, font_id, slot, optical_key, flags, script, chars, count, n)
    if p != null {
        g_text_word_cache_hits += 1
        return text_word_cache_back(hash, p)
    }
    var a = &g_text_simple
    var digits = text_simple_digits_t{}
    var apart = count > 1 && !ligatures && !kerning && text_simple_apart(system, font_id, slot, optical, script, chars, count, marks, &digits)
    (&a.infos as anyptr as ptr<vec_t>).length = 0
    i = 0
    for i < count {
        var own = text_simple_at(chars, i)
        a.infos.push(shaper_glyph_info_t{id: own.glyph, codepoint: own.c, cluster: (own.at - chars.at) as u32})
        i += 1
    }
    text_system_out_empty(&a.outs)
    if apart {
        text_simple_put(&a.outs, slot, &digits, count)
    } else {
        text_system_shape_append_at(system, &a.outs, slot, optical, 1.0 as f32, 0 as u8, a.infos, n, false, ligatures, kerning, marks, script)
    }
    if a.outs.g_id.len() > TEXT_WORD_MAX_GLYPHS { return null }
    return text_word_cache_store(&a.outs, hash, font_id, slot, optical_key, flags, script, n, a.infos, 0, count, 0 as u32, 0, 0)
}

fn text_system_out_empty(ptr<text_system_out_t> o):void {
    (&o.c_start as anyptr as ptr<vec_t>).length = 0
    (&o.c_end as anyptr as ptr<vec_t>).length = 0
    (&o.c_rtl as anyptr as ptr<vec_t>).length = 0
    (&o.c_slot as anyptr as ptr<vec_t>).length = 0
    (&o.c_widen as anyptr as ptr<vec_t>).length = 0
    (&o.c_gstart as anyptr as ptr<vec_t>).length = 0
    (&o.g_id as anyptr as ptr<vec_t>).length = 0
    (&o.g_dx as anyptr as ptr<vec_t>).length = 0
    (&o.g_dy as anyptr as ptr<vec_t>).length = 0
    (&o.g_adv as anyptr as ptr<vec_t>).length = 0
}

// The next element of a vector, to be written.
fn text_simple_next<T>(ptr<vec<T>> v, T zero):ptr<T> {
    var header = v as anyptr as ptr<vec_t>
    if header.length == header.capacity { (*v).push(zero) } else { header.length += 1 }
    return (header.data as int + (header.length as int - 1) * @sizeof(T)) as anyptr as ptr<T>
}

// Pass 1 of text_system_layout_features: the characters with their fonts and scripts, how many there are; -1 for text
// that needs more than this.
fn text_simple_chars(ptr<font_system_t> system, int kind, int custom_index, bool italic, string text, ptr<bool> letters):int {
    var bytes = text.ref()
    var len = text.len()
    var a = &g_text_simple
    if a.chars.len() < len {
        a.chars.deinit()
        a.chars = vec<text_simple_char_t>.alloc(&ac.heap, text_simple_char_t{}, len + 16)
    }
    var chars = &a.chars[0]
    var ascii = system.ascii_table(kind, custom_index, italic)
    var n = 0
    var i = 0
    var word = 0
    var last = 0 as u8
    var piece_script = 0 as u32
    var piece_cjk = false
    // Characters before the first one in their font that has a script take it from what comes.
    var unnamed = false
    for i < len {
        var c = canvas_byte_at(bytes, i) as int
        var at = i
        var script = 0 as u32
        if c < 128 {
            if c < 32 || c == 127 { return -1 }
            word += 1
            if c == 32 { word = 0 }
            if text_line_ascii_alpha(c) {
                *letters = true
                script = OT_SCRIPT_LATIN as u32
            }
            i += 1
        } else {
            if (c & 240) != 224 || i + 2 >= len { return -1 }
            c = ((c & 15) << 12) | ((canvas_byte_at(bytes, i + 1) as int & 63) << 6) | (canvas_byte_at(bytes, i + 2) as int & 63)
            script = text_simple_script(c)
            if script == 1 { return -1 }
            word += 3
            i += 3
        }
        if word > TEXT_WORD_MAX_BYTES { return -1 }
        var hit = 0 as u32
        if c < 128 && ascii != null { hit = *canvas_px_ptr(ascii, c) }
        var slot = ((hit >> 16) & 0xff) as u8
        var glyph = (hit & 0xffff) as u16
        if hit == 0 {
            var got = system.resolve(kind, custom_index, italic, c)
            if !got.found { return -1 }
            slot = got.slot
            glyph = got.glyph
        }
        if system.is_emoji_slot(slot) { return -1 }
        // line.rs pieces: ASCII characters that scripts share stay in the word of another script's letters if its font has
        // them, except CJK's.
        if n == 0 {
            piece_script = script
            piece_cjk = c >= 0x80
        } else {
            var keep = script == 0 && !piece_cjk && c < 0x80 && piece_script != 0 && canvas_byte_at(bytes, at - 1) != 32
            if keep && slot != last {
                var own = text_simple_glyph(system, last, c)
                if own != 0 {
                    slot = last
                    glyph = own
                }
            }
            if slot != last || (!keep && script != 0) {
                piece_script = script
                piece_cjk = c >= 0x80
            } else if !keep && piece_script == 0 && !piece_cjk && c >= 0x80 {
                piece_cjk = true
            }
        }
        last = slot
        *text_simple_at(chars, n) = text_simple_char_t{c: c, at: at, script: script, glyph: glyph, slot: slot}
        n += 1
    }
    return n
}

// Shared characters take the script of the nearest one before them in their font, else after them.
fn text_simple_scripts(ptr<text_simple_char_t> chars, int n) {
    var i = 0
    for i < n {
        var c = text_simple_at(chars, i)
        if c.script == 0 {
            var tag = 0 as u32
            var j = i - 1
            for j >= 0 && tag == 0 {
                var before = text_simple_at(chars, j)
                if before.slot == c.slot { tag = before.script }
                j -= 1
            }
            j = i + 1
            for j < n && tag == 0 {
                var after = text_simple_at(chars, j)
                if after.slot == c.slot { tag = after.script }
                j += 1
            }
            if tag == 0 { tag = OT_SCRIPT_COMMON as u32 }
            c.script = tag
        }
        i += 1
    }
}

// A line being made: what there is of it and where it ends, of how many characters and bytes, and how it is asked for.
type text_simple_line_t = struct {
    shaped_line_t line
    f32 pen
    int count
    int len
    f32 logical
    bool italic
    bool ligatures
    bool kerning
    bool marks
    bool mono
    u64 font_id
}

// Adds the characters from..to, a piece in one font and script; false if a word was not kept.
fn text_simple_line_t.piece(*self, ptr<font_system_t> system, int step, int from, int to):bool {
    var chars = &g_text_simple.chars[0]
    var head = text_simple_at(chars, from)
    var slot = head.slot
    var script = head.script
    var widen = 0 as u8
    if step != 0 {
        var own = system.weighted(slot, step)
        var covered = own >= 0
        var i = from
        for i < to && covered {
            covered = text_simple_glyph(system, own as u8, text_simple_at(chars, i).c) != 0
            i += 1
        }
        if covered {
            // Shaped with the derived face: its own glyphs for the text.
            i = from
            for i < to {
                var c = text_simple_at(chars, i)
                c.glyph = text_simple_glyph(system, own as u8, c.c)
                i += 1
            }
            slot = own as u8
        } else if step > 0 {
            widen = step as u8
        }
    }
    var optical = system.optical_at(slot, self.logical)
    var scale = text_system_slot_scale(system, slot, self.logical)
    var oblique = self.italic && system.slanted_slot(slot)
    var wider = 0.0 as f32
    if widen > 0 { wider = self.logical * glyph_widening(widen) }
    // Han and kana one by one, other letters word by word.
    var individual = script == (OT_SCRIPT_HAN as u32) || script == (OT_SCRIPT_HIRAGANA as u32) || script == (OT_SCRIPT_KATAKANA as u32)
    // No ligatures in monospaced text in the alphabets code is written in.
    var joined = self.ligatures && !(self.mono && text_script_is_literal(script))
    var line = &self.line
    var pen = self.pen
    // A space is a word of its own, and the same one each time.
    var has_space = false
    var space = text_word_glyph_t{}
    var i = from
    for i < to {
        var first = text_simple_at(chars, i)
        if has_space && first.c == 32 {
            var cur = pen + space.adv * scale
            var at = line.glyphs.len()
            *text_simple_next(&line.glyphs, line_glyph_t{}) = line_glyph_t{slot: slot, widen: widen, oblique: oblique, id: space.id, x: pen + space.dx * scale, y: space.dy * scale, base: 32}
            *text_simple_next(&line.clusters, line_cluster_t{}) = line_cluster_t{start: first.at as u32, end: (first.at + 1) as u32, x: pen, w: cur - pen, pen: pen, glyph: at as u32}
            pen = cur
            i += 1
            continue
        }
        var end = i + 1
        var shaped = text_line_ascii_alpha(first.c)
        if !individual && first.c != 32 {
            for end < to {
                var c = text_simple_at(chars, end).c
                if c == 32 { break }
                if text_line_ascii_alpha(c) { shaped = true }
                end += 1
            }
        }
        var stop = self.len
        if end < self.count { stop = text_simple_at(chars, end).at }
        var e = text_simple_word(system, self.font_id, slot, optical, script, first, end - i, stop - first.at, joined && shaped, self.kerning && shaped, self.marks)
        if e == null { return false }
            if first.c == 32 && e.glyphs == 1 && e.clusters == 1 {
            has_space = true
            space = *e.glyph(0)
        }
        var g = 0
        var k = 0
        // The character a cluster starts with.
        var b = i
        for k < e.clusters as int {
            var cl = e.cluster(k)
            var start = first.at + (cl.start as int)
            var finish = first.at + (cl.end as int)
            if finish <= start { finish = start + 1 }
            for b + 1 < end && text_simple_at(chars, b).at < start {
                b += 1
            }
            var base = text_simple_at(chars, b).c
            var cur = pen
            var at = line.glyphs.len()
            var m = 0
            for m < cl.glyphs as int {
                var w = e.glyph(g)
                *text_simple_next(&line.glyphs, line_glyph_t{}) = line_glyph_t{slot: slot, widen: widen, oblique: oblique, id: w.id, x: cur + w.dx * scale, y: w.dy * scale, base: base}
                cur += w.adv * scale
                g += 1
                m += 1
            }
            if widen > 0 && base != 32 { cur += wider }
            *text_simple_next(&line.clusters, line_cluster_t{}) = line_cluster_t{start: start as u32, end: finish as u32, x: pen, w: cur - pen, pen: pen, glyph: at as u32}
            pen = cur
            k += 1
        }
        i = end
    }
    self.pen = pen
    return true
}

fn text_simple_start():void {
    var a = &g_text_simple
    if a.ready { return }
    a.slots = vec<text_ascii_glyphs_t>.alloc(&ac.heap, text_ascii_glyphs_t{}, TEXT_ASCII_SLOTS)
    a.chars = vec<text_simple_char_t>.alloc(&ac.heap, text_simple_char_t{}, 0)
    a.infos = vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0)
    a.outs = text_system_out_new()
    a.ready = true
}

// text_system_layout_features for a line of these characters without letter spacing or tabular digits; false, with
// nothing done, for text that needs more.
fn text_simple_layout(ptr<font_system_t> system, int kind, int custom_index, int step, bool italic, f32 size, string text, bool ligatures, bool kerning, bool marks, int dir_override, ptr<text_pipeline_layout_t> out):bool {
    if text.len() == 0 || g_text_simple_off || system.revision == 0 || g_text_tabular || g_text_row_levels_on { return false }
    if dir_override >= 0 && dir_override != TEXT_DIRECTION_LTR { return false }
    if ligatures && kerning && marks && text_known_line(system, text_system_font_id(system, kind, custom_index), kind, custom_index, step, italic, size, text, out) {
        out.line = shaped_line_clone(out.line)
        return true
    }
    text_simple_start()
    var a = &g_text_simple
    var letters = false
    var n = text_simple_chars(system, kind, custom_index, italic, text, &letters)
    if n <= 0 { return false }
    var chars = &a.chars[0]
    var logical = font_quantize(size)[1]
    var l = text_simple_line_t{count: n, len: text.len(), logical: logical, italic: italic, ligatures: ligatures, kerning: kerning, marks: marks}
    l.line = shaped_line_t{dir: TEXT_DIRECTION_LTR, glyphs: vec<line_glyph_t>.alloc(&ac.heap, line_glyph_t{}, n), clusters: vec<line_cluster_t>.alloc(&ac.heap, line_cluster_t{}, n)}
    (&l.line.glyphs as anyptr as ptr<vec_t>).length = 0
    (&l.line.clusters as anyptr as ptr<vec_t>).length = 0
    if !letters {
        // Each character's own advance (text_system_plain).
        var i = 0
        for i < n {
            var c = text_simple_at(chars, i)
            var slot = c.slot
            var id = c.glyph
            var widen = 0 as u8
            if step != 0 {
                var own = system.weighted(slot, step)
                var other = 0 as u16
                if own >= 0 { other = text_simple_glyph(system, own as u8, c.c) }
                if other != 0 {
                    slot = own as u8
                    id = other
                } else if step > 0 {
                    widen = step as u8
                }
            }
            var cur = l.pen + text_system_char_advance(system, slot, id, logical)
            if widen > 0 && c.c != 32 { cur += logical * glyph_widening(widen) }
            var stop = text.len()
            if i + 1 < n { stop = text_simple_at(chars, i + 1).at }
            *text_simple_next(&l.line.glyphs, line_glyph_t{}) = line_glyph_t{slot: slot, widen: widen, oblique: italic && system.slanted_slot(slot), id: id, x: l.pen, y: 0.0, base: c.c}
            *text_simple_next(&l.line.clusters, line_cluster_t{}) = line_cluster_t{start: c.at as u32, end: stop as u32, x: l.pen, w: cur - l.pen, pen: l.pen, glyph: i as u32}
            l.pen = cur
            i += 1
        }
    } else {
        text_simple_scripts(chars, n)
        l.font_id = text_system_font_id(system, kind, custom_index)
        l.mono = system.is_monospaced(kind, custom_index)
        var from = 0
        for from < n {
            var head = text_simple_at(chars, from)
            var to = from + 1
            for to < n {
                var c = text_simple_at(chars, to)
                if c.slot != head.slot || c.script != head.script { break }
                to += 1
            }
            if !l.piece(system, step, from, to) {
                l.line.glyphs.deinit()
                l.line.clusters.deinit()
                return false
            }
            from = to
        }
    }
    g_text_simple_lines += 1
    l.line.width = l.pen
    out.status = 1
    out.line = l.line
    out.width = l.pen
    out.size = logical
    text_system_squeeze(system, out, logical)
    out.glyph_count = out.line.glyphs.len()
    out.missing = 0
    var m = system.metrics_loaded_ref(kind, custom_index, logical)
    out.ascent = m.ascent
    out.descent = m.descent
    return true
}
