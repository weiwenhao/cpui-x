mod font

// The Khmer, Myanmar and Universal (USE) shapers: harfrust 0.16.2
// src/ot/shaper/khmer.rs, myanmar.rs and use_.rs.

// --- Khmer -------------------------------------------------------------------------

const OT_KF_PREF = 0
const OT_KF_BLWF = 1
const OT_KF_ABVF = 2
const OT_KF_PSTF = 3
const OT_KF_CFAR = 4

fn ot_khmer_feature_tag(int i):u32 {
    if i == 0 { return ot_tg('pref') }
    if i == 1 { return ot_tg('blwf') }
    if i == 2 { return ot_tg('abvf') }
    if i == 3 { return ot_tg('pstf') }
    if i == 4 { return ot_tg('cfar') }
    if i == 5 { return ot_tg('pres') }
    if i == 6 { return ot_tg('abvs') }
    if i == 7 { return ot_tg('blws') }
    return ot_tg('psts')
}

fn ot_khmer_collect_features(ptr<ot_planner_t> p):void {
    var mp = &p.map
    mp.add_gsub_pause(OT_PAUSE_KHMER_SETUP_SYLLABLES)
    mp.add_gsub_pause(OT_PAUSE_KHMER_REORDER)
    mp.enable_feature(ot_tg('locl'), OT_F_PER_SYLLABLE, 1)
    mp.enable_feature(ot_tg('ccmp'), OT_F_PER_SYLLABLE, 1)
    var i = 0
    for i < 5 {
        mp.add_feature(ot_khmer_feature_tag(i), OT_F_MANUAL_JOINERS | OT_F_PER_SYLLABLE, 1)
        i += 1
    }
    mp.add_gsub_pause(OT_PAUSE_CLEAR_SYLLABLES)
    for i < 9 {
        mp.add_feature(ot_khmer_feature_tag(i), OT_F_GLOBAL_MANUAL_JOINERS, 1)
        i += 1
    }
}

fn ot_khmer_override_features(ptr<ot_planner_t> p):void {
    p.map.enable_feature(ot_tg('clig'), OT_F_NONE, 1)
    p.map.disable_feature(ot_tg('liga'))
}

fn ot_khmer_data_create(ptr<ot_plan_t> plan):void {
    var i = 0
    for i < 9 {
        if i < 5 { plan.masks[i] = plan.map.get_1_mask(ot_khmer_feature_tag(i)) } else { plan.masks[i] = 0 }
        i += 1
    }
}

fn ot_khmer_decompose(int ab):(int, int) {
    if ab == 0x17BE || ab == 0x17BF || ab == 0x17C0 || ab == 0x17C4 || ab == 0x17C5 { return (0x17C1, ab) }
    return ot_decompose(ab)
}

fn ot_khmer_compose(int a, int b):int {
    if ot_gc_is_mark(ot_gc(a)) { return 0 }
    return ot_compose(a, b)
}

fn ot_khmer_setup_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    var i = 0
    for i < buffer.len {
        buffer.info[i].cat = (ot_indic_categories(buffer.info[i].glyph as int) & 0xFF) as u8
        i += 1
    }
}

fn ot_khmer_setup_syllables(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    ot_khmer_find_syllables(buffer)
    ot_cut_syllables(buffer)
    return false
}

fn ot_khmer_reorder(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var ret = ot_insert_dotted_circles(font, buffer, 1, OT_IC_DOTTEDCIRCLE, OT_IC_REPHA, -1, -1, -1)
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        var kind = (buffer.info[start].syllable as int) & 0x0F
        if kind == 0 || kind == 1 { ot_khmer_reorder_consonant_syllable(plan, buffer, start, end) }
        start = end
        end = buffer.next_syllable(start)
    }
    return ret
}

fn ot_khmer_reorder_consonant_syllable(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer, int start, int end):void {
    var mask = plan.masks[OT_KF_BLWF] | plan.masks[OT_KF_ABVF] | plan.masks[OT_KF_PSTF]
    var i = start + 1
    for i < end {
        buffer.info[i].mask = buffer.info[i].mask | mask
        i += 1
    }
    var num_coengs = 0
    i = start + 1
    for i < end {
        var cat = buffer.info[i].cat as int
        if cat == OT_IC_H && num_coengs < 2 && i + 1 < end {
            num_coengs += 1
            if (buffer.info[i + 1].cat as int) == OT_IC_RA {
                buffer.info[i].mask = buffer.info[i].mask | plan.masks[OT_KF_PREF]
                buffer.info[i + 1].mask = buffer.info[i + 1].mask | plan.masks[OT_KF_PREF]
                buffer.merge_clusters(start, i + 2)
                ot_rotate_right(buffer, start, i + 2)
                ot_rotate_right(buffer, start, i + 2)
                if plan.masks[OT_KF_CFAR] != 0 {
                    var k = i + 2
                    for k < end {
                        buffer.info[k].mask = buffer.info[k].mask | plan.masks[OT_KF_CFAR]
                        k += 1
                    }
                }
                num_coengs = 2
            }
        } else if cat == OT_IC_VPRE {
            buffer.merge_clusters(start, i + 1)
            ot_rotate_right(buffer, start, i + 1)
        }
        i += 1
    }
}

