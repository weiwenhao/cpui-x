mod font

import allocator as ac
import reflect.{vec_t}

// The OpenType feature map, ported from harfrust 0.16.2 src/ot/map.rs and the
// script / language / feature lookups of src/ot/mod.rs. Table index 0 is GSUB,
// 1 is GPOS. Lookup variations (a proposed extension no shipping font uses) are
// not read.

const OT_F_NONE = 0
const OT_F_GLOBAL = 0x1
const OT_F_HAS_FALLBACK = 0x2
const OT_F_MANUAL_ZWNJ = 0x4
const OT_F_MANUAL_ZWJ = 0x8
const OT_F_MANUAL_JOINERS = 0xC
const OT_F_GLOBAL_MANUAL_JOINERS = 0xD
const OT_F_GLOBAL_HAS_FALLBACK = 0x3
const OT_F_GLOBAL_SEARCH = 0x10
const OT_F_RANDOM = 0x20
const OT_F_PER_SYLLABLE = 0x40

const OT_GLOBAL_BIT_SHIFT = 31
const OT_MAX_BITS = 8
const OT_MAX_VALUE = 255

const OT_TAG_DFLT = 0x44464C54
const OT_TAG_DFLT_LOWER = 0x64666C74
const OT_TAG_LATN = 0x6C61746E

type ot_lookup_map_t = struct {
    int index
    bool auto_zwnj
    bool auto_zwj
    bool random
    u32 mask
    bool per_syllable
}

type ot_stage_map_t = struct {
    int last_lookup
    int pause
}

type ot_feature_map_t = struct {
    u32 tag
    [int; 2] index
    [int; 2] stage
    int shift
    u32 mask
    u32 one_mask
    bool needs_fallback
    bool is_global
    bool auto_zwnj
    bool auto_zwj
    bool random
    bool per_syllable
}

type ot_map_t = struct {
    [bool; 2] found_script
    [u32; 2] chosen_script
    u32 global_mask
    vec<ot_feature_map_t> features
    vec<ot_lookup_map_t> gsub_lookups
    vec<ot_lookup_map_t> gpos_lookups
    vec<ot_stage_map_t> gsub_stages
    vec<ot_stage_map_t> gpos_stages
    [int; 2] feature_variations
}

type ot_feature_info_t = struct {
    u32 tag
    int seq
    int max_value
    int flags
    int default_value
    [int; 2] stage
}

type ot_stage_info_t = struct {
    int index
    int pause
}

type ot_map_builder_t = struct {
    font_sfnt_t face
    [bool; 2] found_script
    [int; 2] script_index
    [u32; 2] chosen_script
    [int; 2] lang_index
    [int; 2] current_stage
    vec<ot_feature_info_t> infos
    vec<ot_stage_info_t> gsub_stages
    vec<ot_stage_info_t> gpos_stages
    bool is_simple
    [int; 2] feature_variations
}

fn ot_vec_new<T>(T zero):vec<T> {
    return vec<T>.alloc(&ac.heap, zero, 0)
}

// --- layout table access -------------------------------------------------

fn ot_table_base(font_sfnt_t face, int t):int {
    var base = face.gsub_off
    var length = face.gsub_len
    if t == 1 {
        base = face.gpos_off
        length = face.gpos_len
    }
    if !face.ok || base <= 0 || length < 10 { return 0 }
    if font_sfnt_u16(face.data, face.len, base) != 1 { return 0 }
    return base
}

fn ot_u16(font_sfnt_t face, int off):int { return font_sfnt_u16(face.data, face.len, off) }
fn ot_i16(font_sfnt_t face, int off):int { return font_sfnt_i16(face.data, face.len, off) }
fn ot_u32(font_sfnt_t face, int off):int { return font_sfnt_u32(face.data, face.len, off) }

fn ot_rel16(font_sfnt_t face, int base, int field):int {
    var rel = ot_u16(face, field)
    if rel <= 0 { return 0 }
    return base + rel
}

fn ot_script_list(font_sfnt_t face, int t):int {
    var base = ot_table_base(face, t)
    if base == 0 { return 0 }
    return ot_rel16(face, base, base + 4)
}

fn ot_feature_list(font_sfnt_t face, int t):int {
    var base = ot_table_base(face, t)
    if base == 0 { return 0 }
    return ot_rel16(face, base, base + 6)
}

