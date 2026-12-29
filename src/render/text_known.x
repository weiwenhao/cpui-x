mod render

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{
    OT_SCRIPT_HAN, OT_SCRIPT_HIRAGANA, OT_SCRIPT_KATAKANA, OT_SCRIPT_LATIN, TEXT_DIRECTION_LTR, font_quantize,
    font_system_t, text_simple_at, text_simple_char_t,
}

// Lines of words that came before, read a word at a time.
//
// Most words of a text never seen before were in one that was. text_simple_layout asks of each character its font, its
// script and the word it is in, and then for the word; here the bytes of a word, up to fifteen compared at once, lead to
// it, and the line is put together from what the words hold. What is asked of the fonts for a style and size alone is
// kept with those (text_run_t). A line this does not know how to read is left to text_simple_layout, which gives the
// same line.

// The fonts that ASCII text of a style and size is set in.
type text_run_t = struct {
    // Told apart from all others there were; 0 for a free place.
    u32 serial
    // text_system_font_id, and the rest of the style and size.
    u64 font_id
    int kind
    int custom_index
    int step
    bool italic
    u32 quarters
    // Whether one font has all printable ASCII characters: other text is not read here.
    bool usable
    // The fallback for Han is that font too: shared characters would take their script from either.
    bool shared
    f32 logical
    // No ligatures in monospaced text in the alphabets code is written in.
    bool joined
    text_known_t ascii
    // The font of the kind before it was weighted, and its glyphs (font_system_t.ascii_table).
    u8 base
    f32 ascent
    f32 descent
}

// A word, or a character of a line without letters.
type text_known_t = struct {
    // Its bytes, and in the last of them how many there are and as what they were read (TEXT_KNOWN_*).
    u64 head
    u64 tail
    // The text_run_t it is of, and how often the word cache had let go of words.
    u32 run
    u32 era
    // How it is shaped; null for a character of a line without letters, which is a glyph and its advance.
    ptr<text_word_entry_t> word
    // Font units to logical pixels, or that advance.
    f32 scale
    // What a heavier weight adds to every cluster but spaces.
    f32 wider
    u8 slot
    u8 widen
    bool oblique
    u16 glyph
    // The first eight bytes of its glyphs (line_glyph_t), without the id.
    u64 mark
}

const TEXT_RUNS = 32
// Places in pairs: what comes takes the first of its pair, and what was there the second.
const TEXT_KNOWN = 1024
const TEXT_KNOWN_BYTES = 15

// How bytes are read: as a word of ASCII letters and signs, a Han or kana character, a mark among those, or a character
// of a line without letters.
const TEXT_KNOWN_WORD = 0
const TEXT_KNOWN_HAN = 1
const TEXT_KNOWN_HIRAGANA = 2
const TEXT_KNOWN_KATAKANA = 3
const TEXT_KNOWN_ALONE = 4

type text_known_all_t = struct {
    ptr<text_run_t> runs
    int last
    int turn
    u32 serials
    ptr<text_known_t> places
    // A word too long for them.
    text_known_t long
    // The line that is put together.
    vec<line_glyph_t> glyphs
    vec<line_cluster_t> clusters
    f32 pen
}

text_known_all_t g_text_known = text_known_all_t{}

fn text_run_at(int i):ptr<text_run_t> {
    return (g_text_known.runs as anyptr as int + i * @sizeof(text_run_t)) as anyptr as ptr<text_run_t>
}

fn text_known_at(int i):ptr<text_known_t> {
    return (g_text_known.places as anyptr as int + i * @sizeof(text_known_t)) as anyptr as ptr<text_known_t>
}

