mod render

// The Indic shaper and the helpers the syllabic shapers share: harfrust
// 0.16.2 src/ot/shaper/indic.rs, syllabic.rs and vowel_constraints.rs. The
// category lives in ot_info_t.cat, the position in ot_info_t.aux.

const OT_IC_X = 0
const OT_IC_C = 1
const OT_IC_V = 2
const OT_IC_N = 3
const OT_IC_H = 4
const OT_IC_ZWNJ = 5
const OT_IC_ZWJ = 6
const OT_IC_M = 7
const OT_IC_SM = 8
const OT_IC_A = 9
const OT_IC_PLACEHOLDER = 10
const OT_IC_DOTTEDCIRCLE = 11
const OT_IC_RS = 12
const OT_IC_MPST = 13
const OT_IC_REPHA = 14
const OT_IC_RA = 15
const OT_IC_CM = 16
const OT_IC_SYMBOL = 17
const OT_IC_CS = 18
const OT_IC_VABV = 20
const OT_IC_VBLW = 21
const OT_IC_VPRE = 22
const OT_IC_VPST = 23
const OT_IC_AS = 32
const OT_IC_MR = 36
const OT_IC_VS = 40

const OT_IP_START = 0
const OT_IP_RA_TO_BECOME_REPH = 1
const OT_IP_PRE_M = 2
const OT_IP_PRE_C = 3
const OT_IP_BASE_C = 4
const OT_IP_AFTER_MAIN = 5
const OT_IP_ABOVE_C = 6
const OT_IP_BEFORE_SUB = 7
const OT_IP_BELOW_C = 8
const OT_IP_AFTER_SUB = 9
const OT_IP_BEFORE_POST = 10
const OT_IP_POST_C = 11
const OT_IP_AFTER_POST = 12
const OT_IP_SMVD = 13
const OT_IP_END = 14

const OT_IF_NUKT = 0
const OT_IF_AKHN = 1
const OT_IF_RPHF = 2
const OT_IF_RKRF = 3
const OT_IF_PREF = 4
const OT_IF_BLWF = 5
const OT_IF_ABVF = 6
const OT_IF_HALF = 7
const OT_IF_PSTF = 8
const OT_IF_VATU = 9
const OT_IF_CJCT = 10
const OT_IF_INIT = 11

// C, CS, Ra, CM, V, PLACEHOLDER, DOTTEDCIRCLE.
const OT_CONSONANT_FLAGS = 0x58C06
const OT_JOINER_FLAGS = 0x60

const OT_REPH_IMPLICIT = 0
const OT_REPH_EXPLICIT = 1
const OT_REPH_LOG_REPHA = 2

// Configs: script, has old spec, virama, reph position, reph mode, blwf post-only.
[u32; 66] ot_indic_configs = [
    0, 0, 0, 10, 0, 0,
    0x44657661, 1, 0x094D, 10, 0, 0,
    0x42656E67, 1, 0x09CD, 9, 0, 0,
    0x47757275, 1, 0x0A4D, 7, 0, 0,
    0x47756A72, 1, 0x0ACD, 10, 0, 0,
    0x4F727961, 1, 0x0B4D, 5, 0, 0,
    0x54616D6C, 1, 0x0BCD, 12, 0, 0,
    0x54656C75, 1, 0x0C4D, 12, 1, 1,
    0x4B6E6461, 1, 0x0CCD, 12, 0, 1,
    0x4D6C796D, 1, 0x0D4D, 5, 2, 0,
    0x53696E68, 0, 0x0DCA, 12, 1, 0,
]

fn ot_indic_feature_tag(int i):u32 {
    if i == 0 { return ot_tg('nukt') }
    if i == 1 { return ot_tg('akhn') }
    if i == 2 { return ot_tg('rphf') }
    if i == 3 { return ot_tg('rkrf') }
    if i == 4 { return ot_tg('pref') }
    if i == 5 { return ot_tg('blwf') }
    if i == 6 { return ot_tg('abvf') }
    if i == 7 { return ot_tg('half') }
    if i == 8 { return ot_tg('pstf') }
    if i == 9 { return ot_tg('vatu') }
    if i == 10 { return ot_tg('cjct') }
    if i == 11 { return ot_tg('init') }
    if i == 12 { return ot_tg('pres') }
    if i == 13 { return ot_tg('abvs') }
    if i == 14 { return ot_tg('blws') }
    if i == 15 { return ot_tg('psts') }
    return ot_tg('haln')
}

fn ot_indic_feature_global(int i):bool {
    return !(i == OT_IF_RPHF || i == OT_IF_PREF || i == OT_IF_BLWF || i == OT_IF_ABVF || i == OT_IF_HALF || i == OT_IF_PSTF || i == OT_IF_INIT)
}

