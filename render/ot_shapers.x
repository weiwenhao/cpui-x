mod render

// The Hebrew, Thai and Hangul shapers: harfrust 0.16.2 src/ot/shaper/
// hebrew.rs, thai.rs and hangul.rs.

// --- Hebrew -------------------------------------------------------------------------

[u32; 27] ot_hebrew_dagesh_forms = [
    0xFB30, 0xFB31, 0xFB32, 0xFB33, 0xFB34, 0xFB35, 0xFB36, 0x0000, 0xFB38, 0xFB39, 0xFB3A, 0xFB3B, 0xFB3C, 0x0000,
    0xFB3E, 0x0000, 0xFB40, 0xFB41, 0x0000, 0xFB43, 0xFB44, 0x0000, 0xFB46, 0xFB47, 0xFB48, 0xFB49, 0xFB4A,
]

fn ot_hebrew_reorder_marks(ptr<ot_buffer_t> buffer, int start, int end):void {
    var k = start
    for k + 2 < end {
        var c0 = buffer.info[k].mcc()
        var c1 = buffer.info[k + 1].mcc()
        var c2 = buffer.info[k + 2].mcc()
        // patah or qamats, sheva or hiriq, meteg or below.
        if (c0 == 20 || c0 == 21) && (c1 == 22 || c1 == 23) && (c2 == 25 || c2 == 220) {
            var i = k + 2
            buffer.merge_clusters(i - 1, i + 1)
            var t = buffer.info[i - 1]
            buffer.info[i - 1] = buffer.info[i]
            buffer.info[i] = t
            return
        }
        k += 1
    }
}

fn ot_hebrew_compose(ptr<ot_plan_t> plan, int a, int b):int {
    var c = ot_compose(a, b)
    if c != 0 { return c }
    if plan.has_gpos_mark { return 0 }
    if b == 0x05B4 {
        if a == 0x05D9 { return 0xFB1D }
        return 0
    }
    if b == 0x05B7 {
        if a == 0x05D9 { return 0xFB1F }
        if a == 0x05D0 { return 0xFB2E }
        return 0
    }
    if b == 0x05B8 {
        if a == 0x05D0 { return 0xFB2F }
        return 0
    }
    if b == 0x05B9 {
        if a == 0x05D5 { return 0xFB4B }
        return 0
    }
    if b == 0x05BC {
        if a >= 0x05D0 && a <= 0x05EA { return ot_hebrew_dagesh_forms[a - 0x05D0] as int }
        if a == 0xFB2A { return 0xFB2C }
        if a == 0xFB2B { return 0xFB2D }
        return 0
    }
    if b == 0x05BF {
        if a == 0x05D1 { return 0xFB4C }
        if a == 0x05DB { return 0xFB4D }
        if a == 0x05E4 { return 0xFB4E }
        return 0
    }
    if b == 0x05C1 {
        if a == 0x05E9 { return 0xFB2A }
        if a == 0xFB49 { return 0xFB2C }
        return 0
    }
    if b == 0x05C2 {
        if a == 0x05E9 { return 0xFB2B }
        if a == 0xFB49 { return 0xFB2D }
        return 0
    }
    return 0
}

// --- Thai ---------------------------------------------------------------------------

const OT_THAI_NC = 0
const OT_THAI_AC = 1
const OT_THAI_RC = 2
const OT_THAI_DC = 3
const OT_THAI_NOT_CONSONANT = 4

const OT_THAI_AV = 0
const OT_THAI_BV = 1
const OT_THAI_T = 2
const OT_THAI_NOT_MARK = 3

const OT_THAI_NOP = 0
const OT_THAI_SD = 1
const OT_THAI_SL = 2
const OT_THAI_SDL = 3
const OT_THAI_RD = 4

fn ot_thai_consonant_type(int u):int {
    if u == 0x0E1B || u == 0x0E1D || u == 0x0E1F { return OT_THAI_AC }
    if u == 0x0E0D || u == 0x0E10 { return OT_THAI_RC }
    if u == 0x0E0E || u == 0x0E0F { return OT_THAI_DC }
    if u >= 0x0E01 && u <= 0x0E2E { return OT_THAI_NC }
    return OT_THAI_NOT_CONSONANT
}

fn ot_thai_mark_type(int u):int {
    if u == 0x0E31 || (u >= 0x0E34 && u <= 0x0E37) || u == 0x0E47 || (u >= 0x0E4D && u <= 0x0E4E) { return OT_THAI_AV }
    if u >= 0x0E38 && u <= 0x0E3A { return OT_THAI_BV }
    if u >= 0x0E48 && u <= 0x0E4C { return OT_THAI_T }
    return OT_THAI_NOT_MARK
}

