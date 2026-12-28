mod render

import allocator as ac

// The shape plan, ported from harfrust 0.16.2 src/planner.rs, src/plan.rs and
// src/ot/shaper/mod.rs (categorize). Shapers are dispatched by id.

const OT_SHAPER_DEFAULT = 0
const OT_SHAPER_DUMBER = 1
const OT_SHAPER_ARABIC = 2
const OT_SHAPER_HEBREW = 3
const OT_SHAPER_THAI = 4
const OT_SHAPER_HANGUL = 5
const OT_SHAPER_INDIC = 6
const OT_SHAPER_KHMER = 7
const OT_SHAPER_MYANMAR = 8
const OT_SHAPER_ZAWGYI = 9
const OT_SHAPER_USE = 10

const OT_NORM_NONE = 0
const OT_NORM_DECOMPOSED = 1
const OT_NORM_COMPOSED = 2
const OT_NORM_COMPOSED_NO_SHORT_CIRCUIT = 3
const OT_NORM_AUTO = 4

const OT_ZERO_NONE = 0
const OT_ZERO_EARLY = 1
const OT_ZERO_LATE = 2

// Pause functions, run between GSUB/GPOS stages (ot_shape.x dispatches them).
const OT_PAUSE_NONE = 0
const OT_PAUSE_ARABIC_STCH = 1
const OT_PAUSE_ARABIC_DEALLOC = 2
const OT_PAUSE_ARABIC_FALLBACK = 3
const OT_PAUSE_INDIC_SETUP_SYLLABLES = 10
const OT_PAUSE_INDIC_INITIAL_REORDERING = 11
const OT_PAUSE_INDIC_FINAL_REORDERING = 12
const OT_PAUSE_KHMER_SETUP_SYLLABLES = 20
const OT_PAUSE_KHMER_REORDER = 21
const OT_PAUSE_MYANMAR_SETUP_SYLLABLES = 30
const OT_PAUSE_MYANMAR_REORDER = 31
const OT_PAUSE_USE_SETUP_SYLLABLES = 40
const OT_PAUSE_USE_CLEAR_SUBSTITUTION_FLAGS = 41
const OT_PAUSE_USE_RECORD_RPHF = 42
const OT_PAUSE_USE_RECORD_PREF = 43
const OT_PAUSE_USE_REORDER = 44
const OT_PAUSE_CLEAR_SYLLABLES = 50

const OT_SCRIPT_ZAWGYI = 0x51616167

type ot_user_feature_t = struct {
    u32 tag
    u32 value
}

// A synthesized GSUB lookup (arabic fallback): its bytes and mask.
type ot_synth_lookup_t = struct {
    vec<u8> data
    u32 mask
}

type ot_plan_t = struct {
    int direction
    u32 script
    int shaper
    ot_map_t map
    u32 frac_mask
    u32 numr_mask
    u32 dnom_mask
    u32 rtlm_mask
    u32 kern_mask
    bool requested_kerning
    bool has_frac
    bool has_gpos_mark
    bool zero_marks
    bool fallback_glyph_classes
    bool fallback_mark_positioning
    bool adjust_mark_positioning_when_zeroing
    bool apply_gpos
    bool apply_kern
    bool apply_kerx
    bool apply_morx
    bool apply_trak
    vec<ot_user_feature_t> features
    // Shaper data (create_data). Masks are indexed per shaper.
    [u32; 32] masks
    bool do_fallback
    bool has_stch
    bool fallback_built
    vec<ot_synth_lookup_t> fallback
    int indic_config
    bool is_old_spec
    u32 rphf_mask
    bool use_arabic
    // Indic: GSUB lookup ranges of rphf, pref, blwf, pstf and vatu (start, end).
    [int; 10] would
    bool zero_context
}

type ot_planner_t = struct {
    ot_map_builder_t map
    int direction
    u32 script
    int shaper
    bool apply_morx
    bool script_zero_marks
    bool script_fallback_position
}

fn ot_tg(string s):u32 { return font_sfnt_make_tag(s) }

fn ot_shaper_normalization(int shaper):int {
    if shaper == OT_SHAPER_HANGUL || shaper == OT_SHAPER_ZAWGYI { return OT_NORM_NONE }
    if shaper == OT_SHAPER_INDIC || shaper == OT_SHAPER_KHMER || shaper == OT_SHAPER_MYANMAR || shaper == OT_SHAPER_USE { return OT_NORM_COMPOSED_NO_SHORT_CIRCUIT }
    return OT_NORM_AUTO
}