fn ot_indic_feature_flags(int i):int {
    if ot_indic_feature_global(i) { return OT_F_GLOBAL_MANUAL_JOINERS | OT_F_PER_SYLLABLE }
    return OT_F_MANUAL_JOINERS | OT_F_PER_SYLLABLE
}

fn ot_flag(int x):int {
    if x < 0 || x >= 32 { return 0 }
    return 1 << x
}

fn ot_info_t.ic_is_one_of(*self, int flags):bool {
    if self.ligated() { return false }
    return (ot_flag(self.cat as int) & flags) != 0
}

fn ot_info_t.ic_is_joiner(*self):bool { return self.ic_is_one_of(OT_JOINER_FLAGS) }
fn ot_info_t.ic_is_consonant(*self):bool { return self.ic_is_one_of(OT_CONSONANT_FLAGS) }
fn ot_info_t.ic_is_halant(*self):bool { return self.ic_is_one_of(ot_flag(OT_IC_H)) }

// --- buffer helpers ---------------------------------------------------------------

// Rotates info[start..end) left by one.
fn ot_rotate_left(ptr<ot_buffer_t> buffer, int start, int end):void {
    if end - start < 2 { return }
    var first = buffer.info[start]
    var k = start
    for k + 1 < end {
        buffer.info[k] = buffer.info[k + 1]
        k += 1
    }
    buffer.info[end - 1] = first
}

// Rotates info[start..end) right by one.
fn ot_rotate_right(ptr<ot_buffer_t> buffer, int start, int end):void {
    if end - start < 2 { return }
    var last = buffer.info[end - 1]
    var k = end - 1
    for k > start {
        buffer.info[k] = buffer.info[k - 1]
        k -= 1
    }
    buffer.info[start] = last
}

// --- syllabic ---------------------------------------------------------------------

fn ot_record_syllable_cut(ptr<ot_buffer_t> buffer, int start_in, int end_in):void {
    if end_in - start_in < OT_MAX_SYLLABLE_LENGTH { return }
    var start = start_in
    var end = end_in
    var syllable = buffer.info[start].syllable as int
    if end == buffer.len || (buffer.info[end].syllable as int) != syllable { return }
    var syllable_end = end
    for syllable_end < buffer.len && (buffer.info[syllable_end].syllable as int) == syllable {
        syllable_end += 1
    }
    var prev_serial = 0
    if start != 0 { prev_serial = (buffer.info[start - 1].syllable as int) >> 4 }
    var last_serial = syllable >> 4
    buffer.merge_clusters(start, syllable_end)
    [int; 2] serials = [0, 0]
    var serial = 1
    var s = 0
    for s < 2 {
        for serial == prev_serial || serial == last_serial {
            serial += 1
        }
        serials[s] = serial
        serial += 1
        s += 1
    }
    var j = 0
    for syllable_end - start > OT_MAX_SYLLABLE_LENGTH {
        end = start + OT_MAX_SYLLABLE_LENGTH
        var value = (serials[j] << 4) | (syllable & 0x0F)
        var k = start
        for k < end {
            buffer.info[k].syllable = value as u8
            k += 1
        }
        start = end
        j = j ^ 1
    }
}

// Inserts a dotted circle into each broken syllable. ra_category < 0 skips
// the Ra + halant check; repha_category < 0 the repha one.
fn ot_insert_dotted_circles(ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int broken_type, int dc_category, int repha_category, int dc_position, int ra_category, int halant_category):bool {
    if (buffer.scratch_flags & (OT_SCRATCH_BROKEN_SYLLABLE as u32)) == 0 { return false }
    var dc_glyph = font.nominal(0x25CC)
    if dc_glyph < 0 { return false }
    var dotted = ot_info_t{glyph: dc_glyph as u32, cat: dc_category as u8}
    if dc_position >= 0 { dotted.aux = dc_position as u8 }
    buffer.clear_output()
    buffer.idx = 0
    var last_syllable = 0
    for buffer.idx < buffer.len && buffer.successful {
        var syllable = buffer.info[buffer.idx].syllable as int
        if last_syllable != syllable && (syllable & 0x0F) == broken_type {
            last_syllable = syllable
            var ginfo = dotted
            ginfo.cluster = buffer.info[buffer.idx].cluster
            ginfo.mask = buffer.info[buffer.idx].mask
            ginfo.syllable = syllable as u8
            if repha_category >= 0 {
                for buffer.idx < buffer.len && buffer.successful && last_syllable == (buffer.info[buffer.idx].syllable as int) && (buffer.info[buffer.idx].cat as int) == repha_category {
                    buffer.next_glyph()
                }
            }
            if ra_category >= 0 {
                if buffer.idx + 1 < buffer.len && buffer.successful && (buffer.info[buffer.idx].cat as int) == ra_category && last_syllable == (buffer.info[buffer.idx + 1].syllable as int) && (buffer.info[buffer.idx + 1].cat as int) == halant_category {
                    buffer.next_glyph()
                    buffer.next_glyph()
                }
            }
            buffer.output_info(ginfo)
        } else {
            buffer.next_glyph()
        }
    }
    buffer.sync()
    return true
}