fn text_run_of(ptr<font_system_t> system, u64 font_id, int kind, int custom_index, int step, bool italic, u32 quarters, f32 logical):ptr<text_run_t> {
    var all = &g_text_known
    if all.runs == null {
        all.runs = libc.calloc(TEXT_RUNS as u64, @sizeof(text_run_t) as u64) as ptr<text_run_t>
        all.places = libc.calloc(TEXT_KNOWN as u64, @sizeof(text_known_t) as u64) as ptr<text_known_t>
        all.glyphs = vec<line_glyph_t>.alloc(&ac.heap, line_glyph_t{}, 0)
        all.clusters = vec<line_cluster_t>.alloc(&ac.heap, line_cluster_t{}, 0)
    }
    var i = all.last
    for var n = 0; n < TEXT_RUNS; n += 1 {
        var r = text_run_at(i)
        if r.serial != 0 && r.font_id == font_id && r.quarters == quarters && r.step == step && r.italic == italic && r.kind == kind && r.custom_index == custom_index {
            all.last = i
            return r
        }
        i = (i + 1) & (TEXT_RUNS - 1)
    }
    all.last = all.turn
    all.turn = (all.turn + 1) & (TEXT_RUNS - 1)
    all.serials += 1
    var r = text_run_at(all.last)
    *r = text_run_t{serial: all.serials, font_id: font_id, kind: kind, custom_index: custom_index, step: step, italic: italic, quarters: quarters, logical: logical}
    var ascii = system.ascii_table(kind, custom_index, italic)
    if ascii == null { return r }
    r.base = ((*canvas_px_ptr(ascii, 32) >> 16) & 0xff) as u8
    if system.is_emoji_slot(r.base) { return r }
    var own = -1
    if step != 0 {
        own = system.weighted(r.base, step)
        ascii = system.ascii_table(kind, custom_index, italic)
    }
    for var c = 32; c < 127; c += 1 {
        var hit = *canvas_px_ptr(ascii, c)
        if hit == 0 || ((hit >> 16) & 0xff) as u8 != r.base { return r }
        if own >= 0 && text_simple_glyph(system, own as u8, c) == 0 { return r }
    }
    var slot = r.base
    if own >= 0 { slot = own as u8 }
    r.ascii = text_known_style(system, r, slot, own < 0)
    r.joined = !(system.is_monospaced(kind, custom_index) && text_script_is_literal(OT_SCRIPT_LATIN as u32))
    var m = system.metrics_loaded_ref(kind, custom_index, logical)
    r.ascent = m.ascent
    r.descent = m.descent
    r.usable = true
    return r
}

// How words of `slot` are set; `widened` when a heavier weight is not the font's own.
fn text_known_style(ptr<font_system_t> system, ptr<text_run_t> r, u8 slot, bool widened):text_known_t {
    var k = text_known_t{run: r.serial, era: g_text_word_cache_era, slot: slot, scale: text_system_slot_scale(system, slot, r.logical), oblique: r.italic && system.slanted_slot(slot)}
    if widened && r.step > 0 {
        k.widen = r.step as u8
        k.wider = r.logical * glyph_widening(k.widen)
    }
    k.mark = text_known_mark(k.slot, k.widen, k.oblique)
    return k
}

// line_glyph_t up to its place, without the glyph.
fn text_known_mark(u8 slot, u8 widen, bool oblique):u64 {
    var g = line_glyph_t{slot: slot, widen: widen, oblique: oblique}
    return *(&g as anyptr as ptr<u64>)
}

// The place of the `len` bytes at `from`, of which sixteen can be read, read as `how`. Null for what is not read here.
fn text_known(ptr<font_system_t> system, ptr<text_run_t> r, int from, int len, int how):ptr<text_known_t> {
    if len > TEXT_KNOWN_BYTES {
        var long = &g_text_known.long
        *long = r.ascii
        if !text_known_word(system, r, long, from, len) { return null }
        return long
    }
    var head = *(from as anyptr as ptr<u64>)
    var tail = 0 as u64
    if len <= 8 {
        head = head << ((64 - len * 8) as u64) >> ((64 - len * 8) as u64)
    } else {
        tail = *((from + 8) as anyptr as ptr<u64>)
        tail = tail << ((128 - len * 8) as u64) >> ((128 - len * 8) as u64)
    }
    tail = tail | (((len | (how << 4)) as u64) << 56)
    var h = (head ^ (r.serial as u64 << 40)) * (0x9e3779b97f4a7c15 as u64)
    h = ((h ^ (h >> 32)) ^ tail) * (0x9e3779b97f4a7c15 as u64)
    var at = (h >> 54) as int
    var p = text_known_at(at)
    if p.head == head && p.tail == tail && p.run == r.serial && p.era == g_text_word_cache_era { return p }
    var other = text_known_at(at ^ 1)
    if other.head == head && other.tail == tail && other.run == r.serial && other.era == g_text_word_cache_era { return other }
    var k = r.ascii
    var ok = false
    if how == TEXT_KNOWN_WORD { ok = text_known_word(system, r, &k, from, len) } else { ok = text_known_character(system, r, &k, from, len, how) }
    if !ok { return null }
    k.head = head
    k.tail = tail
    k.era = g_text_word_cache_era
    *other = *p
    *p = k
    return p
}