fn ot_shaper_zero_width_marks(int shaper):int {
    if shaper == OT_SHAPER_DEFAULT || shaper == OT_SHAPER_ARABIC || shaper == OT_SHAPER_HEBREW || shaper == OT_SHAPER_THAI { return OT_ZERO_LATE }
    if shaper == OT_SHAPER_MYANMAR || shaper == OT_SHAPER_USE { return OT_ZERO_EARLY }
    return OT_ZERO_NONE
}

fn ot_shaper_fallback_position(int shaper):bool {
    return shaper == OT_SHAPER_DEFAULT || shaper == OT_SHAPER_ARABIC || shaper == OT_SHAPER_HEBREW || shaper == OT_SHAPER_HANGUL
}

fn ot_shaper_gpos_tag(int shaper):u32 {
    if shaper == OT_SHAPER_HEBREW { return 0x68656272 }
    return 0
}

fn ot_is_use_script(u32 script):bool {
    var lo = 0
    var hi = 91
    for lo < hi {
        var mid = (lo + hi) / 2
        var v = ot_use_scripts[mid]
        if v == script { return true }
        if v < script { lo = mid + 1 } else { hi = mid }
    }
    return false
}

fn ot_categorize(u32 script, int direction, u32 gsub_script):int {
    var s = script as int
    if s == OT_SCRIPT_ARABIC || s == OT_SCRIPT_SYRIAC {
        if (gsub_script != (OT_TAG_DFLT as u32) || s == OT_SCRIPT_ARABIC) && ot_dir_is_horizontal(direction) { return OT_SHAPER_ARABIC }
        return OT_SHAPER_DEFAULT
    }
    if s == OT_SCRIPT_THAI || s == OT_SCRIPT_LAO { return OT_SHAPER_THAI }
    if s == OT_SCRIPT_HANGUL { return OT_SHAPER_HANGUL }
    if s == OT_SCRIPT_HEBREW { return OT_SHAPER_HEBREW }
    if s == OT_SCRIPT_BENGALI || s == OT_SCRIPT_DEVANAGARI || s == OT_SCRIPT_GUJARATI || s == OT_SCRIPT_GURMUKHI || s == OT_SCRIPT_KANNADA || s == OT_SCRIPT_MALAYALAM || s == OT_SCRIPT_ORIYA || s == OT_SCRIPT_TAMIL || s == OT_SCRIPT_TELUGU {
        if gsub_script == (OT_TAG_DFLT as u32) || gsub_script == (OT_TAG_LATN as u32) { return OT_SHAPER_DEFAULT }
        if gsub_script != 0 && (gsub_script & 0xFF) == 0x33 { return OT_SHAPER_USE }
        return OT_SHAPER_INDIC
    }
    if s == OT_SCRIPT_KHMER { return OT_SHAPER_KHMER }
    if s == OT_SCRIPT_MYANMAR {
        if gsub_script == (OT_TAG_DFLT as u32) || gsub_script == (OT_TAG_LATN as u32) || gsub_script == (0x6D796D72 as u32) { return OT_SHAPER_DEFAULT }
        return OT_SHAPER_MYANMAR
    }
    if s == OT_SCRIPT_ZAWGYI { return OT_SHAPER_ZAWGYI }
    if ot_is_use_script(script) {
        if gsub_script == (OT_TAG_DFLT as u32) || gsub_script == (OT_TAG_LATN as u32) { return OT_SHAPER_DEFAULT }
        return OT_SHAPER_USE
    }
    return OT_SHAPER_DEFAULT
}

fn ot_planner_new(font_sfnt_t face, int direction, u32 script):ot_planner_t {
    var p = ot_planner_t{map: ot_map_builder_new(face, script), direction: direction, script: script}
    p.shaper = ot_categorize(script, direction, p.map.chosen_script[0])
    p.script_zero_marks = ot_shaper_zero_width_marks(p.shaper) != OT_ZERO_NONE
    p.script_fallback_position = ot_shaper_fallback_position(p.shaper)
    p.apply_morx = face.morx_off > 0 && (ot_dir_is_horizontal(direction) || face.gsub_off <= 0)
    if p.apply_morx && p.shaper != OT_SHAPER_DEFAULT { p.shaper = OT_SHAPER_DUMBER }
    return p
}