// Marks syllables and cuts the overlong ones (the setup_syllables pauses).
fn ot_cut_syllables(ptr<ot_buffer_t> buffer):void {
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        ot_record_syllable_cut(buffer, start, end)
        start = end
        end = buffer.next_syllable(start)
    }
}

// --- vowel constraints ------------------------------------------------------------

fn ot_vc_cur_glyph(ptr<ot_buffer_t> buffer, int i):int {
    var pos = buffer.idx
    var k = 0
    for k < i {
        if pos >= buffer.len { return 0 }
        pos += 1
        for pos < buffer.len && buffer.info[pos].is_default_ignorable() {
            pos += 1
        }
        k += 1
    }
    if pos < buffer.len { return buffer.info[pos].glyph as int }
    return 0
}

fn ot_vc_next(ptr<ot_buffer_t> buffer):void {
    if !buffer.successful { return }
    buffer.next_glyph()
    for buffer.successful && buffer.idx < buffer.len && buffer.info[buffer.idx].is_default_ignorable() {
        buffer.next_glyph()
    }
}

fn ot_vc_output_dotted_circle(ptr<ot_buffer_t> buffer):void {
    buffer.output_glyph(0x25CC)
    if !buffer.successful { return }
    var info = buffer.out(buffer.out_len - 1)
    info.init_unicode_props(&buffer.scratch_flags)
    info.clear_continuation()
}

fn ot_vowel_constraints(ptr<ot_buffer_t> buffer):void {
    var script = buffer.script
    var known = script == OT_SCRIPT_DEVANAGARI || script == OT_SCRIPT_TAMIL
    var k = 0
    for k < OT_VOWEL_PAIR_COUNT && !known {
        if ot_vowel_pairs[3 * k] == script { known = true }
        k += 1
    }
    buffer.clear_output()
    if known {
        buffer.idx = 0
        for buffer.idx + 1 < buffer.len {
            var matched = false
            var g0 = ot_vc_cur_glyph(buffer, 0)
            if script == OT_SCRIPT_TAMIL {
                if g0 == 0x0B85 && ot_vc_cur_glyph(buffer, 1) == 0x0BC2 {
                    ot_vc_next(buffer)
                    ot_vc_output_dotted_circle(buffer)
                }
            } else if script == OT_SCRIPT_DEVANAGARI && g0 == 0x0930 {
                if ot_vc_cur_glyph(buffer, 1) == 0x094D && buffer.idx + 2 < buffer.len && ot_vc_cur_glyph(buffer, 2) == 0x0907 {
                    ot_vc_next(buffer)
                    ot_vc_next(buffer)
                    ot_vc_output_dotted_circle(buffer)
                }
            } else {
                var g1 = ot_vc_cur_glyph(buffer, 1)
                k = 0
                for k < OT_VOWEL_PAIR_COUNT {
                    if ot_vowel_pairs[3 * k] == script && (ot_vowel_pairs[3 * k + 1] as int) == g0 && (ot_vowel_pairs[3 * k + 2] as int) == g1 {
                        matched = true
                        break
                    }
                    k += 1
                }
            }
            ot_vc_next(buffer)
            if matched {
                ot_vc_output_dotted_circle(buffer)
                ot_vc_next(buffer)
            }
        }
    }
    buffer.sync()
}

// --- the Indic plan --------------------------------------------------------------

fn ot_indic_collect_features(ptr<ot_planner_t> p):void {
    var mp = &p.map
    mp.add_gsub_pause(OT_PAUSE_INDIC_SETUP_SYLLABLES)
    mp.enable_feature(ot_tg('locl'), OT_F_PER_SYLLABLE, 1)
    mp.enable_feature(ot_tg('ccmp'), OT_F_PER_SYLLABLE, 1)
    mp.add_gsub_pause(OT_PAUSE_INDIC_INITIAL_REORDERING)
    var i = 0
    for i < 11 {
        mp.add_feature(ot_indic_feature_tag(i), ot_indic_feature_flags(i), 1)
        mp.add_gsub_pause(OT_PAUSE_NONE)
        i += 1
    }
    mp.add_gsub_pause(OT_PAUSE_INDIC_FINAL_REORDERING)
    for i < 17 {
        mp.add_feature(ot_indic_feature_tag(i), ot_indic_feature_flags(i), 1)
        i += 1
    }
}