// --- Myanmar ------------------------------------------------------------------------

fn ot_myanmar_feature_tag(int i):u32 {
    if i == 0 { return ot_tg('rphf') }
    if i == 1 { return ot_tg('pref') }
    if i == 2 { return ot_tg('blwf') }
    if i == 3 { return ot_tg('pstf') }
    if i == 4 { return ot_tg('pres') }
    if i == 5 { return ot_tg('abvs') }
    if i == 6 { return ot_tg('blws') }
    return ot_tg('psts')
}

fn ot_myanmar_collect_features(ptr<ot_planner_t> p):void {
    var mp = &p.map
    mp.add_gsub_pause(OT_PAUSE_MYANMAR_SETUP_SYLLABLES)
    mp.enable_feature(ot_tg('locl'), OT_F_PER_SYLLABLE, 1)
    mp.enable_feature(ot_tg('ccmp'), OT_F_PER_SYLLABLE, 1)
    mp.add_gsub_pause(OT_PAUSE_MYANMAR_REORDER)
    var i = 0
    for i < 4 {
        mp.enable_feature(ot_myanmar_feature_tag(i), OT_F_MANUAL_ZWJ | OT_F_PER_SYLLABLE, 1)
        mp.add_gsub_pause(OT_PAUSE_NONE)
        i += 1
    }
    mp.add_gsub_pause(OT_PAUSE_CLEAR_SYLLABLES)
    for i < 8 {
        mp.enable_feature(ot_myanmar_feature_tag(i), OT_F_MANUAL_ZWJ, 1)
        i += 1
    }
}

fn ot_myanmar_setup_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    var i = 0
    for i < buffer.len {
        buffer.info[i].cat = (ot_indic_categories(buffer.info[i].glyph as int) & 0xFF) as u8
        i += 1
    }
}

fn ot_myanmar_setup_syllables(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    ot_myanmar_find_syllables(buffer)
    ot_cut_syllables(buffer)
    return false
}

fn ot_myanmar_reorder(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var ret = ot_insert_dotted_circles(font, buffer, 2, OT_IC_DOTTEDCIRCLE, -1, -1, -1, -1)
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        var kind = (buffer.info[start].syllable as int) & 0x0F
        if kind == 0 || kind == 2 { ot_myanmar_reorder_consonant_syllable(buffer, start, end) }
        start = end
        end = buffer.next_syllable(start)
    }
    return ret
}

fn ot_myanmar_reorder_consonant_syllable(ptr<ot_buffer_t> buffer, int start, int end):void {
    var base = end
    var has_reph = false
    var limit = start
    if start + 3 <= end && (buffer.info[start].cat as int) == OT_IC_RA && (buffer.info[start + 1].cat as int) == OT_IC_AS && (buffer.info[start + 2].cat as int) == OT_IC_H {
        limit += 3
        base = start
        has_reph = true
    }
    if !has_reph { base = limit }
    var i = limit
    for i < end {
        if buffer.info[i].ic_is_consonant() {
            base = i
            break
        }
        i += 1
    }
    i = start
    var reph_end = start
    if has_reph { reph_end = start + 3 }
    for i < reph_end {
        buffer.info[i].aux = OT_IP_AFTER_MAIN as u8
        i += 1
    }
    for i < base {
        buffer.info[i].aux = OT_IP_PRE_C as u8
        i += 1
    }
    if i < end {
        buffer.info[i].aux = OT_IP_BASE_C as u8
        i += 1
    }
    var pos = OT_IP_AFTER_MAIN
    for i < end {
        var cat = buffer.info[i].cat as int
        if cat == OT_IC_MR {
            buffer.info[i].aux = OT_IP_PRE_C as u8
        } else if cat == OT_IC_VPRE {
            buffer.info[i].aux = OT_IP_PRE_M as u8
        } else if cat == OT_IC_VS {
            buffer.info[i].aux = buffer.info[i - 1].aux
        } else if pos == OT_IP_AFTER_MAIN && cat == OT_IC_VBLW {
            pos = OT_IP_BELOW_C
            buffer.info[i].aux = pos as u8
        } else if pos == OT_IP_BELOW_C && cat == OT_IC_A {
            buffer.info[i].aux = OT_IP_BEFORE_SUB as u8
        } else if pos == OT_IP_BELOW_C && cat == OT_IC_VBLW {
            buffer.info[i].aux = pos as u8
        } else if pos == OT_IP_BELOW_C && cat != OT_IC_A {
            pos = OT_IP_AFTER_SUB
            buffer.info[i].aux = pos as u8
        } else {
            buffer.info[i].aux = pos as u8
        }
        i += 1
    }
    buffer.sort(start, end, OT_SORT_AUX)
    var first_left_matra = end
    var last_left_matra = end
    i = start
    for i < end {
        if (buffer.info[i].aux as int) == OT_IP_PRE_M {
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
            if (buffer.info[j].cat as int) == OT_IC_VPRE {
                buffer.reverse_range(i, j + 1)
                i = j + 1
            }
            j += 1
        }
    }
}