// (u, windows PUA, mac PUA) rows.
[u32; 24] ot_thai_sd = [0x0E48, 0xF70A, 0xF88B, 0x0E49, 0xF70B, 0xF88E, 0x0E4A, 0xF70C, 0xF891, 0x0E4B, 0xF70D, 0xF894, 0x0E4C, 0xF70E, 0xF897, 0x0E38, 0xF718, 0xF89B, 0x0E39, 0xF719, 0xF89C, 0x0E3A, 0xF71A, 0xF89D]
[u32; 15] ot_thai_sdl = [0x0E48, 0xF705, 0xF88C, 0x0E49, 0xF706, 0xF88F, 0x0E4A, 0xF707, 0xF892, 0x0E4B, 0xF708, 0xF895, 0x0E4C, 0xF709, 0xF898]
[u32; 36] ot_thai_sl = [0x0E48, 0xF713, 0xF88A, 0x0E49, 0xF714, 0xF88D, 0x0E4A, 0xF715, 0xF890, 0x0E4B, 0xF716, 0xF893, 0x0E4C, 0xF717, 0xF896, 0x0E31, 0xF710, 0xF884, 0x0E34, 0xF701, 0xF885, 0x0E35, 0xF702, 0xF886, 0x0E36, 0xF703, 0xF887, 0x0E37, 0xF704, 0xF888, 0x0E47, 0xF712, 0xF889, 0x0E4D, 0xF711, 0xF899]
[u32; 6] ot_thai_rd = [0x0E0D, 0xF70F, 0xF89A, 0x0E10, 0xF700, 0xF89E]

// Above: start states by consonant type, then (action, next) by state and mark type.
[u8; 5] ot_thai_above_start = [0, 1, 0, 0, 3]
[u8; 24] ot_thai_above_machine = [
    0, 3, 0, 0, 1, 3,
    2, 2, 0, 1, 3, 2,
    0, 3, 0, 2, 2, 3,
    0, 3, 0, 3, 0, 3,
]
[u8; 5] ot_thai_below_start = [0, 0, 1, 2, 2]
[u8; 18] ot_thai_below_machine = [
    0, 0, 0, 2, 0, 0,
    0, 1, 4, 2, 0, 1,
    0, 2, 1, 2, 0, 2,
]

fn ot_thai_pua_row(int action, int k):int {
    if action == OT_THAI_SD { return ot_thai_sd[k] as int }
    if action == OT_THAI_SL { return ot_thai_sl[k] as int }
    if action == OT_THAI_SDL { return ot_thai_sdl[k] as int }
    return ot_thai_rd[k] as int
}

fn ot_thai_pua_shape(int u, int action, ptr<ot_font_t> font):int {
    if action == OT_THAI_NOP { return u }
    var rows = 2
    if action == OT_THAI_SD { rows = 8 }
    if action == OT_THAI_SL { rows = 12 }
    if action == OT_THAI_SDL { rows = 5 }
    var r = 0
    for r < rows {
        if ot_thai_pua_row(action, 3 * r) == u {
            var win = ot_thai_pua_row(action, 3 * r + 1)
            if font.nominal(win) >= 0 { return win }
            var mac = ot_thai_pua_row(action, 3 * r + 2)
            if font.nominal(mac) >= 0 { return mac }
            break
        }
        r += 1
    }
    return u
}

fn ot_thai_do_pua_shaping(ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    var above = ot_thai_above_start[OT_THAI_NOT_CONSONANT] as int
    var below = ot_thai_below_start[OT_THAI_NOT_CONSONANT] as int
    var base = 0
    var i = 0
    for i < buffer.len {
        var glyph = buffer.info[i].glyph as int
        var mt = ot_thai_mark_type(glyph)
        if mt == OT_THAI_NOT_MARK {
            var ct = ot_thai_consonant_type(glyph)
            above = ot_thai_above_start[ct] as int
            below = ot_thai_below_start[ct] as int
            base = i
            i += 1
            continue
        }
        var ae = (above * 3 + mt) * 2
        var be = (below * 3 + mt) * 2
        var above_action = ot_thai_above_machine[ae] as int
        var below_action = ot_thai_below_machine[be] as int
        above = ot_thai_above_machine[ae + 1] as int
        below = ot_thai_below_machine[be + 1] as int
        var action = below_action
        if above_action != OT_THAI_NOP { action = above_action }
        var target = i
        if action == OT_THAI_RD { target = base }
        buffer.info[target].glyph = ot_thai_pua_shape(buffer.info[target].glyph as int, action, font) as u32
        i += 1
    }
}

fn ot_thai_is_above_base_mark(int u_in):bool {
    var u = u_in & ~0x0080
    return (u >= 0x0E34 && u <= 0x0E37) || (u >= 0x0E47 && u <= 0x0E4E) || u == 0x0E31 || u == 0x0E3B
}

