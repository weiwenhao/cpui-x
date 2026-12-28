mod render

import allocator as ac

// The Arabic shaper: harfrust 0.16.2 src/ot/shaper/arabic.rs and
// arabic_fallback.rs. The shaping action lives in ot_info_t.aux.

const OT_ARABIC_HAS_STCH = 0x1000000

const OT_JT_U = 0
const OT_JT_L = 1
const OT_JT_R = 2
const OT_JT_D = 3
const OT_JT_ALAPH = 4
const OT_JT_DALATH_RISH = 5
const OT_JT_T = 6
const OT_JT_X = 7

const OT_AA_ISOL = 0
const OT_AA_FINA = 1
const OT_AA_FIN2 = 2
const OT_AA_FIN3 = 3
const OT_AA_MEDI = 4
const OT_AA_MED2 = 5
const OT_AA_INIT = 6
const OT_AA_NONE = 7
const OT_AA_STCH_FIXED = 8
const OT_AA_STCH_REPEATING = 9

// STATE_TABLE: 7 states by 6 joining types of (prev action, current action, next state).
[u8; 126] ot_arabic_states = [
    7, 7, 0, 7, 0, 2, 7, 0, 1, 7, 0, 2, 7, 0, 1, 7, 0, 6,
    7, 7, 0, 7, 0, 2, 7, 0, 1, 7, 0, 2, 7, 2, 5, 7, 0, 6,
    7, 7, 0, 7, 0, 2, 6, 1, 1, 6, 1, 3, 6, 1, 4, 6, 1, 6,
    7, 7, 0, 7, 0, 2, 4, 1, 1, 4, 1, 3, 4, 1, 4, 4, 1, 6,
    7, 7, 0, 7, 0, 2, 5, 0, 1, 5, 0, 2, 5, 2, 5, 5, 0, 6,
    7, 7, 0, 7, 0, 2, 0, 0, 1, 0, 0, 2, 0, 2, 5, 0, 0, 6,
    7, 7, 0, 7, 0, 2, 7, 0, 1, 7, 0, 2, 7, 3, 5, 7, 0, 6,
]

[u32; 14] ot_arabic_modifier_marks = [
    0x0654, 0x0655, 0x0658, 0x06DC, 0x06E3, 0x06E7, 0x06E8, 0x08CA, 0x08CB, 0x08CD, 0x08CE, 0x08CF, 0x08D3, 0x08F3,
]

fn ot_arabic_feature_tag(int i):u32 {
    if i == 0 { return ot_tg('isol') }
    if i == 1 { return ot_tg('fina') }
    if i == 2 { return ot_tg('fin2') }
    if i == 3 { return ot_tg('fin3') }
    if i == 4 { return ot_tg('medi') }
    if i == 5 { return ot_tg('med2') }
    return ot_tg('init')
}

fn ot_arabic_feature_is_syriac(u32 tag):bool {
    var last = (tag & 0xFF) as int
    return last == 0x32 || last == 0x33
}

fn ot_arabic_b4(int base, int i):int {
    return ((ot_arabic_joining_u8[base + (i >> 1)] as int) >> ((i & 1) << 2)) & 15
}

fn ot_arabic_joining_type_raw(int u):int {
    if u >= 125260 { return 7 }
    var a = ot_arabic_b4(0, u >> 9)
    var b = ot_arabic_joining_u8[123 + (a << 3) + ((u >> 6) & 7)] as int
    var c = ot_arabic_joining_u8[209 + b + ((u >> 3) & 7)] as int
    return ot_arabic_b4(441, (c << 3) + (u & 7))
}

fn ot_arabic_joining_type(int u, int gc):int {
    var t = ot_arabic_joining_type_raw(u)
    if t != OT_JT_X { return t }
    if gc == OT_GC_MN || gc == OT_GC_ME || gc == OT_GC_CF { return OT_JT_T }
    return OT_JT_U
}