fn ot_lookup_list(font_sfnt_t face, int t):int {
    var base = ot_table_base(face, t)
    if base == 0 { return 0 }
    return ot_rel16(face, base, base + 8)
}

fn ot_lookup_count(font_sfnt_t face, int t):int {
    var list = ot_lookup_list(face, t)
    if list == 0 { return 0 }
    var count = ot_u16(face, list)
    if count < 0 { return 0 }
    return count
}

fn ot_feature_variations_table(font_sfnt_t face, int t):int {
    var base = ot_table_base(face, t)
    if base == 0 || ot_u16(face, base + 2) < 1 { return 0 }
    var rel = ot_u32(face, base + 10)
    if rel <= 0 { return 0 }
    return base + rel
}

// How many feature variations the table at `fv` has, no more than the file has room for: the number is of 32 bits.
fn ot_feature_variation_count(font_sfnt_t face, int fv):int {
    var count = ot_u32(face, fv + 4)
    var room = (face.len - fv - 8) / 8
    if count > room { return room }
    return count
}

// ScriptList binary search by tag.
fn ot_script_index_for_tag(font_sfnt_t face, int list, u32 tag):int {
    var count = ot_u16(face, list)
    var low = 0
    var high = count
    for low < high {
        var middle = (low + high) / 2
        var t = ot_u32(face, list + 2 + middle * 6) as u32
        if t < tag {
            low = middle + 1
        } else if t > tag {
            high = middle
        } else {
            return middle
        }
    }
    return -1
}

fn ot_script_offset(font_sfnt_t face, int t, int index):int {
    var list = ot_script_list(face, t)
    if list == 0 || index < 0 || index >= ot_u16(face, list) { return 0 }
    return ot_rel16(face, list, list + 2 + index * 6 + 4)
}

fn ot_langsys_index_for_tag(font_sfnt_t face, int script, u32 tag):int {
    var count = ot_u16(face, script + 2)
    var low = 0
    var high = count
    for low < high {
        var middle = (low + high) / 2
        var t = ot_u32(face, script + 4 + middle * 6) as u32
        if t < tag {
            low = middle + 1
        } else if t > tag {
            high = middle
        } else {
            return middle
        }
    }
    return -1
}

// The LangSys table of script_index, the default one for lang_index -1.
fn ot_langsys(font_sfnt_t face, int t, int script_index, int lang_index):int {
    var script = ot_script_offset(face, t, script_index)
    if script == 0 { return 0 }
    if lang_index >= 0 {
        if lang_index >= ot_u16(face, script + 2) { return 0 }
        return ot_rel16(face, script, script + 4 + lang_index * 6 + 4)
    }
    return ot_rel16(face, script, script)
}

fn ot_feature_tag(font_sfnt_t face, int t, int index):u32 {
    var list = ot_feature_list(face, t)
    if list == 0 || index < 0 || index >= ot_u16(face, list) { return 0 }
    return ot_u32(face, list + 2 + index * 6) as u32
}

fn ot_feature_offset(font_sfnt_t face, int t, int index):int {
    var list = ot_feature_list(face, t)
    if list == 0 || index < 0 || index >= ot_u16(face, list) { return 0 }
    return ot_rel16(face, list, list + 2 + index * 6 + 4)
}

fn ot_feature_index(font_sfnt_t face, int t, u32 tag):int {
    var list = ot_feature_list(face, t)
    if list == 0 { return -1 }
    var count = ot_u16(face, list)
    var i = 0
    for i < count {
        if (ot_u32(face, list + 2 + i * 6) as u32) == tag { return i }
        i += 1
    }
    return -1
}

// The alternate feature table of FeatureVariations record variation_index for
// feature_index, or 0.
fn ot_feature_substitution(font_sfnt_t face, int t, int variation_index, int feature_index):int {
    var fv = ot_feature_variations_table(face, t)
    if fv == 0 { return 0 }
    var count = ot_feature_variation_count(face, fv)
    if variation_index < 0 || variation_index >= count { return 0 }
    var rel = ot_u32(face, fv + 8 + variation_index * 8 + 4)
    if rel <= 0 { return 0 }
    var subst = fv + rel
    var n = ot_u16(face, subst + 4)
    var low = 0
    var high = n
    for low < high {
        var middle = (low + high) / 2
        var record = subst + 6 + middle * 6
        var index = ot_u16(face, record)
        if index < feature_index {
            low = middle + 1
        } else if index > feature_index {
            high = middle
        } else {
            var alt = ot_u32(face, record + 2)
            if alt <= 0 { return 0 }
            return subst + alt
        }
    }
    return 0
}