// --- USE -----------------------------------------------------------------------------

const OT_UC_O = 0
const OT_UC_B = 1
const OT_UC_N = 4
const OT_UC_GB = 5
const OT_UC_CGJ = 6
const OT_UC_SUB = 11
const OT_UC_H = 12
const OT_UC_HN = 13
const OT_UC_ZWNJ = 14
const OT_UC_WJ = 16
const OT_UC_R = 18
const OT_UC_S = 19
const OT_UC_VPRE = 22
const OT_UC_VMPRE = 23
const OT_UC_CS = 43
const OT_UC_IS = 44
const OT_UC_HVM = 53

// FAbv FBlw FPst FMAbv FMBlw FMPst MAbv MBlw MPst MPre VAbv VBlw VPst VPre VMAbv VMBlw VMPst VMPre.
fn ot_use_post_base(int c):bool {
    return (c >= 24 && c <= 30) || (c >= 33 && c <= 35) || c == 22 || c == 23 || (c >= 37 && c <= 39) || (c >= 45 && c <= 47)
}

fn ot_info_t.use_is_halant(*self):bool {
    var c = self.cat as int
    return (c == OT_UC_H || c == OT_UC_HVM || c == OT_UC_IS) && !self.ligated()
}

pub fn ot_use_has_arabic_joining(u32 script):bool {
    return script == OT_SCRIPT_ADLAM || script == OT_SCRIPT_ARABIC || script == OT_SCRIPT_CHORASMIAN || script == OT_SCRIPT_HANIFI_ROHINGYA || script == OT_SCRIPT_MANDAIC || script == OT_SCRIPT_MANICHAEAN || script == OT_SCRIPT_MONGOLIAN || script == OT_SCRIPT_NKO || script == OT_SCRIPT_OLD_UYGHUR || script == OT_SCRIPT_PHAGS_PA || script == OT_SCRIPT_PSALTER_PAHLAVI || script == OT_SCRIPT_SOGDIAN || script == OT_SCRIPT_SYRIAC
}

fn ot_use_topo_tag(int i):u32 {
    if i == 0 { return ot_tg('isol') }
    if i == 1 { return ot_tg('init') }
    if i == 2 { return ot_tg('medi') }
    return ot_tg('fina')
}