fn ot_indic_override_features(ptr<ot_planner_t> p):void {
    p.map.disable_feature(ot_tg('liga'))
    p.map.add_gsub_pause(OT_PAUSE_CLEAR_SYLLABLES)
}

fn ot_indic_cfg(ptr<ot_plan_t> plan, int field):int { return ot_indic_configs[plan.indic_config * 6 + field] as int }

fn ot_indic_data_create(ptr<ot_plan_t> plan, font_sfnt_t face):void {
    plan.indic_config = 0
    var c = 1
    for c < 11 {
        if ot_indic_configs[c * 6] == plan.script {
            plan.indic_config = c
            break
        }
        c += 1
    }
    var chosen = plan.map.chosen_script[0]
    plan.is_old_spec = ot_indic_cfg(plan, 1) != 0 && (chosen & 0xFF) != 0x32
    plan.zero_context = !plan.is_old_spec && plan.script != OT_SCRIPT_MALAYALAM
    var i = 0
    for i < 17 {
        if ot_indic_feature_global(i) { plan.masks[i] = 0 } else { plan.masks[i] = plan.map.get_1_mask(ot_indic_feature_tag(i)) }
        i += 1
    }
    [u32; 5] tags = [ot_tg('rphf'), ot_tg('pref'), ot_tg('blwf'), ot_tg('pstf'), ot_tg('vatu')]
    i = 0
    for i < 5 {
        var r = ot_would_range(&plan.map, tags[i])
        plan.would[2 * i] = r.start
        plan.would[2 * i + 1] = r.end
        i += 1
    }
}

// which: 0 rphf, 1 pref, 2 blwf, 3 pstf, 4 vatu.
fn ot_indic_would(ptr<ot_plan_t> plan, ptr<ot_font_t> font, int which, int n, int g0, int g1, int g2):bool {
    var r = ot_would_t{start: plan.would[2 * which], end: plan.would[2 * which + 1]}
    return ot_would_substitute(font.face, &plan.map, r, plan.zero_context, n, g0, g1, g2)
}

fn ot_indic_preprocess_text(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    ot_vowel_constraints(buffer)
}

fn ot_indic_decompose(ptr<ot_plan_t> plan, int ab):(int, int) {
    if ab == 0x0931 || ab == 0x09DC || ab == 0x09DD || ab == 0x0B94 { return (0, 0) }
    return ot_decompose(ab)
}

fn ot_indic_compose(int a, int b):int {
    if ot_gc_is_mark(ot_gc(a)) { return 0 }
    if a == 0x09AF && b == 0x09BC { return 0x09DF }
    return ot_compose(a, b)
}

fn ot_indic_setup_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    var i = 0
    for i < buffer.len {
        var v = ot_indic_categories(buffer.info[i].glyph as int)
        buffer.info[i].cat = (v & 0xFF) as u8
        buffer.info[i].aux = (v >> 8) as u8
        i += 1
    }
}

fn ot_indic_setup_syllables(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    ot_indic_find_syllables(buffer)
    ot_cut_syllables(buffer)
    return false
}

fn ot_indic_consonant_position(ptr<ot_plan_t> plan, ptr<ot_font_t> font, int consonant, int virama):int {
    if ot_indic_would(plan, font, 2, 2, virama, consonant, 0) || ot_indic_would(plan, font, 2, 2, consonant, virama, 0) || ot_indic_would(plan, font, 4, 2, virama, consonant, 0) || ot_indic_would(plan, font, 4, 2, consonant, virama, 0) {
        return OT_IP_BELOW_C
    }
    if ot_indic_would(plan, font, 3, 2, virama, consonant, 0) || ot_indic_would(plan, font, 3, 2, consonant, virama, 0) { return OT_IP_POST_C }
    if ot_indic_would(plan, font, 1, 2, virama, consonant, 0) || ot_indic_would(plan, font, 1, 2, consonant, virama, 0) { return OT_IP_POST_C }
    return OT_IP_BASE_C
}

fn ot_indic_initial_reordering(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var ret = false
    var virama = ot_indic_cfg(plan, 2)
    if virama != 0 {
        var virama_glyph = font.nominal(virama)
        if virama_glyph >= 0 {
            var i = 0
            for i < buffer.len {
                if (buffer.info[i].aux as int) == OT_IP_BASE_C {
                    buffer.info[i].aux = ot_indic_consonant_position(plan, font, buffer.info[i].glyph as int, virama_glyph) as u8
                }
                i += 1
            }
        }
    }
    if ot_insert_dotted_circles(font, buffer, 4, OT_IC_DOTTEDCIRCLE, OT_IC_REPHA, OT_IP_END, OT_IC_RA, OT_IC_H) { ret = true }
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        ot_record_syllable_cut(buffer, start, end)
        var kind = (buffer.info[start].syllable as int) & 0x0F
        // Consonant, vowel, standalone and broken syllables reorder; symbol and non-Indic don't.
        if kind == 0 || kind == 1 || kind == 2 || kind == 4 { ot_indic_reorder_consonant_syllable(plan, font, buffer, start, end) }
        start = end
        end = buffer.next_syllable(start)
    }
    return ret
}