fn ot_arabic_is_word_category(int gc):bool {
    return gc == OT_GC_CN || gc == OT_GC_CO || gc == OT_GC_LM || gc == OT_GC_LO || gc == OT_GC_MC || gc == OT_GC_ME || gc == OT_GC_MN || gc == OT_GC_ND || gc == OT_GC_NL || gc == OT_GC_NO || gc == OT_GC_SC || gc == OT_GC_SK || gc == OT_GC_SM || gc == OT_GC_SO
}

fn ot_arabic_collect_features(ptr<ot_planner_t> p):void {
    var mp = &p.map
    mp.enable_feature(ot_tg('stch'), OT_F_NONE, 1)
    mp.add_gsub_pause(OT_PAUSE_ARABIC_STCH)
    mp.enable_feature(ot_tg('ccmp'), OT_F_MANUAL_ZWJ, 1)
    mp.enable_feature(ot_tg('locl'), OT_F_MANUAL_ZWJ, 1)
    mp.add_gsub_pause(OT_PAUSE_NONE)
    var i = 0
    for i < 7 {
        var tag = ot_arabic_feature_tag(i)
        var flags = OT_F_MANUAL_ZWJ
        if p.script == OT_SCRIPT_ARABIC && !ot_arabic_feature_is_syriac(tag) { flags = flags | OT_F_HAS_FALLBACK }
        mp.add_feature(tag, flags, 1)
        mp.add_gsub_pause(OT_PAUSE_NONE)
        i += 1
    }
    mp.add_gsub_pause(OT_PAUSE_ARABIC_DEALLOC)
    mp.enable_feature(ot_tg('rlig'), OT_F_MANUAL_ZWJ | OT_F_HAS_FALLBACK, 1)
    if p.script == OT_SCRIPT_ARABIC { mp.add_gsub_pause(OT_PAUSE_ARABIC_FALLBACK) }
    mp.enable_feature(ot_tg('calt'), OT_F_MANUAL_ZWJ, 1)
    if !mp.has_feature(ot_tg('rclt')) { mp.add_gsub_pause(OT_PAUSE_NONE) }
    mp.enable_feature(ot_tg('liga'), OT_F_MANUAL_ZWJ, 1)
    mp.enable_feature(ot_tg('clig'), OT_F_MANUAL_ZWJ, 1)
    mp.enable_feature(ot_tg('mset'), OT_F_MANUAL_ZWJ, 1)
}

fn ot_arabic_data_create(ptr<ot_plan_t> plan):void {
    plan.has_stch = plan.map.get_1_mask(ot_tg('stch')) != 0
    var do_fallback = plan.script == OT_SCRIPT_ARABIC
    var i = 0
    for i < 7 {
        var tag = ot_arabic_feature_tag(i)
        plan.masks[i] = plan.map.get_1_mask(tag)
        do_fallback = do_fallback && (ot_arabic_feature_is_syriac(tag) || plan.map.needs_fallback(tag))
        i += 1
    }
    plan.masks[7] = 0
    plan.do_fallback = do_fallback
}

fn ot_arabic_joining(ptr<ot_buffer_t> buffer):void {
    var prev = -1
    var state = 0
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        var t = ot_arabic_joining_type(info.glyph as int, info.gc())
        if t == OT_JT_T {
            info.aux = OT_AA_NONE as u8
            i += 1
            continue
        }
        var entry = (state * 6 + t) * 3
        var prev_action = ot_arabic_states[entry] as int
        if prev_action != OT_AA_NONE && prev >= 0 {
            buffer.info[prev].aux = prev_action as u8
        }
        buffer.info[i].aux = ot_arabic_states[entry + 1]
        prev = i
        state = ot_arabic_states[entry + 2] as int
        i += 1
    }
}

fn ot_arabic_setup_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    ot_arabic_joining(buffer)
    if plan.script == OT_SCRIPT_MONGOLIAN && buffer.len > 0 {
        var action = buffer.info[0].aux
        var i = 1
        for i < buffer.len {
            var u = buffer.info[i].glyph as int
            if (u >= 0x180B && u <= 0x180D) || u == 0x180F { buffer.info[i].aux = action }
            action = buffer.info[i].aux
            i += 1
        }
    }
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        info.mask = info.mask | plan.masks[info.aux as int]
        i += 1
    }
}