fn text_known_chars(int len):ptr<text_simple_char_t> {
    var a = &g_text_simple
    if a.chars.len() < len {
        a.chars.deinit()
        a.chars = vec<text_simple_char_t>.alloc(&ac.heap, text_simple_char_t{}, len + 16)
    }
    return &a.chars[0]
}

// text_simple_word with the features of the run's kind.
fn text_known_shaped(ptr<font_system_t> system, ptr<text_run_t> r, u8 slot, u32 script, ptr<text_simple_char_t> chars, int count, int n, bool letters):ptr<text_word_entry_t> {
    var features = g_text_features
    g_text_features = system.features_of(r.kind, r.custom_index)
    var word = text_simple_word(system, r.font_id, slot, system.optical_at(slot, r.logical), script, chars, count, n, r.joined && letters, letters, true)
    g_text_features = features
    return word
}

// The word of `len` ASCII characters at `from`, or a space.
fn text_known_word(ptr<font_system_t> system, ptr<text_run_t> r, ptr<text_known_t> k, int from, int len):bool {
    if len > TEXT_WORD_MAX_BYTES { return false }
    var ascii = system.ascii_table(r.kind, r.custom_index, r.italic)
    var chars = text_known_chars(len)
    var letters = system.native
    for var i = 0; i < len; i += 1 {
        var c = canvas_byte_at(from as anyptr, i) as int
        if text_line_ascii_alpha(c) { letters = true }
        var glyph = (*canvas_px_ptr(ascii, c) & 0xffff) as u16
        if k.slot != r.base { glyph = text_simple_glyph(system, k.slot, c) }
        *text_simple_at(chars, i) = text_simple_char_t{c: c, at: i, script: OT_SCRIPT_LATIN as u32, glyph: glyph, slot: k.slot}
    }
    k.word = text_known_shaped(system, r, k.slot, OT_SCRIPT_LATIN as u32, chars, len, len, letters)
    return k.word != null
}

// The character of `len` bytes at `from`.
fn text_known_character(ptr<font_system_t> system, ptr<text_run_t> r, ptr<text_known_t> k, int from, int len, int how):bool {
    var c = canvas_byte_at(from as anyptr, 0) as int
    if len == 3 { c = text_known_cp3(from) }
    var got = system.resolve_at(r.kind, r.custom_index, r.italic, c, r.logical)
    if !got.found || system.is_emoji_slot(got.slot) { return false }
    if how != TEXT_KNOWN_ALONE && got.slot == r.base {
        r.shared = true
        return false
    }
    var slot = got.slot
    var glyph = got.glyph
    var own = -1
    if r.step != 0 { own = system.weighted(slot, r.step) }
    var other = 0 as u16
    if own >= 0 { other = text_simple_glyph(system, own as u8, c) }
    if other != 0 {
        slot = own as u8
        glyph = other
    } else if own >= 0 && how != TEXT_KNOWN_ALONE {
        // It keeps the characters around it in the lighter font.
        return false
    }
    *k = text_known_style(system, r, slot, other == 0)
    k.glyph = glyph
    if how == TEXT_KNOWN_ALONE {
        k.scale = text_system_char_advance(system, slot, glyph, r.logical)
        k.mark = k.mark | ((glyph as u64) << 32)
        return true
    }
    var script = OT_SCRIPT_HAN as u32
    if how == TEXT_KNOWN_HIRAGANA { script = OT_SCRIPT_HIRAGANA as u32 }
    if how == TEXT_KNOWN_KATAKANA { script = OT_SCRIPT_KATAKANA as u32 }
    var chars = text_known_chars(1)
    *chars = text_simple_char_t{c: c, at: 0, script: script, glyph: glyph, slot: slot}
    k.word = text_known_shaped(system, r, slot, script, chars, 1, len, false)
    return k.word != null
}