fn ot_planner_t.collect_features(*self, vec<ot_user_feature_t> user):void {
    var m = &self.map
    m.is_simple = true
    m.enable_feature(ot_tg('rvrn'), OT_F_NONE, 1)
    m.add_gsub_pause(OT_PAUSE_NONE)
    if self.direction == OT_DIR_LTR {
        m.enable_feature(ot_tg('ltra'), OT_F_NONE, 1)
        m.enable_feature(ot_tg('ltrm'), OT_F_NONE, 1)
    } else if self.direction == OT_DIR_RTL {
        m.enable_feature(ot_tg('rtla'), OT_F_NONE, 1)
        m.add_feature(ot_tg('rtlm'), OT_F_NONE, 1)
    }
    m.add_feature(ot_tg('frac'), OT_F_NONE, 1)
    m.add_feature(ot_tg('numr'), OT_F_NONE, 1)
    m.add_feature(ot_tg('dnom'), OT_F_NONE, 1)
    m.enable_feature(ot_tg('rand'), OT_F_RANDOM, OT_MAX_VALUE)
    m.enable_feature(ot_tg('trak'), OT_F_HAS_FALLBACK, 1)
    m.enable_feature(ot_tg('Harf'), OT_F_NONE, 1)
    m.enable_feature(ot_tg('HARF'), OT_F_NONE, 1)
    var shaper = self.shaper
    if shaper == OT_SHAPER_ARABIC || shaper == OT_SHAPER_HANGUL || shaper == OT_SHAPER_INDIC || shaper == OT_SHAPER_KHMER || shaper == OT_SHAPER_MYANMAR || shaper == OT_SHAPER_USE {
        m.is_simple = false
        if shaper == OT_SHAPER_ARABIC { ot_arabic_collect_features(self) }
        if shaper == OT_SHAPER_HANGUL { ot_hangul_collect_features(self) }
        if shaper == OT_SHAPER_INDIC { ot_indic_collect_features(self) }
        if shaper == OT_SHAPER_KHMER { ot_khmer_collect_features(self) }
        if shaper == OT_SHAPER_MYANMAR { ot_myanmar_collect_features(self) }
        if shaper == OT_SHAPER_USE { ot_use_collect_features(self) }
    }
    m.enable_feature(ot_tg('Buzz'), OT_F_NONE, 1)
    m.enable_feature(ot_tg('BUZZ'), OT_F_NONE, 1)
    m.add_feature(ot_tg('abvm'), OT_F_GLOBAL, 1)
    m.add_feature(ot_tg('blwm'), OT_F_GLOBAL, 1)
    m.add_feature(ot_tg('ccmp'), OT_F_GLOBAL, 1)
    m.add_feature(ot_tg('locl'), OT_F_GLOBAL, 1)
    m.add_feature(ot_tg('mark'), OT_F_GLOBAL_MANUAL_JOINERS, 1)
    m.add_feature(ot_tg('mkmk'), OT_F_GLOBAL_MANUAL_JOINERS, 1)
    m.add_feature(ot_tg('rlig'), OT_F_GLOBAL, 1)
    if ot_dir_is_horizontal(self.direction) {
        m.add_feature(ot_tg('calt'), OT_F_GLOBAL, 1)
        m.add_feature(ot_tg('clig'), OT_F_GLOBAL, 1)
        m.add_feature(ot_tg('curs'), OT_F_GLOBAL, 1)
        m.add_feature(ot_tg('dist'), OT_F_GLOBAL, 1)
        m.add_feature(ot_tg('kern'), OT_F_GLOBAL_HAS_FALLBACK, 1)
        m.add_feature(ot_tg('liga'), OT_F_GLOBAL, 1)
        m.add_feature(ot_tg('rclt'), OT_F_GLOBAL, 1)
    } else {
        m.add_feature(ot_tg('vkrn'), OT_F_GLOBAL_HAS_FALLBACK, 0)
        m.enable_feature(ot_tg('vert'), OT_F_GLOBAL_SEARCH, 1)
    }
    if user.len() > 0 { m.is_simple = false }
    var i = 0
    for i < user.len() {
        m.add_feature(user[i].tag, OT_F_GLOBAL, user[i].value as int)
        i += 1
    }
    if shaper == OT_SHAPER_HANGUL { ot_hangul_override_features(self) }
    if shaper == OT_SHAPER_INDIC { ot_indic_override_features(self) }
    if shaper == OT_SHAPER_KHMER { ot_khmer_override_features(self) }
}

// The 'kern' table: whether it has a state machine or cross-stream subtable.
fn ot_kern_has(font_sfnt_t face, bool machine):bool {
    if face.kern_off <= 0 || face.kern_len < 4 { return false }
    var base = face.kern_off
    var end = base + face.kern_len
    var version = ot_u16(face, base)
    if version == 0 {
        var count = ot_u16(face, base + 2)
        var at = base + 4
        var i = 0
        for i < count && at + 6 <= end {
            var length = ot_u16(face, at + 2)
            var coverage = ot_u16(face, at + 4)
            var format = (coverage >> 8) & 0xFF
            if machine && format == 1 { return true }
            if !machine && (coverage & 0x4) != 0 { return true }
            if length < 6 { return false }
            at += length
            i += 1
        }
        return false
    }
    if version == 1 {
        var count = ot_u32(face, base + 4)
        var at = base + 8
        var i = 0
        for i < count && at + 8 <= end {
            var length = ot_u32(face, at)
            var coverage = ot_u16(face, at + 4)
            if machine && (coverage & 0xFF) == 1 { return true }
            if !machine && (coverage & 0x4000) != 0 { return true }
            if length < 8 { return false }
            at += length
            i += 1
        }
    }
    return false
}