fn ot_arabic_record_stch(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):bool {
    if !plan.has_stch { return false }
    var has_stch = false
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        if info.multiplied() {
            if info.lig_comp() % 2 != 0 { info.aux = OT_AA_STCH_REPEATING as u8 } else { info.aux = OT_AA_STCH_FIXED as u8 }
            has_stch = true
        }
        i += 1
    }
    if has_stch { buffer.scratch_flags = buffer.scratch_flags | (OT_ARABIC_HAS_STCH as u32) }
    return false
}

fn ot_arabic_is_stch(int a):bool { return a == OT_AA_STCH_FIXED || a == OT_AA_STCH_REPEATING }

fn ot_arabic_postprocess_glyphs(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    if (buffer.scratch_flags & (OT_ARABIC_HAS_STCH as u32)) == 0 { return }
    var rtl = buffer.direction == OT_DIR_RTL
    if !rtl { buffer.reverse() }
    ot_arabic_apply_stch(font, buffer, rtl)
    if !rtl { buffer.reverse() }
}

fn ot_clamp_i32(i64 v):int {
    if v > (2147483647 as i64) { return 2147483647 }
    if v < (-2147483648 as i64) { return -2147483648 }
    return v as int
}

fn ot_arabic_apply_stch(ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, bool rtl):void {
    var extra = 0
    var step = 0
    for step < 2 {
        var new_len = buffer.len + extra
        var i = buffer.len
        var j = new_len
        for i != 0 {
            if !ot_arabic_is_stch(buffer.info[i - 1].aux as int) {
                if step == 1 {
                    j -= 1
                    buffer.info[j] = buffer.info[i - 1]
                    buffer.pos[j] = buffer.pos[i - 1]
                }
                i -= 1
                continue
            }
            var w_total = 0
            var w_fixed = 0
            var w_repeating = 0
            var n_fixed = 0
            var n_repeating = 0
            var end = i
            for i != 0 && ot_arabic_is_stch(buffer.info[i - 1].aux as int) {
                i -= 1
                if step == 0 { buffer.pos[i].stch_width = font.h_advance(buffer.info[i].glyph as int) as u32 }
                var width = buffer.pos[i].stch_width as int
                if (buffer.info[i].aux as int) == OT_AA_STCH_FIXED {
                    w_fixed = ot_sat32(w_fixed + width)
                    n_fixed += 1
                } else {
                    w_repeating = ot_sat32(w_repeating + width)
                    n_repeating += 1
                }
            }
            var start = i
            var context = i
            for context != 0 {
                var info = &buffer.info[context - 1]
                if ot_arabic_is_stch(info.aux as int) || !(info.is_default_ignorable() || ot_arabic_is_word_category(info.gc())) { break }
                context -= 1
                w_total = ot_sat32(w_total + (buffer.pos[context].x_advance as int))
            }
            i += 1
            var n_copies = 0
            var w_remaining = ot_sat32(w_total - w_fixed)
            var remaining = (w_total as i64) - (w_fixed as i64)
            var repeating = w_repeating as i64
            if remaining > repeating && repeating > (0 as i64) { n_copies = ot_clamp_i32(remaining / repeating - (1 as i64)) }
            var extra_repeat_overlap = 0
            var shortfall = remaining - repeating * ((n_copies as i64) + (1 as i64))
            if shortfall <= (0 as i64) { w_remaining = ot_clamp_i32(-shortfall) }
            if shortfall > (0 as i64) && n_repeating > 0 {
                n_copies += 1
                var excess = ((n_copies as i64) + (1 as i64)) * repeating - remaining
                if excess > (0 as i64) {
                    extra_repeat_overlap = ot_clamp_i32(excess / ((n_copies as i64) * (n_repeating as i64)))
                    w_remaining = 0
                }
            }
            var max_copies = 0
            if n_repeating > 0 {
                var base_glyphs = n_fixed + n_repeating
                if base_glyphs < 256 { max_copies = (256 - base_glyphs) / n_repeating }
            }
            if n_copies > max_copies { n_copies = max_copies }
            if step == 0 {
                extra += n_copies * n_repeating
            } else {
                var x_offset = w_remaining / 2
                if !rtl { x_offset = -x_offset }
                var k = end
                for k > start {
                    var info = buffer.info[k - 1]
                    var width = buffer.pos[k - 1].stch_width as int
                    var repeat = 1
                    if (info.aux as int) == OT_AA_STCH_REPEATING { repeat += n_copies }
                    var pos = buffer.pos[k - 1]
                    pos.x_advance = 0
                    var n = 0
                    for n < repeat {
                        if rtl {
                            x_offset = ot_sat32(x_offset - width)
                            if n > 0 { x_offset = ot_sat32(x_offset + extra_repeat_overlap) }
                        }
                        pos.x_offset = x_offset as i32
                        j -= 1
                        buffer.info[j] = info
                        buffer.pos[j] = pos
                        if !rtl {
                            x_offset = ot_sat32(x_offset + width)
                            if n > 0 { x_offset = ot_sat32(x_offset - extra_repeat_overlap) }
                        }
                        n += 1
                    }
                    buffer.pos[k - 1] = pos
                    k -= 1
                }
            }
            i -= 1
        }
        if step == 0 {
            if !buffer.ensure(buffer.len + extra) { return }
        } else {
            buffer.len = new_len
        }
        step += 1
    }
}