// The character of three bytes at `from`.
fn text_known_cp3(int from):int {
    var p = from as anyptr
    return ((canvas_byte_at(p, 0) as int & 15) << 12) | ((canvas_byte_at(p, 1) as int & 63) << 6) | (canvas_byte_at(p, 2) as int & 63)
}

// How the character `c` is read, 0 for a mark that takes the script of the characters around it, -1 for others.
fn text_known_how(int c):int {
    if c >= 0x4e00 && c <= 0x9fff { return TEXT_KNOWN_HAN }
    var script = text_simple_script(c)
    if script == 0 { return 0 }
    if script == (OT_SCRIPT_HIRAGANA as u32) { return TEXT_KNOWN_HIRAGANA }
    if script == (OT_SCRIPT_KATAKANA as u32) { return TEXT_KNOWN_KATAKANA }
    return -1
}

// How the first character of Han or kana from byte `at` on is read; 0 for none.
fn text_known_ahead(anyptr data, int at_in, int len):int {
    var at = at_in
    for at < len {
        if canvas_byte_at(data, at) < 128 {
            at += 1
            continue
        }
        if (canvas_byte_at(data, at) & 240) != 224 || at + 2 >= len { return 0 }
        var how = text_known_how(text_known_cp3(data as int + at))
        if how != 0 { return how }
        at += 3
    }
    return 0
}

// Whether there is an ASCII letter in the text: eight bytes at a time.
fn text_known_letters(anyptr data, int len):bool {
    var i = 0
    for i + 8 <= len {
        var v = *((data as int + i) as anyptr as ptr<u64>)
        var low = (v & (0x7f7f7f7f7f7f7f7f as u64)) | (0x2020202020202020 as u64)
        // From a on, and not from past z on.
        var from_a = low + (0x1f1f1f1f1f1f1f1f as u64)
        var past_z = low + (0x0505050505050505 as u64)
        if (from_a & ~past_z & ~v & (0x8080808080808080 as u64)) != 0 { return true }
        i += 8
    }
    for i < len {
        if text_line_ascii_alpha(canvas_byte_at(data, i) as int) { return true }
        i += 1
    }
    return false
}

// How many of the bytes from `from` on, of which there are `most`, are printable ASCII other than spaces.
fn text_known_length(int from, int most):int {
    var n = 0
    for n + 8 <= most {
        var v = *((from + n) as anyptr as ptr<u64>)
        // The first byte below ! or above ~ has its top bit set.
        var stop = ((v - (0x2121212121212121 as u64)) | (v + (0x0101010101010101 as u64)) | v) & (0x8080808080808080 as u64)
        if stop != 0 { return n + surface_ctz(stop) / 8 }
        n += 8
    }
    for n < most {
        var b = canvas_byte_at(from as anyptr, n)
        if b <= 32 || b >= 127 { break }
        n += 1
    }
    return n
}