fn ot_coords_of(font_sfnt_t face):font_coords_t {
    if face.coords == null { return font_coords_t{} }
    return *(face.coords as ptr<font_coords_t>)
}

fn ot_condition_eval(font_sfnt_t face, int at, font_coords_t coords, int depth, ptr<int> ops):bool {
    if depth == 0 || *ops <= 0 { return false }
    *ops = *ops - 1
    var format = ot_u16(face, at)
    if format == 1 {
        var axis = ot_u16(face, at + 2)
        var coord = 0
        if axis >= 0 && axis < coords.count { coord = coords.v[axis] as int }
        return coord >= ot_i16(face, at + 4) && coord <= ot_i16(face, at + 6)
    }
    if format == 2 {
        var value = ot_i16(face, at + 2) as f64
        var index = ot_u32(face, at + 4)
        if index != 0xFFFFFFFF {
            var store = ot_gdef_var_store(face)
            if store > 0 {
                value += (font_var_store_delta(face, store, index >> 16, index & 0xFFFF, coords) as f64) / 65536.0
            }
        }
        return value > 0.0
    }
    if format == 3 || format == 4 {
        var count = ot_u16(face, at + 2)
        var i = 0
        for i < count {
            var rel = ot_u32(face, at + 4 + i * 4)
            var result = ot_condition_eval(face, at + rel, coords, depth - 1, ops)
            if format == 3 && !result { return false }
            if format == 4 && result { return true }
            i += 1
        }
        return format == 3
    }
    if format == 5 {
        var rel = ot_u32(face, at + 2)
        return !ot_condition_eval(face, at + rel, coords, depth - 1, ops)
    }
    return false
}

// SelectedFeatureVariations: the first record whose condition set holds.
fn ot_select_feature_variation(font_sfnt_t face, int t):int {
    var fv = ot_feature_variations_table(face, t)
    if fv == 0 || ot_u16(face, fv) != 1 { return -1 }
    var coords = ot_coords_of(face)
    var count = ot_feature_variation_count(face, fv)
    var i = 0
    for i < count {
        var rel = ot_u32(face, fv + 8 + i * 8)
        if rel == 0 { return i }
        if rel > 0 {
            var set = fv + rel
            var n = ot_u16(face, set)
            var ok = n >= 0
            var ops = 65536
            var k = 0
            for ok && k < n {
                var crel = ot_u32(face, set + 2 + k * 4)
                if crel > 0 && !ot_condition_eval(face, set + crel, coords, 8, &ops) { ok = false }
                k += 1
            }
            if ok { return i }
        }
        i += 1
    }
    return -1
}

// --- GDEF -----------------------------------------------------------------

fn ot_encode3(int x, int y, int z):int { return (x << 42) | (y << 21) | z }

fn ot_gdef_blocklisted(font_sfnt_t face):bool {
    // The longest listed is 1330 bytes.
    if face.gdef_len > 1330 { return false }
    var key = ot_encode3(face.gdef_len, face.gsub_len, face.gpos_len)
    return key == ot_encode3(442, 2874, 42038) || key == ot_encode3(430, 2874, 40662) || key == ot_encode3(442, 2874, 39116) || key == ot_encode3(430, 2874, 39374) ||
        key == ot_encode3(490, 3046, 41638) || key == ot_encode3(478, 3046, 41902) || key == ot_encode3(898, 12554, 46470) || key == ot_encode3(910, 12566, 47732) ||
        key == ot_encode3(928, 23298, 59332) || key == ot_encode3(940, 23310, 60732) || key == ot_encode3(964, 23836, 60072) || key == ot_encode3(976, 23832, 61456) ||
        key == ot_encode3(994, 24474, 60336) || key == ot_encode3(1006, 24470, 61740) || key == ot_encode3(1006, 24576, 61346) || key == ot_encode3(1018, 24572, 62828) ||
        key == ot_encode3(1006, 24576, 61352) || key == ot_encode3(1018, 24572, 62834) || key == ot_encode3(832, 7324, 47162) || key == ot_encode3(844, 7302, 45474) ||
        key == ot_encode3(180, 13054, 7254) || key == ot_encode3(192, 12638, 7254) || key == ot_encode3(192, 12690, 7254) || key == ot_encode3(188, 248, 3852) ||
        key == ot_encode3(188, 264, 3426) || key == ot_encode3(1058, 47032, 11818) || key == ot_encode3(1046, 47030, 12600) || key == ot_encode3(1058, 71796, 16770) ||
        key == ot_encode3(1046, 71790, 17862) || key == ot_encode3(1046, 71788, 17112) || key == ot_encode3(1058, 71794, 17514) || key == ot_encode3(1330, 109904, 57938) ||
        key == ot_encode3(1330, 109904, 58972) || key == ot_encode3(1004, 59092, 14836) || key == ot_encode3(588, 5078, 14418) || key == ot_encode3(588, 5078, 14238) ||
        key == ot_encode3(894, 17162, 33960) || key == ot_encode3(894, 17154, 34472) || key == ot_encode3(816, 7868, 17052) || key == ot_encode3(816, 7868, 17138)
}