fn ot_arabic_is_modifier_mark(int u):bool {
    var i = 0
    for i < 14 {
        if (ot_arabic_modifier_marks[i] as int) == u { return true }
        i += 1
    }
    return false
}

fn ot_arabic_reorder_marks(ptr<ot_buffer_t> buffer, int start_in, int end):void {
    var start = start_in
    var i = start
    var round = 0
    for round < 2 {
        var cc = 220
        if round == 1 { cc = 230 }
        round += 1
        for i < end && buffer.info[i].mcc() < cc {
            i += 1
        }
        if i == end { break }
        if buffer.info[i].mcc() > cc { continue }
        var j = i
        for j < end && buffer.info[j].mcc() == cc && ot_arabic_is_modifier_mark(buffer.info[j].glyph as int) {
            j += 1
        }
        if i == j { continue }
        buffer.merge_clusters(start, j)
        // Rotate info[start..j] left by i - start.
        var n = j - start
        var shift = i - start
        var tmp = vec<ot_info_t>.alloc(&ac.heap, ot_info_t{}, n)
        var k = 0
        for k < n {
            tmp[k] = buffer.info[start + k]
            k += 1
        }
        k = 0
        for k < n {
            buffer.info[start + k] = tmp[(k + shift) % n]
            k += 1
        }
        tmp.deinit()
        var new_start = start + j - i
        var new_cc = 25
        if cc == 230 { new_cc = 26 }
        k = start
        for k < new_start {
            buffer.info[k].set_mcc(new_cc)
            k += 1
        }
        start = new_start
        i = j
    }
}

// --- fallback shaping -------------------------------------------------------------

type ot_pair16_t = struct {
    int a
    int b
}

fn ot_put16(ptr<vec<u8>> data, int v):void {
    data.push(((v >> 8) & 0xFF) as u8)
    data.push((v & 0xFF) as u8)
}

fn ot_patch16(ptr<vec<u8>> data, int at, int v):void {
    (*data)[at] = ((v >> 8) & 0xFF) as u8
    (*data)[at + 1] = (v & 0xFF) as u8
}

// mappings: (glyph, substitute) sorted by glyph.
fn ot_serialize_single(vec<ot_pair16_t> mappings, int flags):vec<u8> {
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var n = mappings.len()
    ot_put16(&data, 1)
    ot_put16(&data, flags)
    ot_put16(&data, 1)
    ot_put16(&data, 8)
    ot_put16(&data, 2)
    ot_put16(&data, 6 + 2 * n)
    ot_put16(&data, n)
    var i = 0
    for i < n {
        ot_put16(&data, mappings[i].b)
        i += 1
    }
    ot_put16(&data, 1)
    ot_put16(&data, n)
    i = 0
    for i < n {
        ot_put16(&data, mappings[i].a)
        i += 1
    }
    return data
}