fn ot_use_collect_features(ptr<ot_planner_t> p):void {
    var mp = &p.map
    mp.add_gsub_pause(OT_PAUSE_USE_SETUP_SYLLABLES)
    mp.enable_feature(ot_tg('locl'), OT_F_PER_SYLLABLE, 1)
    mp.enable_feature(ot_tg('ccmp'), OT_F_PER_SYLLABLE, 1)
    mp.enable_feature(ot_tg('nukt'), OT_F_PER_SYLLABLE, 1)
    mp.enable_feature(ot_tg('akhn'), OT_F_MANUAL_ZWJ | OT_F_PER_SYLLABLE, 1)
    mp.add_gsub_pause(OT_PAUSE_USE_CLEAR_SUBSTITUTION_FLAGS)
    mp.add_feature(ot_tg('rphf'), OT_F_MANUAL_ZWJ | OT_F_PER_SYLLABLE, 1)
    mp.add_gsub_pause(OT_PAUSE_USE_RECORD_RPHF)
    mp.add_gsub_pause(OT_PAUSE_USE_CLEAR_SUBSTITUTION_FLAGS)
    mp.enable_feature(ot_tg('pref'), OT_F_MANUAL_ZWJ | OT_F_PER_SYLLABLE, 1)
    mp.add_gsub_pause(OT_PAUSE_USE_RECORD_PREF)
    [u32; 7] basic = [ot_tg('rkrf'), ot_tg('abvf'), ot_tg('blwf'), ot_tg('half'), ot_tg('pstf'), ot_tg('vatu'), ot_tg('cjct')]
    var i = 0
    for i < 7 {
        mp.enable_feature(basic[i], OT_F_MANUAL_ZWJ | OT_F_PER_SYLLABLE, 1)
        i += 1
    }
    mp.add_gsub_pause(OT_PAUSE_USE_REORDER)
    mp.add_gsub_pause(OT_PAUSE_CLEAR_SYLLABLES)
    i = 0
    for i < 4 {
        mp.add_feature(ot_use_topo_tag(i), OT_F_NONE, 1)
        i += 1
    }
    mp.add_gsub_pause(OT_PAUSE_NONE)
    [u32; 5] other = [ot_tg('abvs'), ot_tg('blws'), ot_tg('haln'), ot_tg('pres'), ot_tg('psts')]
    i = 0
    for i < 5 {
        mp.enable_feature(other[i], OT_F_MANUAL_ZWJ, 1)
        i += 1
    }
}

// masks[0..7] hold the Arabic joining masks when the script joins.
fn ot_use_data_create(ptr<ot_plan_t> plan):void {
    plan.rphf_mask = plan.map.get_1_mask(ot_tg('rphf'))
    plan.use_arabic = ot_use_has_arabic_joining(plan.script)
    if plan.use_arabic { ot_arabic_data_create(plan) }
}

fn ot_use_preprocess_text(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    ot_vowel_constraints(buffer)
}

fn ot_use_compose(int a, int b):int {
    if ot_gc_is_mark(ot_gc(a)) { return 0 }
    return ot_compose(a, b)
}

fn ot_use_setup_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    if plan.use_arabic { ot_arabic_setup_masks(plan, buffer) }
    var i = 0
    for i < buffer.len {
        buffer.info[i].cat = ot_use_category(buffer.info[i].glyph as int) as u8
        i += 1
    }
}

// The machine cursor: CGJ is left out, and a ZWNJ followed (past CGJs) by a mark.
fn ot_use_included(ptr<ot_buffer_t> buffer, int i):bool {
    if i >= buffer.len { return false }
    var c = buffer.info[i].cat as int
    if c == OT_UC_CGJ { return false }
    if c == OT_UC_ZWNJ {
        var j = i + 1
        for j < buffer.len {
            if (buffer.info[j].cat as int) != OT_UC_CGJ { return !buffer.info[j].is_unicode_mark() }
            j += 1
        }
    }
    return true
}

fn ot_use_first(ptr<ot_buffer_t> buffer):int {
    var i = 0
    for i < buffer.len && !ot_use_included(buffer, i) {
        i += 1
    }
    return i
}

fn ot_use_adv(ptr<ot_buffer_t> buffer, int p):int {
    var q = p + 1
    for q < buffer.len && !ot_use_included(buffer, q) {
        q += 1
    }
    if q > buffer.len { return buffer.len }
    return q
}

fn ot_use_rec(ptr<ot_buffer_t> buffer, int p):int {
    var q = p - 1
    for q >= 0 {
        if ot_use_included(buffer, q) { return q }
        q -= 1
    }
    return 0
}

fn ot_use_setup_syllables(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    ot_use_find_syllables(buffer)
    ot_cut_syllables(buffer)
    // rphf masks.
    var mask = plan.rphf_mask
    if mask != 0 {
        var start = 0
        var end = buffer.next_syllable(0)
        for start < buffer.len {
            var limit = end - start
            if limit > 3 { limit = 3 }
            if (buffer.info[start].cat as int) == OT_UC_R { limit = 1 }
            var k = start
            for k < start + limit {
                buffer.info[k].mask = buffer.info[k].mask | mask
                k += 1
            }
            start = end
            end = buffer.next_syllable(start)
        }
    }
    if !plan.use_arabic { ot_use_topographical_masks(plan, buffer) }
    return false
}

const OT_USE_ISOLATED = 0
const OT_USE_INITIAL = 1
const OT_USE_MEDIAL = 2
const OT_USE_TERMINAL = 3