fn ot_plan_new(font_sfnt_t face, int direction, u32 script, vec<ot_user_feature_t> user):ot_plan_t {
    var planner = ot_planner_new(face, direction, script)
    planner.collect_features(user)
    var plan = ot_plan_t{
        direction: direction,
        script: script,
        shaper: planner.shaper,
        features: vec<ot_user_feature_t>.alloc(&ac.heap, ot_user_feature_t{}, 0),
        fallback: vec<ot_synth_lookup_t>.alloc(&ac.heap, ot_synth_lookup_t{}, 0),
    }
    var i = 0
    for i < user.len() {
        plan.features.push(user[i])
        i += 1
    }
    plan.map = planner.map.compile()
    planner.map.deinit()
    var mp = &plan.map
    plan.frac_mask = mp.get_1_mask(ot_tg('frac'))
    plan.numr_mask = mp.get_1_mask(ot_tg('numr'))
    plan.dnom_mask = mp.get_1_mask(ot_tg('dnom'))
    plan.has_frac = plan.frac_mask != 0 || (plan.numr_mask != 0 && plan.dnom_mask != 0)
    plan.rtlm_mask = mp.get_1_mask(ot_tg('rtlm'))
    var horizontal = ot_dir_is_horizontal(direction)
    var kern_tag = ot_tg('kern')
    if !horizontal { kern_tag = ot_tg('vkrn') }
    plan.kern_mask = mp.get_mask(kern_tag)
    plan.requested_kerning = plan.kern_mask != 0
    var has_gpos_kern = mp.feature_index(1, kern_tag) >= 0
    var gpos_tag = ot_shaper_gpos_tag(plan.shaper)
    var disable_gpos = gpos_tag != 0 && gpos_tag != mp.chosen_script[1]
    plan.fallback_glyph_classes = !ot_has_glyph_classes(face)
    plan.apply_morx = planner.apply_morx
    var has_kerx = face.kerx_off > 0 && face.kerx_len >= 8
    if has_kerx {
        var n_tables = font_sfnt_u32(face.data, face.kerx_off + face.kerx_len, face.kerx_off + 4)
        has_kerx = n_tables >= 0 && n_tables <= 1024
    }
    var has_gsub = !plan.apply_morx && ot_table_base(face, 0) != 0
    var has_gpos = !disable_gpos && ot_table_base(face, 1) != 0
    plan.apply_gpos = has_gpos
    if has_kerx && !(has_gsub && has_gpos) {
        plan.apply_kerx = true
        plan.apply_gpos = false
    }
    var needs_kerning = !has_gpos_kern || !plan.apply_gpos
    if needs_kerning && has_kerx { plan.apply_kerx = true }
    var has_kern = face.kern_off > 0 && face.kern_len >= 4
    if needs_kerning && !plan.apply_kerx && has_kern { plan.apply_kern = planner.script_fallback_position }
    plan.zero_marks = planner.script_zero_marks && (!plan.apply_kerx || plan.apply_gpos) && (!plan.apply_kern || !ot_kern_has(face, true))
    plan.has_gpos_mark = plan.apply_gpos && mp.get_1_mask(ot_tg('mark')) != 0
    plan.adjust_mark_positioning_when_zeroing = !plan.apply_gpos && !plan.apply_kerx && (!plan.apply_kern || !ot_kern_has(face, false))
    plan.fallback_mark_positioning = plan.adjust_mark_positioning_when_zeroing && planner.script_fallback_position
    if plan.apply_morx { plan.adjust_mark_positioning_when_zeroing = false }
    plan.apply_trak = face.trak_off > 0 && face.stat_off > 0
    if plan.shaper == OT_SHAPER_ARABIC { ot_arabic_data_create(&plan) }
    if plan.shaper == OT_SHAPER_HANGUL { ot_hangul_data_create(&plan) }
    if plan.shaper == OT_SHAPER_INDIC { ot_indic_data_create(&plan, face) }
    if plan.shaper == OT_SHAPER_KHMER { ot_khmer_data_create(&plan) }
    if plan.shaper == OT_SHAPER_USE { ot_use_data_create(&plan) }
    return plan
}

fn ot_plan_t.deinit(*self):void {
    self.map.deinit()
    self.features.deinit()
    var i = 0
    for i < self.fallback.len() {
        self.fallback[i].data.deinit()
        i += 1
    }
    self.fallback.deinit()
}