// ligs: rows of width components followed by the ligature, sorted by first component.
fn ot_serialize_ligature(vec<int> ligs, int width, int flags):vec<u8> {
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var row = width + 1
    var count = ligs.len() / row
    var starts = vec<int>.alloc(&ac.heap, 0, 0)
    var r = 0
    for r < count {
        if r == 0 || ligs[r * row] != ligs[(r - 1) * row] { starts.push(r) }
        r += 1
    }
    var set_count = starts.len()
    ot_put16(&data, 4)
    ot_put16(&data, flags)
    ot_put16(&data, 1)
    ot_put16(&data, 8)
    ot_put16(&data, 1)
    var coverage_at = data.len()
    ot_put16(&data, 0)
    ot_put16(&data, set_count)
    var sets_at = data.len()
    var s = 0
    for s < set_count {
        ot_put16(&data, 0)
        s += 1
    }
    ot_patch16(&data, coverage_at, data.len() - 8)
    ot_put16(&data, 1)
    ot_put16(&data, set_count)
    s = 0
    for s < set_count {
        ot_put16(&data, ligs[starts[s] * row])
        s += 1
    }
    s = 0
    for s < set_count {
        var set_start = starts[s]
        var set_end = count
        if s + 1 < set_count { set_end = starts[s + 1] }
        var set_at = data.len()
        ot_patch16(&data, sets_at + 2 * s, set_at - 8)
        ot_put16(&data, set_end - set_start)
        var offsets_at = data.len()
        var k = set_start
        for k < set_end {
            ot_put16(&data, 0)
            k += 1
        }
        k = set_start
        for k < set_end {
            ot_patch16(&data, offsets_at + 2 * (k - set_start), data.len() - set_at)
            ot_put16(&data, ligs[k * row + width])
            ot_put16(&data, width)
            var c = 1
            for c < width {
                ot_put16(&data, ligs[k * row + c])
                c += 1
            }
            k += 1
        }
        s += 1
    }
    starts.deinit()
    return data
}

fn ot_arabic_glyph16(ptr<ot_font_t> font, int cp):int {
    var g = font.nominal(cp)
    if g < 0 || g > 0xFFFF { return -1 }
    return g
}

fn ot_arabic_synth_single(ptr<ot_plan_t> plan, ptr<ot_font_t> font, int feature_index, u32 mask):void {
    var mappings = vec<ot_pair16_t>.alloc(&ac.heap, ot_pair16_t{}, 0)
    var i = 0
    for i < OT_ARABIC_SHAPING_COUNT {
        var form = ot_arabic_shaping[i * 5 + 1 + feature_index] as int
        if form != 0 {
            var glyph = ot_arabic_glyph16(font, ot_arabic_shaping[i * 5] as int)
            var substitute = ot_arabic_glyph16(font, form)
            if glyph >= 0 && substitute >= 0 && glyph != substitute { mappings.push(ot_pair16_t{a: glyph, b: substitute}) }
        }
        i += 1
    }
    if mappings.len() > 0 {
        // Stable insertion sort by glyph.
        var k = 1
        for k < mappings.len() {
            var v = mappings[k]
            var m = k
            for m > 0 && mappings[m - 1].a > v.a {
                mappings[m] = mappings[m - 1]
                m -= 1
            }
            mappings[m] = v
            k += 1
        }
        plan.fallback.push(ot_synth_lookup_t{data: ot_serialize_single(mappings, OT_LOOKUP_IGNORE_MARKS), mask: mask})
    }
    mappings.deinit()
}