fn ot_gdef(font_sfnt_t face):int {
    if face.gdef_off <= 0 || face.gdef_len < 12 { return 0 }
    if ot_gdef_blocklisted(face) { return 0 }
    return face.gdef_off
}

fn ot_has_glyph_classes(font_sfnt_t face):bool {
    var gdef = ot_gdef(face)
    return gdef != 0 && ot_u16(face, gdef + 4) > 0
}

// GDEF item variation store, only when the face has coordinates (OtData::new).
fn ot_gdef_var_store(font_sfnt_t face):int {
    var gdef = ot_gdef(face)
    if gdef == 0 || face.coords == null { return 0 }
    var coords = *(face.coords as ptr<font_coords_t>)
    if coords.count == 0 { return 0 }
    return font_var_gdef_store(face)
}

fn ot_glyph_props(font_sfnt_t face, int glyph):int {
    if ot_gdef(face) == 0 { return 0 }
    return font_sfnt_glyph_props(face, glyph as u16)
}

fn ot_is_mark_glyph(font_sfnt_t face, int glyph, int set_index):bool {
    if ot_gdef(face) == 0 { return false }
    return font_sfnt_gdef_mark_set_has(face, glyph as u16, set_index)
}

// --- builder ----------------------------------------------------------------

// tags_for_language with no language: the script's OpenType tags, preferred first.
type ot_tags3_t = struct {
    [u32; 3] v
    int n
}

fn ot_script_tags(u32 script):ot_tags3_t {
    var tags = ot_tags3_t{}
    var n = 0
    if script == 0 { return tags }
    var s = script as int
    var new_tag = 0
    if s == OT_SCRIPT_BENGALI { new_tag = 0x626E6732 }
    if s == OT_SCRIPT_DEVANAGARI { new_tag = 0x64657632 }
    if s == OT_SCRIPT_GUJARATI { new_tag = 0x676A7232 }
    if s == OT_SCRIPT_GURMUKHI { new_tag = 0x67757232 }
    if s == OT_SCRIPT_KANNADA { new_tag = 0x6B6E6432 }
    if s == OT_SCRIPT_MALAYALAM { new_tag = 0x6D6C6D32 }
    if s == OT_SCRIPT_ORIYA { new_tag = 0x6F727932 }
    if s == OT_SCRIPT_TAMIL { new_tag = 0x746D6C32 }
    if s == OT_SCRIPT_TELUGU { new_tag = 0x74656C32 }
    if s == OT_SCRIPT_MYANMAR { new_tag = 0x6D796D32 }
    if new_tag != 0 {
        if new_tag != 0x6D796D32 {
            tags.v[n] = ((new_tag & ~0xFF) | 0x33) as u32
            n += 1
        }
        tags.v[n] = new_tag as u32
        n += 1
    }
    var old = s | 0x20000000
    if s == OT_SCRIPT_MATH { old = 0x6D617468 }
    if s == OT_SCRIPT_HIRAGANA { old = 0x6B616E61 }
    if s == OT_SCRIPT_LAO { old = 0x6C616F20 }
    if s == 0x59696969 { old = 0x79692020 }
    if s == OT_SCRIPT_NKO { old = 0x6E6B6F20 }
    if s == 0x56616969 { old = 0x76616920 }
    tags.v[n] = old as u32
    n += 1
    tags.n = n
    return tags
}