// Moves the NIKHAHIT just output before the above-base marks before it;
// returns where the moved run starts.
fn ot_thai_move_nikhahit(ptr<ot_buffer_t> buffer, int end):int {
    var nikhahit = end - 2
    buffer.out(nikhahit).set_gc(OT_GC_MN)
    var start = nikhahit
    for start > 0 && ot_thai_is_above_base_mark(buffer.out(start - 1).glyph as int) {
        start -= 1
    }
    if start < nikhahit {
        buffer.merge_out_clusters(start, end)
        var last = *buffer.out(nikhahit)
        var k = nikhahit
        for k > start {
            *buffer.out(k) = *buffer.out(k - 1)
            k -= 1
        }
        *buffer.out(start) = last
    }
    return start
}

fn ot_thai_preprocess_text(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    buffer.clear_output()
    buffer.idx = 0
    for buffer.idx < buffer.len && buffer.successful {
        var u = buffer.info[buffer.idx].glyph as int
        if (u & ~0x0080) != 0x0E33 {
            buffer.next_glyph()
            continue
        }
        buffer.output_glyph(u - 0x0E33 + 0x0E4D)
        // harfrust marks a copy of the output glyph: only the scratch flag sticks.
        buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_CONTINUATIONS as u32)
        buffer.replace_glyph(u - 1)
        if !buffer.successful { break }
        var end = buffer.out_len
        var start = ot_thai_move_nikhahit(buffer, end)
        if start != 0 { buffer.merge_out_clusters(start - 1, end) }
    }
    buffer.sync()
    if plan.script == OT_SCRIPT_THAI && !plan.map.found_script[0] { ot_thai_do_pua_shaping(font, buffer) }
}

// --- Hangul -------------------------------------------------------------------------

const OT_LJMO = 1
const OT_VJMO = 2
const OT_TJMO = 3

fn ot_hangul_collect_features(ptr<ot_planner_t> p):void {
    p.map.add_feature(ot_tg('ljmo'), OT_F_NONE, 1)
    p.map.add_feature(ot_tg('vjmo'), OT_F_NONE, 1)
    p.map.add_feature(ot_tg('tjmo'), OT_F_NONE, 1)
}

fn ot_hangul_override_features(ptr<ot_planner_t> p):void {
    p.map.add_feature(ot_tg('calt'), OT_F_NONE, 1)
}

fn ot_hangul_data_create(ptr<ot_plan_t> plan):void {
    plan.masks[0] = 0
    plan.masks[1] = plan.map.get_1_mask(ot_tg('ljmo'))
    plan.masks[2] = plan.map.get_1_mask(ot_tg('vjmo'))
    plan.masks[3] = plan.map.get_1_mask(ot_tg('tjmo'))
    plan.masks[4] = plan.map.get_1_mask(ot_tg('calt'))
}

fn ot_hangul_is_combining_l(int u):bool { return u >= 0x1100 && u < 0x1100 + 19 }
fn ot_hangul_is_combining_v(int u):bool { return u >= 0x1161 && u < 0x1161 + 21 }
fn ot_hangul_is_combining_t(int u):bool { return u >= 0x11A7 + 1 && u < 0x11A7 + 28 }
fn ot_hangul_is_combined_s(int u):bool { return u >= 0xAC00 && u < 0xAC00 + 11172 }
fn ot_hangul_is_l(int u):bool { return (u >= 0x1100 && u <= 0x115F) || (u >= 0xA960 && u <= 0xA97C) }
fn ot_hangul_is_v(int u):bool { return (u >= 0x1160 && u <= 0x11A7) || (u >= 0xD7B0 && u <= 0xD7C6) }
fn ot_hangul_is_t(int u):bool { return (u >= 0x11A8 && u <= 0x11FF) || (u >= 0xD7CB && u <= 0xD7FB) }
fn ot_hangul_is_tone(int u):bool { return u >= 0x302E && u <= 0x302F }

fn ot_hangul_is_zero_width(ptr<ot_font_t> font, int c):bool {
    var g = font.nominal(c)
    if g < 0 { return false }
    return font.h_advance(g) == 0
}