fn ot_arabic_synth_ligature(ptr<ot_plan_t> plan, ptr<ot_font_t> font, int table, int width, int flags, u32 mask):void {
    var count = OT_ARABIC_LIG3_COUNT
    if table == 1 { count = OT_ARABIC_LIG_COUNT }
    if table == 2 { count = OT_ARABIC_LIG_MARK_COUNT }
    var row = width + 1
    var ligs = vec<int>.alloc(&ac.heap, 0, 0)
    var r = 0
    for r < count {
        var ok = true
        [int; 4] glyphs = [0, 0, 0, 0]
        var c = 0
        for c < row {
            var cp = 0
            if table == 0 { cp = ot_arabic_lig3[r * row + c] as int }
            if table == 1 { cp = ot_arabic_lig[r * row + c] as int }
            if table == 2 { cp = ot_arabic_lig_mark[r * row + c] as int }
            var g = ot_arabic_glyph16(font, cp)
            if g < 0 {
                ok = false
                break
            }
            glyphs[c] = g
            c += 1
        }
        if ok {
            c = 0
            for c < row {
                ligs.push(glyphs[c])
                c += 1
            }
        }
        r += 1
    }
    var n = ligs.len() / row
    if n > 0 {
        // Stable insertion sort of rows by first component.
        var k = 1
        for k < n {
            var m = k
            for m > 0 && ligs[(m - 1) * row] > ligs[m * row] {
                var c = 0
                for c < row {
                    var t = ligs[m * row + c]
                    ligs[m * row + c] = ligs[(m - 1) * row + c]
                    ligs[(m - 1) * row + c] = t
                    c += 1
                }
                m -= 1
            }
            k += 1
        }
        plan.fallback.push(ot_synth_lookup_t{data: ot_serialize_ligature(ligs, width, flags), mask: mask})
    }
    ligs.deinit()
}

[u32; 46] ot_win1256_init = [198, 162, 200, 4, 201, 5, 202, 5, 203, 6, 204, 7, 205, 9, 206, 11, 211, 13, 212, 14, 213, 15, 214, 26, 218, 27, 219, 30, 221, 128, 222, 131, 223, 140, 225, 141, 227, 142, 228, 143, 229, 144, 236, 154, 237, 154]
[u32; 54] ot_win1256_medi = [165, 170, 178, 179, 180, 185, 198, 162, 200, 4, 201, 5, 202, 5, 203, 6, 204, 7, 205, 9, 206, 11, 211, 13, 212, 14, 213, 15, 214, 26, 218, 28, 219, 31, 221, 129, 222, 138, 223, 140, 225, 141, 227, 142, 228, 143, 229, 149, 236, 154, 237, 154, 252, 255]
[u32; 36] ot_win1256_fina = [165, 170, 178, 179, 180, 185, 194, 2, 195, 1, 197, 3, 198, 181, 199, 0, 201, 159, 204, 8, 205, 10, 206, 12, 218, 29, 219, 127, 229, 152, 236, 160, 237, 156, 252, 255]
[u32; 12] ot_win1256_lam_alef = [225, 199, 165, 225, 195, 178, 225, 194, 180, 225, 197, 252]
[u32; 9] ot_win1256_shadda = [248, 243, 172, 248, 245, 173, 248, 246, 175]

fn ot_win1256_single(ptr<ot_plan_t> plan, u32 mask, int which):void {
    if mask == 0 { return }
    var mappings = vec<ot_pair16_t>.alloc(&ac.heap, ot_pair16_t{}, 0)
    var n = 23
    if which == 1 { n = 27 }
    if which == 2 { n = 18 }
    var i = 0
    for i < n {
        if which == 0 { mappings.push(ot_pair16_t{a: ot_win1256_init[2 * i] as int, b: ot_win1256_init[2 * i + 1] as int}) }
        if which == 1 { mappings.push(ot_pair16_t{a: ot_win1256_medi[2 * i] as int, b: ot_win1256_medi[2 * i + 1] as int}) }
        if which == 2 { mappings.push(ot_pair16_t{a: ot_win1256_fina[2 * i] as int, b: ot_win1256_fina[2 * i + 1] as int}) }
        i += 1
    }
    plan.fallback.push(ot_synth_lookup_t{data: ot_serialize_single(mappings, OT_LOOKUP_IGNORE_MARKS), mask: mask})
    mappings.deinit()
}