fn ot_indic_reorder_consonant_syllable(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int start, int end):void {
    var reph_mode = ot_indic_cfg(plan, 4)
    if buffer.script == OT_SCRIPT_KANNADA && start + 3 <= end && buffer.info[start].ic_is_one_of(ot_flag(OT_IC_RA)) && buffer.info[start + 1].ic_is_one_of(ot_flag(OT_IC_H)) && buffer.info[start + 2].ic_is_one_of(ot_flag(OT_IC_ZWJ)) {
        buffer.merge_clusters(start + 1, start + 3)
        var t = buffer.info[start + 1]
        buffer.info[start + 1] = buffer.info[start + 2]
        buffer.info[start + 2] = t
    }
    var base = end
    var has_reph = false
    var limit = start
    if plan.masks[OT_IF_RPHF] != 0 && start + 3 <= end && ((reph_mode == OT_REPH_IMPLICIT && !buffer.info[start + 2].ic_is_joiner()) || (reph_mode == OT_REPH_EXPLICIT && (buffer.info[start + 2].cat as int) == OT_IC_ZWJ)) {
        var g0 = buffer.info[start].glyph as int
        var g1 = buffer.info[start + 1].glyph as int
        var g2 = 0
        if reph_mode == OT_REPH_EXPLICIT { g2 = buffer.info[start + 2].glyph as int }
        var forms_reph = ot_indic_would(plan, font, 0, 2, g0, g1, 0) || (reph_mode == OT_REPH_EXPLICIT && ot_indic_would(plan, font, 0, 3, g0, g1, g2))
        if forms_reph {
            limit += 2
            for limit < end && buffer.info[limit].ic_is_joiner() {
                limit += 1
            }
            base = start
            has_reph = true
        }
    } else if reph_mode == OT_REPH_LOG_REPHA && (buffer.info[start].cat as int) == OT_IC_REPHA {
        limit += 1
        for limit < end && buffer.info[limit].ic_is_joiner() {
            limit += 1
        }
        base = start
        has_reph = true
    }
    var i = end
    var seen_below = false
    for true {
        i -= 1
        var info = &buffer.info[i]
        if info.ic_is_consonant() {
            var pos = info.aux as int
            if pos != OT_IP_BELOW_C && (pos != OT_IP_POST_C || seen_below) {
                base = i
                break
            }
            if pos == OT_IP_BELOW_C { seen_below = true }
            base = i
        } else {
            if start < i && (info.cat as int) == OT_IC_ZWJ && (buffer.info[i - 1].cat as int) == OT_IC_H { break }
        }
        if i <= limit { break }
    }
    if has_reph && base == start && limit - base <= 2 { has_reph = false }

    i = start
    for i < base {
        if (buffer.info[i].aux as int) > OT_IP_PRE_C { buffer.info[i].aux = OT_IP_PRE_C as u8 }
        i += 1
    }
    if base < end { buffer.info[base].aux = OT_IP_BASE_C as u8 }
    if has_reph { buffer.info[start].aux = OT_IP_RA_TO_BECOME_REPH as u8 }

    if plan.is_old_spec {
        var disallow_double_halants = buffer.script == OT_SCRIPT_KANNADA
        i = base + 1
        for i < end {
            if (buffer.info[i].cat as int) == OT_IC_H {
                var j = end - 1
                for j > i {
                    var info = &buffer.info[j]
                    if info.ic_is_consonant() || (disallow_double_halants && (info.cat as int) == OT_IC_H) { break }
                    j -= 1
                }
                if (buffer.info[j].cat as int) != OT_IC_H && j > i { ot_rotate_left(buffer, i, j + 1) }
                break
            }
            i += 1
        }
    }

    // Attach misc marks to the previous character.
    var last_pos = OT_IP_START
    i = start
    for i < end {
        var info = buffer.info[i]
        var cat = info.cat as int
        var ok = (ot_flag(cat) & (ot_flag(OT_IC_ZWJ) | ot_flag(OT_IC_ZWNJ) | ot_flag(OT_IC_N) | ot_flag(OT_IC_RS) | ot_flag(OT_IC_CM) | ot_flag(OT_IC_H))) != 0
        if ok {
            var pos = last_pos
            if cat == OT_IC_H && pos == OT_IP_PRE_M {
                var j = i
                for j > start {
                    var prev_pos = buffer.info[j - 1].aux as int
                    if prev_pos != OT_IP_PRE_M {
                        pos = prev_pos
                        break
                    }
                    j -= 1
                }
            }
            buffer.info[i].aux = pos as u8
        } else if (info.aux as int) != OT_IP_SMVD {
            if cat == OT_IC_MPST && i > start && (buffer.info[i - 1].cat as int) == OT_IC_SM { buffer.info[i - 1].aux = info.aux }
            last_pos = info.aux as int
        }
        i += 1
    }
    var last = base
    i = base + 1
    for i < end {
        var info = buffer.info[i]
        if info.ic_is_consonant() {
            var k = last + 1
            for k < i {
                if (buffer.info[k].aux as int) < OT_IP_SMVD { buffer.info[k].aux = info.aux }
                k += 1
            }
            last = i
        } else if (ot_flag(info.cat as int) & (ot_flag(OT_IC_M) | ot_flag(OT_IC_MPST))) != 0 {
            last = i
        }
        i += 1
    }

    // Sort by position, remembering where each glyph came from.
    var syllable = buffer.info[start].syllable
    i = start
    for i < end {
        buffer.info[i].syllable = (i - start) as u8
        i += 1
    }
    i = start + 1
    for i < end {
        var item = buffer.info[i]
        var j = i
        for j > start && (buffer.info[j - 1].aux as int) > (item.aux as int) {
            buffer.info[j] = buffer.info[j - 1]
            j -= 1
        }
        buffer.info[j] = item
        i += 1
    }
    var first_left_matra = end
    var last_left_matra = end
    base = end
    i = start
    for i < end {
        var pos = buffer.info[i].aux as int
        if pos == OT_IP_BASE_C {
            base = i
            break
        } else if pos == OT_IP_PRE_M {
            if first_left_matra == end { first_left_matra = i }
            last_left_matra = i
        }
        i += 1
    }
    if first_left_matra < last_left_matra {
        buffer.reverse_range(first_left_matra, last_left_matra + 1)
        i = first_left_matra
        var j = i
        for j <= last_left_matra {
            if (ot_flag(buffer.info[j].cat as int) & (ot_flag(OT_IC_M) | ot_flag(OT_IC_MPST))) != 0 {
                buffer.reverse_range(i, j + 1)
                i = j + 1
            }
            j += 1
        }
    }
    if plan.is_old_spec || end - start > 127 {
        buffer.merge_clusters(base, end)
    } else {
        i = base
        for i < end {
            var order = buffer.info[i].syllable as int
            if order != 255 {
                var min = i
                var max = i
                var j = start + order
                for j != i {
                    if j < min { min = j }
                    if j > max { max = j }
                    var next = start + (buffer.info[j].syllable as int)
                    buffer.info[j].syllable = 255
                    j = next
                }
                var lo = min
                if base > lo { lo = base }
                buffer.merge_clusters(lo, max + 1)
            }
            i += 1
        }
    }
    i = start
    for i < end {
        buffer.info[i].syllable = syllable
        i += 1
    }

    // Masks.
    i = start
    for i < end {
        if (buffer.info[i].aux as int) != OT_IP_RA_TO_BECOME_REPH { break }
        buffer.info[i].mask = buffer.info[i].mask | plan.masks[OT_IF_RPHF]
        i += 1
    }
    var mask = plan.masks[OT_IF_HALF]
    if !plan.is_old_spec && ot_indic_cfg(plan, 5) == 0 { mask = mask | plan.masks[OT_IF_BLWF] }
    i = start
    for i < base {
        buffer.info[i].mask = buffer.info[i].mask | mask
        i += 1
    }
    mask = plan.masks[OT_IF_BLWF] | plan.masks[OT_IF_ABVF] | plan.masks[OT_IF_PSTF]
    i = base + 1
    for i < end {
        buffer.info[i].mask = buffer.info[i].mask | mask
        i += 1
    }
    if plan.is_old_spec && buffer.script == OT_SCRIPT_DEVANAGARI && base >= 1 {
        i = start
        for i + 1 < base {
            if (buffer.info[i].cat as int) == OT_IC_RA && (buffer.info[i + 1].cat as int) == OT_IC_H && (i + 2 == base || (buffer.info[i + 2].cat as int) != OT_IC_ZWJ) {
                buffer.info[i].mask = buffer.info[i].mask | plan.masks[OT_IF_BLWF]
                buffer.info[i + 1].mask = buffer.info[i + 1].mask | plan.masks[OT_IF_BLWF]
            }
            i += 1
        }
    }
    if plan.masks[OT_IF_PREF] != 0 && base + 2 < end {
        i = base + 1
        for i < end - 1 {
            if ot_indic_would(plan, font, 1, 2, buffer.info[i].glyph as int, buffer.info[i + 1].glyph as int, 0) {
                buffer.info[i].mask = buffer.info[i].mask | plan.masks[OT_IF_PREF]
                buffer.info[i + 1].mask = buffer.info[i + 1].mask | plan.masks[OT_IF_PREF]
                break
            }
            i += 1
        }
    }
    i = start + 1
    for i < end {
        if buffer.info[i].ic_is_joiner() {
            var non_joiner = (buffer.info[i].cat as int) == OT_IC_ZWNJ
            var j = i
            for true {
                j -= 1
                if non_joiner { buffer.info[j].mask = buffer.info[j].mask & ~plan.masks[OT_IF_HALF] }
                if j <= start || buffer.info[j].ic_is_consonant() { break }
            }
        }
        i += 1
    }
}