fn ot_use_topographical_masks(ptr<ot_plan_t> plan, ptr<ot_buffer_t> buffer):void {
    [u32; 4] masks = [0, 0, 0, 0]
    var all_masks = 0 as u32
    var i = 0
    for i < 4 {
        masks[i] = plan.map.get_1_mask(ot_use_topo_tag(i))
        if masks[i] == plan.map.global_mask { masks[i] = 0 }
        all_masks = all_masks | masks[i]
        i += 1
    }
    if all_masks == 0 { return }
    var other_masks = ~all_masks
    var last_start = 0
    var last_form = -1
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        var syllable = (buffer.info[start].syllable as int) & 0x0F
        var base = start
        var c = buffer.info[base].cat as int
        if c == OT_UC_R || c == OT_UC_CS { base += 1 }
        if base < end && (buffer.info[base].cat as int) == OT_UC_GB { syllable = 9 }
        // Hieroglyph (7), non (9) and symbol (6) clusters don't join.
        if syllable == 7 || syllable == 9 || syllable == 6 {
            last_form = -1
        } else {
            var join = last_form == OT_USE_TERMINAL || last_form == OT_USE_ISOLATED
            if join {
                var form = OT_USE_INITIAL
                if last_form == OT_USE_TERMINAL { form = OT_USE_MEDIAL }
                var k = last_start
                for k < start {
                    buffer.info[k].mask = (buffer.info[k].mask & other_masks) | masks[form]
                    k += 1
                }
            }
            var form = OT_USE_ISOLATED
            if join { form = OT_USE_TERMINAL }
            last_form = form
            var k = start
            for k < end {
                buffer.info[k].mask = (buffer.info[k].mask & other_masks) | masks[form]
                k += 1
            }
        }
        var k = start
        for k < end {
            if (buffer.info[k].cat as int) == OT_UC_ZWNJ {
                last_form = -1
                break
            }
            k += 1
        }
        last_start = start
        start = end
        end = buffer.next_syllable(start)
    }
}

fn ot_use_clear_substitution_flags(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var i = 0
    for i < buffer.len {
        buffer.info[i].clear_substituted()
        i += 1
    }
    return false
}

fn ot_use_record_rphf(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var mask = plan.rphf_mask
    if mask == 0 { return false }
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        var k = start
        for k < end {
            var info = &buffer.info[k]
            if (info.mask & mask) == 0 { break }
            if info.substituted() {
                info.cat = OT_UC_R as u8
                break
            }
            k += 1
        }
        start = end
        end = buffer.next_syllable(start)
    }
    return false
}

fn ot_use_record_pref(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        var k = start
        for k < end {
            if buffer.info[k].substituted() {
                buffer.info[k].cat = OT_UC_VPRE as u8
                break
            }
            k += 1
        }
        start = end
        end = buffer.next_syllable(start)
    }
    return false
}

fn ot_use_reorder(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):bool {
    var ret = ot_insert_dotted_circles(font, buffer, 8, OT_UC_B, OT_UC_R, -1, -1, -1)
    var start = 0
    var end = buffer.next_syllable(0)
    for start < buffer.len {
        ot_use_reorder_syllable(buffer, start, end)
        start = end
        end = buffer.next_syllable(start)
    }
    return ret
}

fn ot_use_reorder_syllable(ptr<ot_buffer_t> buffer, int start, int end):void {
    var kind = (buffer.info[start].syllable as int) & 0x0F
    // Virama-terminated (1), sakot-terminated (2), standard (3), symbol (6) and broken (8) clusters.
    if !(kind == 1 || kind == 2 || kind == 3 || kind == 6 || kind == 8) { return }
    if (buffer.info[start].cat as int) == OT_UC_R && end - start > 1 {
        var i = start + 1
        for i < end {
            var info = &buffer.info[i]
            var is_post_base = ot_use_post_base(info.cat as int) || info.use_is_halant()
            if is_post_base || i == end - 1 {
                var k = i
                if is_post_base { k -= 1 }
                buffer.merge_clusters(start, k + 1)
                ot_rotate_left(buffer, start, k + 1)
                break
            }
            i += 1
        }
    }
    var j = start
    var i = start
    for i < end {
        var info = &buffer.info[i]
        var c = info.cat as int
        if info.use_is_halant() {
            j = i + 1
        } else if (c == OT_UC_VPRE || c == OT_UC_VMPRE) && info.lig_comp() == 0 && j < i {
            buffer.merge_clusters(j, i + 1)
            ot_rotate_right(buffer, j, i + 1)
        }
        i += 1
    }
}