// The line of `text`, if all of it is read here: `out` holds views of it that last until the next one is made.
fn text_known_line(ptr<font_system_t> system, u64 font_id, int kind, int custom_index, int step, bool italic, f32 size, string text, ptr<text_pipeline_layout_t> out):bool {
    var len = text.len()
    if !system.ok || size <= (0.0 as f32) || size != size || len == 0 || g_text_simple_off || system.revision == 0 || g_text_tabular || g_text_row_levels_on { return false }
    text_simple_start()
    var (quarters, logical) = font_quantize(size)
    var r = text_run_of(system, font_id, kind, custom_index, step, italic, quarters, logical)
    if !r.usable { return false }
    var all = &g_text_known
    // A glyph a byte is enough for most lines.
    text_known_room(len)
    var glyphs = &all.glyphs as anyptr as ptr<vec_t>
    var clusters = &all.clusters as anyptr as ptr<vec_t>
    glyphs.length = 0
    clusters.length = 0
    all.pen = 0.0
    var data = text.ref()
    // The last bytes again, with room to read sixteen from any of them.
    [u64; 6] tail = [0, 0, 0, 0, 0, 0]
    var near = len - 16
    if near < 0 { near = 0 }
    libc.memcpy(&tail[0] as anyptr, (data as int + near) as anyptr, (len - near) as u64)
    var squeezed = false
    if system.native || text_known_letters(data, len) {
        var space = text_known_t{}
        // How the last Han or kana was read, and its font: all of them are in one.
        var last = 0
        var font = -1
        var marked = false
        var at = 0
        for at < len {
            var from = data as int + at
            if at >= near { from = &tail[0] as anyptr as int + (at - near) }
            var b = canvas_byte_at(from as anyptr, 0) as int
            if b == 32 {
                // It is the same one each time.
                if space.word == null || space.era != g_text_word_cache_era {
                    var found = text_known(system, r, from, 1, TEXT_KNOWN_WORD)
                    if found == null { return false }
                    space = *found
                }
                all.put(&space, at, 32)
                marked = false
                at += 1
                continue
            }
            if b < 128 {
                var n = text_known_length(data as int + at, len - at)
                if n == 0 { return false }
                var word = text_known(system, r, from, n, TEXT_KNOWN_WORD)
                if word == null { return false }
                all.put_word(word, at, data)
                marked = false
                at += n
                continue
            }
            if r.shared || (b & 240) != 224 || at + 2 >= len { return false }
            var c = text_known_cp3(from)
            var how = text_known_how(c)
            if how < 0 { return false }
            var mark = false
            if how == 0 {
                if last == 0 { last = text_known_ahead(data, at + 3, len) }
                if last <= 0 { return false }
                how = last
                mark = squeeze_candidate(c)
                if mark && marked { squeezed = true }
            }
            marked = mark
            last = how
            var han = text_known(system, r, from, 3, how)
            if han == null || (font >= 0 && font != han.slot as int) { return false }
            font = han.slot as int
            all.put(han, at, c)
            at += 3
        }
    } else {
        // Each character's own advance (text_system_plain).
        var marked = false
        var at = 0
        for at < len {
            var from = data as int + at
            if at >= near { from = &tail[0] as anyptr as int + (at - near) }
            var c = canvas_byte_at(from as anyptr, 0) as int
            var n = 1
            var mark = false
            if c >= 128 {
                if (c & 240) != 224 || at + 2 >= len { return false }
                c = text_known_cp3(from)
                n = 3
                if text_known_how(c) < 0 { return false }
                mark = squeeze_candidate(c)
                if mark && marked { squeezed = true }
            } else if c < 32 || c == 127 {
                return false
            }
            marked = mark
            var k = text_known(system, r, from, n, TEXT_KNOWN_ALONE)
            if k == null { return false }
            var g = text_simple_next(&all.glyphs, line_glyph_t{})
            *(g as anyptr as ptr<u64>) = k.mark
            g.x = all.pen
            g.y = 0.0
            g.base = c
            var cur = all.pen + k.scale
            if k.widen > 0 && c != 32 { cur += k.wider }
            *text_simple_next(&all.clusters, line_cluster_t{}) = line_cluster_t{start: at as u32, end: (at + n) as u32, x: all.pen, w: cur - all.pen, pen: all.pen, glyph: clusters.length as u32}
            all.pen = cur
            at += n
        }
    }
    g_text_simple_lines += 1
    out.status = 1
    out.line = shaped_line_t{dir: TEXT_DIRECTION_LTR, width: all.pen, glyphs: all.glyphs, clusters: all.clusters}
    out.width = all.pen
    out.size = logical
    if squeezed { text_system_squeeze(system, out, logical) }
    out.glyph_count = glyphs.length as int
    out.missing = 0
    out.ascent = r.ascent
    out.descent = r.descent
    return true
}

// Room for `more` glyphs and clusters.
fn text_known_room(int more):void {
    var all = &g_text_known
    var glyphs = &all.glyphs as anyptr as ptr<vec_t>
    for glyphs.capacity < glyphs.length + more {
        all.glyphs.grow()
    }
    var clusters = &all.clusters as anyptr as ptr<vec_t>
    for clusters.capacity < clusters.length + more {
        all.clusters.grow()
    }
}