fn ot_map_builder_new(font_sfnt_t face, u32 script):ot_map_builder_t {
    var b = ot_map_builder_t{
        face: face,
        infos: ot_vec_new(ot_feature_info_t{}),
        gsub_stages: ot_vec_new(ot_stage_info_t{}),
        gpos_stages: ot_vec_new(ot_stage_info_t{}),
    }
    var tags = ot_script_tags(script)
    var count = tags.n
    var t = 0
    for t < 2 {
        b.script_index[t] = -1
        b.lang_index[t] = -1
        b.feature_variations[t] = -1
        var list = ot_script_list(face, t)
        if list != 0 {
            var index = -1
            var chosen = 0 as u32
            var found = false
            var k = 0
            for k < count && index < 0 {
                index = ot_script_index_for_tag(face, list, tags.v[k])
                if index >= 0 {
                    chosen = tags.v[k]
                    found = true
                }
                k += 1
            }
            if index < 0 {
                index = ot_script_index_for_tag(face, list, OT_TAG_DFLT as u32)
                chosen = OT_TAG_DFLT as u32
            }
            if index < 0 {
                index = ot_script_index_for_tag(face, list, OT_TAG_DFLT_LOWER as u32)
                chosen = OT_TAG_DFLT_LOWER as u32
            }
            if index < 0 {
                index = ot_script_index_for_tag(face, list, OT_TAG_LATN as u32)
                chosen = OT_TAG_LATN as u32
            }
            if index >= 0 {
                b.chosen_script[t] = chosen
                b.found_script[t] = found
                b.script_index[t] = index
                var script_off = ot_script_offset(face, t, index)
                if script_off != 0 {
                    b.lang_index[t] = ot_langsys_index_for_tag(face, script_off, OT_TAG_DFLT_LOWER as u32)
                }
            }
        }
        b.feature_variations[t] = ot_select_feature_variation(face, t)
        t += 1
    }
    return b
}

fn ot_map_builder_t.has_feature(*self, u32 tag):bool {
    var t = 0
    for t < 2 {
        if self.script_index[t] >= 0 {
            var sys = ot_langsys(self.face, t, self.script_index[t], self.lang_index[t])
            if sys != 0 {
                var count = ot_u16(self.face, sys + 4)
                var i = 0
                for i < count {
                    var index = ot_u16(self.face, sys + 6 + i * 2)
                    if ot_feature_tag(self.face, t, index) == tag { return true }
                    i += 1
                }
            }
        }
        t += 1
    }
    return false
}

fn ot_map_builder_t.add_feature(*self, u32 tag, int flags, int value):void {
    if tag == 0 { return }
    var info = ot_feature_info_t{tag: tag, seq: self.infos.len(), max_value: value, flags: flags}
    if (flags & OT_F_GLOBAL) != 0 { info.default_value = value }
    info.stage[0] = self.current_stage[0]
    info.stage[1] = self.current_stage[1]
    self.infos.push(info)
}

fn ot_map_builder_t.enable_feature(*self, u32 tag, int flags, int value):void {
    self.add_feature(tag, flags | OT_F_GLOBAL, value)
}

fn ot_map_builder_t.disable_feature(*self, u32 tag):void {
    self.add_feature(tag, OT_F_GLOBAL, 0)
}

fn ot_map_builder_t.add_gsub_pause(*self, int pause):void {
    self.gsub_stages.push(ot_stage_info_t{index: self.current_stage[0], pause: pause})
    self.current_stage[0] += 1
}

fn ot_map_builder_t.add_gpos_pause(*self, int pause):void {
    self.gpos_stages.push(ot_stage_info_t{index: self.current_stage[1], pause: pause})
    self.current_stage[1] += 1
}

fn ot_feature_info_less(ot_feature_info_t a, ot_feature_info_t b):bool {
    if a.tag != b.tag { return a.tag < b.tag }
    return a.seq < b.seq
}