fn ot_indic_final_reordering(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    if buffer.len == 0 { return false }
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        ot_indic_final_reordering_syllable(plan, font, buffer, start, end)
        start = end
        end = buffer.next_syllable(start)
    }
    return false
}

fn ot_indic_final_reordering_syllable(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int start, int end):void {
    var virama = ot_indic_cfg(plan, 2)
    if virama != 0 {
        var virama_glyph = font.nominal(virama)
        if virama_glyph >= 0 {
            var k = start
            for k < end {
                var info = &buffer.info[k]
                if (info.glyph as int) == virama_glyph && info.ligated() && info.multiplied() {
                    info.cat = OT_IC_H as u8
                    info.clear_ligated_and_multiplied()
                }
                k += 1
            }
        }
    }
    var pref_mask = plan.masks[OT_IF_PREF]
    var try_pref = pref_mask != 0
    var base = start
    for base < end {
        if (buffer.info[base].aux as int) >= OT_IP_BASE_C {
            if try_pref && base + 1 < end {
                var i = base + 1
                for i < end {
                    var info = &buffer.info[i]
                    if (info.mask & pref_mask) != 0 {
                        if !(info.substituted() && info.ligated_and_didnt_multiply()) {
                            base = i
                            for base < end && buffer.info[base].ic_is_halant() {
                                base += 1
                            }
                            if base < end { buffer.info[base].aux = OT_IP_BASE_C as u8 }
                            try_pref = false
                        }
                        break
                    }
                    i += 1
                }
                if base == end { break }
            }
            if buffer.script == OT_SCRIPT_MALAYALAM {
                var i = base + 1
                for i < end {
                    for i < end && buffer.info[i].ic_is_joiner() {
                        i += 1
                    }
                    if i == end || !buffer.info[i].ic_is_halant() { break }
                    i += 1
                    for i < end && buffer.info[i].ic_is_joiner() {
                        i += 1
                    }
                    if i < end {
                        var info = &buffer.info[i]
                        if info.ic_is_consonant() && (info.aux as int) == OT_IP_BELOW_C {
                            base = i
                            info.aux = OT_IP_BASE_C as u8
                        }
                    }
                    i += 1
                }
            }
            if start < base && (buffer.info[base].aux as int) > OT_IP_BASE_C { base -= 1 }
            break
        }
        base += 1
    }
    if base == end && start < base && buffer.info[base - 1].ic_is_one_of(ot_flag(OT_IC_ZWJ)) { base -= 1 }
    if base < end {
        for start < base && buffer.info[base].ic_is_one_of(ot_flag(OT_IC_N) | ot_flag(OT_IC_H)) {
            base -= 1
        }
    }

    // Reorder pre-base matras.
    if start + 1 < end && start < base {
        var new_pos = base - 1
        if base == end { new_pos = base - 2 }
        if buffer.script != OT_SCRIPT_MALAYALAM && buffer.script != OT_SCRIPT_TAMIL {
            for true {
                for new_pos > start && !buffer.info[new_pos].ic_is_one_of(ot_flag(OT_IC_M) | ot_flag(OT_IC_MPST) | ot_flag(OT_IC_H)) {
                    new_pos -= 1
                }
                var info = &buffer.info[new_pos]
                if info.ic_is_halant() && (info.aux as int) != OT_IP_PRE_M {
                    if new_pos + 1 < end {
                        if (buffer.info[new_pos + 1].cat as int) == OT_IC_ZWJ {
                            if new_pos > start {
                                new_pos -= 1
                                continue
                            }
                        }
                    }
                } else {
                    new_pos = start
                }
                break
            }
        }
        if start < new_pos && (buffer.info[new_pos].aux as int) != OT_IP_PRE_M {
            var i = new_pos
            for i > start {
                if (buffer.info[i - 1].aux as int) == OT_IP_PRE_M {
                    var old_pos = i - 1
                    if old_pos < base && base <= new_pos { base -= 1 }
                    ot_rotate_left(buffer, old_pos, new_pos + 1)
                    var hi = base + 1
                    if hi > end { hi = end }
                    buffer.merge_clusters(new_pos, hi)
                    new_pos -= 1
                }
                i -= 1
            }
        } else {
            var i = start
            for i < base {
                if (buffer.info[i].aux as int) == OT_IP_PRE_M {
                    var hi = base + 1
                    if hi > end { hi = end }
                    buffer.merge_clusters(i, hi)
                    break
                }
                i += 1
            }
        }
    }

    // Reorder reph.
    var first = &buffer.info[start]
    if start + 1 < end && (first.aux as int) == OT_IP_RA_TO_BECOME_REPH && (((first.cat as int) == OT_IC_REPHA) != first.ligated_and_didnt_multiply()) {
        var reph_pos = ot_indic_cfg(plan, 3)
        var new_reph_pos = 0
        var found = false
        if reph_pos != OT_IP_AFTER_POST {
            new_reph_pos = start + 1
            for new_reph_pos < base && !buffer.info[new_reph_pos].ic_is_halant() {
                new_reph_pos += 1
            }
            if new_reph_pos < base && buffer.info[new_reph_pos].ic_is_halant() {
                if new_reph_pos + 1 < base && buffer.info[new_reph_pos + 1].ic_is_joiner() { new_reph_pos += 1 }
                found = true
            }
            if !found && reph_pos == OT_IP_AFTER_MAIN {
                new_reph_pos = base
                for new_reph_pos + 1 < end && (buffer.info[new_reph_pos + 1].aux as int) <= OT_IP_AFTER_MAIN {
                    new_reph_pos += 1
                }
                if new_reph_pos < end { found = true }
            }
            if !found && reph_pos == OT_IP_AFTER_SUB {
                new_reph_pos = base
                var stop = ot_flag(OT_IP_POST_C) | ot_flag(OT_IP_AFTER_POST) | ot_flag(OT_IP_SMVD)
                for new_reph_pos + 1 < end && (ot_flag(buffer.info[new_reph_pos + 1].aux as int) & stop) == 0 {
                    new_reph_pos += 1
                }
                if new_reph_pos < end { found = true }
            }
        }
        if !found {
            new_reph_pos = start + 1
            for new_reph_pos < base && !buffer.info[new_reph_pos].ic_is_halant() {
                new_reph_pos += 1
            }
            if new_reph_pos < base && buffer.info[new_reph_pos].ic_is_halant() {
                if new_reph_pos + 1 < base && buffer.info[new_reph_pos + 1].ic_is_joiner() { new_reph_pos += 1 }
                found = true
            }
        }
        if !found {
            new_reph_pos = end - 1
            for new_reph_pos > start && (buffer.info[new_reph_pos].aux as int) == OT_IP_SMVD {
                new_reph_pos -= 1
            }
            if buffer.info[new_reph_pos].ic_is_halant() {
                var k = base + 1
                var stop = new_reph_pos
                for k < stop {
                    if (ot_flag(buffer.info[k].cat as int) & (ot_flag(OT_IC_M) | ot_flag(OT_IC_MPST))) != 0 { new_reph_pos -= 1 }
                    k += 1
                }
            }
        }
        buffer.merge_clusters(start, new_reph_pos + 1)
        ot_rotate_left(buffer, start, new_reph_pos + 1)
        if start < base && base <= new_reph_pos { base -= 1 }
    }

    // Reorder pre-base-reordering consonants.
    if try_pref && base + 1 < end {
        var i = base + 1
        for i < end {
            var info = &buffer.info[i]
            if (info.mask & pref_mask) != 0 {
                if info.ligated_and_didnt_multiply() {
                    var new_pos = base
                    if buffer.script != OT_SCRIPT_MALAYALAM && buffer.script != OT_SCRIPT_TAMIL {
                        for new_pos > start && !buffer.info[new_pos - 1].ic_is_one_of(ot_flag(OT_IC_M) | ot_flag(OT_IC_MPST) | ot_flag(OT_IC_H)) {
                            new_pos -= 1
                        }
                    }
                    if new_pos > start && buffer.info[new_pos - 1].ic_is_halant() {
                        if new_pos < end && buffer.info[new_pos].ic_is_joiner() { new_pos += 1 }
                    }
                    var old_pos = i
                    buffer.merge_clusters(new_pos, old_pos + 1)
                    ot_rotate_right(buffer, new_pos, old_pos + 1)
                    if new_pos <= base && base < old_pos { base += 1 }
                }
                break
            }
            i += 1
        }
    }

    // Apply 'init' to the left matra if it's a word start.
    if (buffer.info[start].aux as int) == OT_IP_PRE_M {
        var previous = OT_GC_ZS
        if start != 0 { previous = buffer.info[start - 1].gc() }
        if !(previous >= OT_GC_CF && previous <= OT_GC_MN) {
            buffer.info[start].mask = buffer.info[start].mask | plan.masks[OT_IF_INIT]
        }
    }
}