fn ot_win1256_ligature(ptr<ot_plan_t> plan, u32 mask, bool shadda, int flags):void {
    if mask == 0 { return }
    var ligs = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    var n = 12
    if shadda { n = 9 }
    for i < n {
        if shadda { ligs.push(ot_win1256_shadda[i] as int) } else { ligs.push(ot_win1256_lam_alef[i] as int) }
        i += 1
    }
    plan.fallback.push(ot_synth_lookup_t{data: ot_serialize_ligature(ligs, 2, flags), mask: mask})
    ligs.deinit()
}

fn ot_arabic_build_fallback(ptr<ot_plan_t> plan, ptr<ot_font_t> font):void {
    var mp = &plan.map
    var f = 0
    for f < 7 {
        var tag = ot_tg('rlig')
        if f == 0 { tag = ot_tg('init') }
        if f == 1 { tag = ot_tg('medi') }
        if f == 2 { tag = ot_tg('fina') }
        if f == 3 { tag = ot_tg('isol') }
        var mask = mp.get_1_mask(tag)
        if mask != 0 {
            if f <= 3 { ot_arabic_synth_single(plan, font, f, mask) }
            if f == 4 { ot_arabic_synth_ligature(plan, font, 0, 3, OT_LOOKUP_IGNORE_MARKS, mask) }
            if f == 5 { ot_arabic_synth_ligature(plan, font, 1, 2, OT_LOOKUP_IGNORE_MARKS, mask) }
            if f == 6 { ot_arabic_synth_ligature(plan, font, 2, 2, 0, mask) }
        }
        f += 1
    }
    if plan.fallback.len() > 0 { return }
    // Legacy Windows-1256 fonts.
    if font.nominal(0x0627) != 199 || font.nominal(0x0644) != 225 || font.nominal(0x0649) != 236 || font.nominal(0x064A) != 237 || font.nominal(0x0652) != 250 { return }
    var rlig = mp.get_1_mask(ot_tg('rlig'))
    ot_win1256_ligature(plan, rlig, false, OT_LOOKUP_IGNORE_MARKS)
    ot_win1256_single(plan, mp.get_1_mask(ot_tg('init')), 0)
    ot_win1256_single(plan, mp.get_1_mask(ot_tg('medi')), 1)
    ot_win1256_single(plan, mp.get_1_mask(ot_tg('fina')), 2)
    ot_win1256_ligature(plan, rlig, true, 0)
}

fn ot_apply_synth_lookup(ptr<ot_apply_t> ctx, ptr<ot_synth_lookup_t> synth):void {
    var buffer = ctx.buffer
    if buffer.len == 0 || ctx.lookup_mask == 0 { return }
    if !buffer.charge_ops(buffer.len / 16) { return }
    ctx.data = ot_vec_data(&synth.data) as anyptr
    ctx.len = synth.data.len()
    var lookup = font_lookup_t{offset: 0, limit: ctx.len, kind: ctx.r16(0), count: ctx.r16(4), props: ctx.r16(2), subst: true}
    ctx.lookup_props = lookup.props
    ctx.update_matchers()
    buffer.clear_output()
    buffer.idx = 0
    ctx.apply_forward(&lookup)
    buffer.sync()
    ctx.data = ctx.face.data
    ctx.len = ctx.face.len
}

fn ot_arabic_fallback_shape(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    if !plan.do_fallback { return false }
    if !plan.fallback_built {
        plan.fallback_built = true
        ot_arabic_build_fallback(plan, font)
    }
    if plan.fallback.len() > 0 {
        var ctx = ot_apply_new()
        ctx.start(font.face, buffer, false)
        var i = 0
        for i < plan.fallback.len() {
            ctx.set_lookup_mask(plan.fallback[i].mask)
            ot_apply_synth_lookup(&ctx, &plan.fallback[i])
            i += 1
        }
        ctx.positions.deinit()
    }
    return true
}