fn ot_map_builder_t.dedup_feature_infos(*self):void {
    var n = self.infos.len()
    if n == 0 { return }
    if !self.is_simple {
        var i = 1
        for i < n {
            var item = self.infos[i]
            var j = i
            for j > 0 && ot_feature_info_less(item, self.infos[j - 1]) {
                self.infos[j] = self.infos[j - 1]
                j -= 1
            }
            self.infos[j] = item
            i += 1
        }
    }
    var j = 0
    var i = 1
    for i < n {
        var fi = self.infos[i]
        if fi.tag != self.infos[j].tag {
            j += 1
            self.infos[j] = fi
        } else {
            var fj = &self.infos[j]
            if (fi.flags & OT_F_GLOBAL) != 0 {
                fj.flags |= OT_F_GLOBAL
                fj.max_value = fi.max_value
                fj.default_value = fi.default_value
            } else {
                if (fj.flags & OT_F_GLOBAL) != 0 { fj.flags = fj.flags ^ OT_F_GLOBAL }
                if fi.max_value > fj.max_value { fj.max_value = fi.max_value }
            }
            fj.flags |= fi.flags & OT_F_HAS_FALLBACK
            if fi.stage[0] < fj.stage[0] { fj.stage[0] = fi.stage[0] }
            if fi.stage[1] < fj.stage[1] { fj.stage[1] = fi.stage[1] }
        }
        i += 1
    }
    frame_vec_truncate_ot(&self.infos, j + 1)
}

fn frame_vec_truncate_ot<T>(ptr<vec<T>> values, int count):void {
    var header = values as anyptr as ptr<vec_t>
    if count < header.length { header.length = count }
}

// The language system's feature index for each info (first in the language
// system's order), per table: -1 when absent.
fn ot_map_builder_t.language_feature_index(*self, int t, u32 tag):int {
    if self.script_index[t] < 0 { return -1 }
    var sys = ot_langsys(self.face, t, self.script_index[t], self.lang_index[t])
    if sys == 0 { return -1 }
    var count = ot_u16(self.face, sys + 4)
    var i = 0
    for i < count {
        var index = ot_u16(self.face, sys + 6 + i * 2)
        if ot_feature_tag(self.face, t, index) == tag { return index }
        i += 1
    }
    return -1
}

fn ot_bits_for(int v):int {
    var n = 0
    for v > 0 {
        n += 1
        v = v >> 1
    }
    return n
}