// Adds a word of one character, `c`, which starts at byte `at`.
fn text_known_all_t.put(*self, ptr<text_known_t> k, int at, int c):void {
    var e = k.word
    if e.glyphs != 1 || e.clusters != 1 {
        self.put_clusters(k, at, null, c)
        return
    }
    var glyphs = &self.glyphs as anyptr as ptr<vec_t>
    var clusters = &self.clusters as anyptr as ptr<vec_t>
    if glyphs.length == glyphs.capacity || clusters.length == clusters.capacity { text_known_room(16) }
    var from = e.glyph(0)
    var pen = self.pen
    var g = (glyphs.data as int + (glyphs.length as int) * @sizeof(line_glyph_t)) as anyptr as ptr<line_glyph_t>
    *(g as anyptr as ptr<u64>) = k.mark | ((from.id as u64) << 32)
    g.x = pen + from.dx * k.scale
    g.y = from.dy * k.scale
    g.base = c
    var cur = pen + from.adv * k.scale
    if c != 32 && k.widen > 0 { cur += k.wider }
    var n = 1
    if c >= 128 { n = 3 }
    var cl = (clusters.data as int + (clusters.length as int) * @sizeof(line_cluster_t)) as anyptr as ptr<line_cluster_t>
    *cl = line_cluster_t{start: at as u32, end: (at + n) as u32, x: pen, w: cur - pen, pen: pen, glyph: glyphs.length as u32}
    glyphs.length += 1
    clusters.length += 1
    self.pen = cur
}

// Adds a word of ASCII characters, which starts at byte `at` of `data`.
fn text_known_all_t.put_word(*self, ptr<text_known_t> k, int at, anyptr data):void {
    self.put_clusters(k, at, data, 0)
}

// Adds the clusters of a word that starts at byte `at`: the character `c`, or those of `data`.
fn text_known_all_t.put_clusters(*self, ptr<text_known_t> k, int at, anyptr data, int c):void {
    var e = k.word
    var glyphs = &self.glyphs as anyptr as ptr<vec_t>
    var clusters = &self.clusters as anyptr as ptr<vec_t>
    if glyphs.length + (e.glyphs as i64) > glyphs.capacity || clusters.length + (e.clusters as i64) > clusters.capacity { text_known_room(e.glyphs as int + e.clusters as int) }
    var scale = k.scale
    var mark = k.mark
    var widened = k.widen > 0
    var from = e.glyph(0) as anyptr as int
    var g = glyphs.data as int + (glyphs.length as int) * @sizeof(line_glyph_t)
    var cl = clusters.data as int + (clusters.length as int) * @sizeof(line_cluster_t)
    var own = e.cluster(0) as anyptr as int
    var end = own + (e.clusters as int) * @sizeof(text_word_cluster_t)
    var index = glyphs.length as int
    var pen = self.pen
    for own < end {
        var part = own as anyptr as ptr<text_word_cluster_t>
        var start = at + (part.start as int)
        var stop = at + (part.end as int)
        if stop <= start { stop = start + 1 }
        var base = c
        if data != null { base = canvas_byte_at(data, start) as int }
        var cur = pen
        var first = index
        var m = part.glyphs as int
        for m > 0 {
            var w = from as anyptr as ptr<text_word_glyph_t>
            var to = g as anyptr as ptr<line_glyph_t>
            *(g as anyptr as ptr<u64>) = mark | ((w.id as u64) << 32)
            to.x = cur + w.dx * scale
            to.y = w.dy * scale
            to.base = base
            cur += w.adv * scale
            from += @sizeof(text_word_glyph_t)
            g += @sizeof(line_glyph_t)
            index += 1
            m -= 1
        }
        if widened && base != 32 { cur += k.wider }
        var to = cl as anyptr as ptr<line_cluster_t>
        *to = line_cluster_t{start: start as u32, end: stop as u32, x: pen, w: cur - pen, pen: pen, glyph: first as u32}
        cl += @sizeof(line_cluster_t)
        own += @sizeof(text_word_cluster_t)
        pen = cur
    }
    glyphs.length = index as i64
    clusters.length += e.clusters as i64
    self.pen = pen
}