fn ot_hangul_preprocess_text(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    var i = 0
    for i < buffer.len {
        buffer.info[i].aux = 0
        i += 1
    }
    buffer.clear_output()
    var start = 0
    var end = 0
    buffer.idx = 0
    for buffer.idx < buffer.len && buffer.successful {
        var u = buffer.info[buffer.idx].glyph as int
        if ot_hangul_is_tone(u) {
            if start < end && end == buffer.out_len {
                buffer.next_glyph()
                if !ot_hangul_is_zero_width(font, u) {
                    buffer.merge_out_clusters(start, end + 1)
                    var tone = *buffer.out(end)
                    var k = end
                    for k > start {
                        *buffer.out(k) = *buffer.out(k - 1)
                        k -= 1
                    }
                    *buffer.out(start) = tone
                }
            } else if font.nominal(0x25CC) >= 0 {
                [u32; 2] chars = [0x25CC, u as u32]
                if !ot_hangul_is_zero_width(font, u) {
                    chars[0] = u as u32
                    chars[1] = 0x25CC
                }
                buffer.replace_glyphs(1, 2, &chars[0])
                if !buffer.successful { break }
                var dotted = buffer.out_len - 1
                if chars[0] == 0x25CC { dotted = buffer.out_len - 2 }
                buffer.out(dotted).init_unicode_props(&buffer.scratch_flags)
            } else {
                buffer.next_glyph()
            }
            start = buffer.out_len
            end = buffer.out_len
            continue
        }
        start = buffer.out_len
        if ot_hangul_is_l(u) && buffer.idx + 1 < buffer.len {
            var l = u
            var v = buffer.info[buffer.idx + 1].glyph as int
            if ot_hangul_is_v(v) {
                var t = 0
                var tindex = 0
                if buffer.idx + 2 < buffer.len {
                    t = buffer.info[buffer.idx + 2].glyph as int
                    if ot_hangul_is_t(t) { tindex = t - 0x11A7 } else { t = 0 }
                }
                if ot_hangul_is_combining_l(l) && ot_hangul_is_combining_v(v) && (t == 0 || ot_hangul_is_combining_t(t)) {
                    var s = 0xAC00 + (l - 0x1100) * 588 + (v - 0x1161) * 28 + tindex
                    if font.nominal(s) >= 0 {
                        var n = 2
                        if t != 0 { n = 3 }
                        [u32; 1] one = [s as u32]
                        buffer.replace_glyphs(n, 1, &one[0])
                        end = start + 1
                        continue
                    }
                }
                buffer.info[buffer.idx].aux = OT_LJMO as u8
                buffer.next_glyph()
                buffer.info[buffer.idx].aux = OT_VJMO as u8
                buffer.next_glyph()
                if t != 0 {
                    buffer.info[buffer.idx].aux = OT_TJMO as u8
                    buffer.next_glyph()
                    end = start + 3
                } else {
                    end = start + 2
                }
                buffer.merge_out_clusters(start, end)
                continue
            }
        } else if ot_hangul_is_combined_s(u) {
            var s = u
            var has_glyph = font.nominal(s) >= 0
            var lindex = (s - 0xAC00) / 588
            var nindex = (s - 0xAC00) % 588
            var vindex = nindex / 28
            var tindex = nindex % 28
            if tindex == 0 && buffer.idx + 1 < buffer.len && ot_hangul_is_combining_t(buffer.info[buffer.idx + 1].glyph as int) {
                var new_s = s + (buffer.info[buffer.idx + 1].glyph as int) - 0x11A7
                if font.nominal(new_s) >= 0 {
                    [u32; 1] one = [new_s as u32]
                    buffer.replace_glyphs(2, 1, &one[0])
                    end = start + 1
                    continue
                }
            }
            if !has_glyph || (tindex == 0 && buffer.idx + 1 < buffer.len && ot_hangul_is_t(buffer.info[buffer.idx + 1].glyph as int)) {
                [u32; 3] decomposed = [(0x1100 + lindex) as u32, (0x1161 + vindex) as u32, (0x11A7 + tindex) as u32]
                if font.nominal(decomposed[0] as int) >= 0 && font.nominal(decomposed[1] as int) >= 0 && (tindex == 0 || font.nominal(decomposed[2] as int) >= 0) {
                    var s_len = 2
                    if tindex != 0 { s_len = 3 }
                    buffer.replace_glyphs(1, s_len, &decomposed[0])
                    if has_glyph && tindex == 0 {
                        buffer.next_glyph()
                        s_len += 1
                    }
                    end = start + s_len
                    var k = start
                    for k < end && k - start < 3 {
                        buffer.out(k).aux = (k - start + 1) as u8
                        k += 1
                    }
                    buffer.merge_out_clusters(start, end)
                    continue
                }
            }
            if has_glyph {
                end = start + 1
                buffer.next_glyph()
                continue
            }
        } else if u == 0x25CC {
            end = start + 1
        }
        buffer.next_glyph()
    }
    buffer.sync()
}

fn ot_hangul_setup_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    var calt = plan.masks[4]
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        var f = info.aux as int
        if f <= 3 { info.mask = info.mask | plan.masks[f] }
        var u = info.glyph as int
        if ot_hangul_is_l(u) || ot_hangul_is_v(u) || ot_hangul_is_t(u) { info.mask = info.mask & ~calt }
        i += 1
    }
}