fn ot_map_builder_t.compile(*self):ot_map_t {
    var mp = ot_map_t{
        features: ot_vec_new(ot_feature_map_t{}),
        gsub_lookups: ot_vec_new(ot_lookup_map_t{}),
        gpos_lookups: ot_vec_new(ot_lookup_map_t{}),
        gsub_stages: ot_vec_new(ot_stage_map_t{}),
        gpos_stages: ot_vec_new(ot_stage_map_t{}),
    }
    [int; 2] required_index = [-1, -1]
    [u32; 2] required_tag = [0, 0]
    var t = 0
    for t < 2 {
        mp.found_script[t] = self.found_script[t]
        mp.chosen_script[t] = self.chosen_script[t]
        mp.feature_variations[t] = self.feature_variations[t]
        if self.script_index[t] >= 0 {
            var sys = ot_langsys(self.face, t, self.script_index[t], self.lang_index[t])
            if sys != 0 {
                var idx = ot_u16(self.face, sys + 2)
                if idx != 0xFFFF && idx >= 0 {
                    var tag = ot_feature_tag(self.face, t, idx)
                    if tag != 0 {
                        required_index[t] = idx
                        required_tag[t] = tag
                    }
                }
            }
        }
        t += 1
    }
    // collect_feature_maps
    [int; 2] required_stage = [0, 0]
    var global_mask = 0x80000000 as u32
    var next_bit = 4
    self.dedup_feature_infos()
    var i = 0
    for i < self.infos.len() {
        var info = self.infos[i]
        i += 1
        var bits_needed = 0
        if !((info.flags & OT_F_GLOBAL) != 0 && info.max_value == 1) {
            bits_needed = ot_bits_for(info.max_value)
            if bits_needed > OT_MAX_BITS { bits_needed = OT_MAX_BITS }
        }
        if info.max_value == 0 || next_bit + bits_needed > OT_GLOBAL_BIT_SHIFT { continue }
        var found = false
        [int; 2] feature_index = [-1, -1]
        t = 0
        for t < 2 {
            if ot_table_base(self.face, t) != 0 {
                if required_index[t] >= 0 && required_tag[t] == info.tag { required_stage[t] = info.stage[t] }
                var idx = self.language_feature_index(t, info.tag)
                if idx >= 0 {
                    feature_index[t] = idx
                    found = true
                }
            }
            t += 1
        }
        if !found && (info.flags & OT_F_GLOBAL_SEARCH) != 0 {
            t = 0
            for t < 2 {
                if ot_table_base(self.face, t) != 0 {
                    var idx = ot_feature_index(self.face, t, info.tag)
                    if idx >= 0 {
                        feature_index[t] = idx
                        found = true
                    }
                }
                t += 1
            }
        }
        if !found && (info.flags & OT_F_HAS_FALLBACK) == 0 { continue }
        var shift = 0
        var mask = 0 as u32
        if (info.flags & OT_F_GLOBAL) != 0 && info.max_value == 1 {
            shift = OT_GLOBAL_BIT_SHIFT
            mask = 0x80000000 as u32
        } else {
            shift = next_bit
            mask = (((1 << (next_bit + bits_needed)) - (1 << next_bit)) & 0xFFFFFFFF) as u32
            next_bit += bits_needed
            global_mask = global_mask | (((info.default_value << shift) & 0xFFFFFFFF) as u32 & mask)
        }
        var fm = ot_feature_map_t{
            tag: info.tag,
            shift: shift,
            mask: mask,
            one_mask: ((1 << shift) & 0xFFFFFFFF) as u32 & mask,
            needs_fallback: !found,
            is_global: (info.flags & OT_F_GLOBAL) != 0,
            auto_zwnj: (info.flags & OT_F_MANUAL_ZWNJ) == 0,
            auto_zwj: (info.flags & OT_F_MANUAL_ZWJ) == 0,
            random: (info.flags & OT_F_RANDOM) != 0,
            per_syllable: (info.flags & OT_F_PER_SYLLABLE) != 0,
        }
        fm.index[0] = feature_index[0]
        fm.index[1] = feature_index[1]
        fm.stage[0] = info.stage[0]
        fm.stage[1] = info.stage[1]
        mp.features.push(fm)
    }
    if self.is_simple {
        var n = mp.features.len()
        var a = 1
        for a < n {
            var item = mp.features[a]
            var b = a
            for b > 0 && item.tag < mp.features[b - 1].tag {
                mp.features[b] = mp.features[b - 1]
                b -= 1
            }
            mp.features[b] = item
            a += 1
        }
    }
    mp.global_mask = global_mask
    self.add_gsub_pause(0)
    self.add_gpos_pause(0)
    self.collect_lookup_stages(&mp, 0, required_index[0], required_stage[0])
    self.collect_lookup_stages(&mp, 1, required_index[1], required_stage[1])
    return mp
}

type ot_merged_lookup_t = struct {
    int position
    u32 mask
    bool auto_zwnj
    bool auto_zwj
}

fn ot_lookup_map_less(ot_lookup_map_t a, ot_lookup_map_t b):bool {
    if a.index != b.index { return a.index < b.index }
    if a.auto_zwnj != b.auto_zwnj { return !a.auto_zwnj }
    if a.auto_zwj != b.auto_zwj { return !a.auto_zwj }
    if a.random != b.random { return !a.random }
    if a.mask != b.mask { return a.mask < b.mask }
    if a.per_syllable != b.per_syllable { return !a.per_syllable }
    return false
}

fn ot_map_builder_t.add_lookups(*self, ptr<vec<ot_lookup_map_t>> lookups, vec<ot_merged_lookup_t> merged, int stage_start, int t, int feature_index, u32 mask, bool auto_zwnj, bool auto_zwj, bool random, bool per_syllable):void {
    var feature = 0
    if self.feature_variations[t] >= 0 {
        feature = ot_feature_substitution(self.face, t, self.feature_variations[t], feature_index)
    }
    if feature == 0 { feature = ot_feature_offset(self.face, t, feature_index) }
    if feature == 0 { return }
    var count = ot_u16(self.face, feature + 2)
    var k = 0
    for k < count {
        var index = ot_u16(self.face, feature + 4 + k * 2)
        k += 1
        if index < 0 || index >= merged.len() { continue }
        var lookup = ot_lookup_map_t{index: index, auto_zwnj: auto_zwnj, auto_zwj: auto_zwj, random: random, mask: mask, per_syllable: per_syllable}
        var m = &merged[index]
        if m.position >= stage_start && m.position < (*lookups).len() {
            var first = &(*lookups)[m.position]
            if ot_lookup_map_less(lookup, *first) { *first = lookup }
            m.mask = m.mask | mask
            m.auto_zwnj = m.auto_zwnj && auto_zwnj
            m.auto_zwj = m.auto_zwj && auto_zwj
        } else {
            *m = ot_merged_lookup_t{position: (*lookups).len(), mask: mask, auto_zwnj: auto_zwnj, auto_zwj: auto_zwj}
            (*lookups).push(lookup)
        }
    }
}

fn ot_map_builder_t.collect_lookup_stages(*self, ptr<ot_map_t> mp, int t, int required_index, int required_stage):void {
    var lookups = &mp.gsub_lookups
    var stages = &mp.gsub_stages
    var stage_infos = self.gsub_stages
    if t == 1 {
        lookups = &mp.gpos_lookups
        stages = &mp.gpos_stages
        stage_infos = self.gpos_stages
    }
    var lookup_count = ot_lookup_count(self.face, t)
    var merged = vec<ot_merged_lookup_t>.alloc(&ac.heap, ot_merged_lookup_t{position: -1, auto_zwnj: true, auto_zwj: true}, lookup_count)
    var stage_start = 0
    var stage_index = 0
    var stage = 0
    for stage < self.current_stage[t] {
        if required_index >= 0 && required_stage == stage {
            self.add_lookups(lookups, merged, stage_start, t, required_index, 0x80000000 as u32, true, true, false, false)
        }
        var f = 0
        for f < mp.features.len() {
            var feature = mp.features[f]
            if feature.index[t] >= 0 && feature.stage[t] == stage {
                self.add_lookups(lookups, merged, stage_start, t, feature.index[t], feature.mask, feature.auto_zwnj, feature.auto_zwj, feature.random, feature.per_syllable)
            }
            f += 1
        }
        // finish_stage
        var end = (*lookups).len()
        var k = stage_start
        for k < end {
            var l = &(*lookups)[k]
            var m = merged[l.index]
            l.mask = m.mask
            l.auto_zwnj = m.auto_zwnj
            l.auto_zwj = m.auto_zwj
            k += 1
        }
        k = stage_start + 1
        for k < end {
            var item = (*lookups)[k]
            var j = k
            for j > stage_start && ot_lookup_map_less(item, (*lookups)[j - 1]) {
                (*lookups)[j] = (*lookups)[j - 1]
                j -= 1
            }
            (*lookups)[j] = item
            k += 1
        }
        stage_start = end
        if stage_index < stage_infos.len() && stage_infos[stage_index].index == stage {
            (*stages).push(ot_stage_map_t{last_lookup: end, pause: stage_infos[stage_index].pause})
            stage_index += 1
        }
        stage += 1
    }
    merged.deinit()
}

fn ot_map_t.find(*self, u32 tag):int {
    var low = 0
    var high = self.features.len()
    for low < high {
        var middle = (low + high) / 2
        var t = self.features[middle].tag
        if t < tag {
            low = middle + 1
        } else if t > tag {
            high = middle
        } else {
            return middle
        }
    }
    return -1
}

fn ot_map_t.get_mask(*self, u32 tag):u32 {
    var i = self.find(tag)
    if i < 0 { return 0 }
    return self.features[i].mask
}

fn ot_map_t.get_1_mask(*self, u32 tag):u32 {
    var i = self.find(tag)
    if i < 0 { return 0 }
    return self.features[i].one_mask
}

fn ot_map_t.needs_fallback(*self, u32 tag):bool {
    var i = self.find(tag)
    return i >= 0 && self.features[i].needs_fallback
}

fn ot_map_t.feature_index(*self, int t, u32 tag):int {
    var i = self.find(tag)
    if i < 0 { return -1 }
    return self.features[i].index[t]
}

fn ot_map_t.deinit(*self):void {
    self.features.deinit()
    self.gsub_lookups.deinit()
    self.gpos_lookups.deinit()
    self.gsub_stages.deinit()
    self.gpos_stages.deinit()
}

fn ot_map_builder_t.deinit(*self):void {
    self.infos.deinit()
    self.gsub_stages.deinit()
    self.gpos_stages.deinit()
}
