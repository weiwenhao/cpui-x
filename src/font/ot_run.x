mod font

import allocator as ac
import libc

// cpui-render text/shaper.rs Shaper::shape over the ported harfrust engine (ot_*.x): plans
// kept by Settings (PLANS = 256, all dropped when full), the text pushed as characters with
// their byte offsets, REMOVE_DEFAULT_IGNORABLES, and the `trak` tracking a lone space gets
// taken off the first glyph of every cluster again.

// unicode::is_complex: the scripts whose characters shape with their neighbours.
[u32; 108] ot_complex_scripts = [0x41646C6D, 0x41686F6D, 0x41726162, 0x42616C69, 0x4261746B, 0x42656E67, 0x42657266, 0x42686B73, 0x42726168, 0x42756769, 0x42756864, 0x43616B6D, 0x4368616D, 0x43687273, 0x43706D6E, 0x44657661, 0x4469616B, 0x446F6772, 0x4475706C, 0x45677970, 0x456C796D, 0x47617261, 0x4772616E, 0x47756A72, 0x476F6E67, 0x47757275, 0x47756B68, 0x526F6867, 0x48616E67, 0x48616E6F, 0x48656272, 0x4A617661, 0x4A757263, 0x4B746869, 0x4B6E6461, 0x4B617769, 0x4B616C69, 0x4B686172, 0x4B697473, 0x4B686D72, 0x4B686F6A, 0x53696E64, 0x4B726169, 0x4C616F6F, 0x4C657063, 0x4C696D62, 0x4D61686A, 0x4D616B61, 0x4D6C796D, 0x4D616E64, 0x4D616E69, 0x4D617263, 0x476F6E6D, 0x4D656466, 0x4D746569, 0x506C7264, 0x4D6F6469, 0x4D6F6E67, 0x4D756C74, 0x4D796D72, 0x4E61676D, 0x4E616E64, 0x4E657761, 0x4E6B6F6F, 0x486D6E70, 0x536F676F, 0x4F756772, 0x4F6E616F, 0x4F727961, 0x486D6E67, 0x50686167, 0x5063756E, 0x50686C70, 0x526A6E67, 0x53617572, 0x5365616C, 0x53687264, 0x53696464, 0x53696474, 0x53696E68, 0x536F6764, 0x536F796F, 0x53756E64, 0x53756E75, 0x53796C6F, 0x53797263, 0x54676C67, 0x54616762, 0x54616C65, 0x4C616E61, 0x54617674, 0x5461796F, 0x54616B72, 0x54616D6C, 0x546E7361, 0x54656C75, 0x54686169, 0x54696274, 0x54666E67, 0x54697268, 0x546F6472, 0x546F6C73, 0x546F746F, 0x54757467, 0x56697468, 0x5763686F, 0x59657A69, 0x5A616E62]

pub fn ot_script_is_complex(u32 script):bool {
    var i = 0
    for i < 108 {
        if ot_complex_scripts[i] == script { return true }
        i += 1
    }
    return false
}

// unicode::is_shared
pub fn ot_script_is_shared(u32 script):bool {
    return script == (OT_SCRIPT_COMMON as u32) || script == (OT_SCRIPT_INHERITED as u32)
}

// unicode::script
pub fn text_script_of(int c):u32 { return ot_script(c) }

// A plan's script as an ISO 15924 tag: 0 and DFLT are Common; an OpenType tag such as 'latn'
// or 'lao ' becomes its ISO one ('Latn', 'Laoo'), as hb_ot_old_tag_to_script does.
pub fn ot_script_iso(int s):u32 {
    if s == 0 || (s as u32) == font_sfnt_make_tag('DFLT') { return OT_SCRIPT_COMMON as u32 }
    var t = s as u32
    var a = ((t >> 24) & 0xFF) as int
    var b = ((t >> 16) & 0xFF) as int
    var c = ((t >> 8) & 0xFF) as int
    var d = (t & 0xFF) as int
    if a >= 97 && a <= 122 { a -= 32 }
    if c == 32 { c = b }
    if d == 32 { d = c }
    return ot_tag(a, b, c, d)
}

// A frame that shows some numbers does not look for how the font moves them beside others; one that counts on does.
const SHAPES_ALONE_ASKS = 100

type ot_cached_plan_t = struct {
    anyptr data
    int face_offset
    int data_len
    shaper_settings_t settings
    ot_plan_t plan
    // shaper.rs tracking: in 64ths of a font unit.
    int tracked
    // What ot_font_t.kept has of the face at `coords`.
    font_coords_t coords
    vec<ot_kept_t> kept
    // Of the characters up to '?' a bit for each asked about by shapes_alone, and for each of those that no lookup of the
    // plan starts at. `beside` are the glyphs of them all, and `asks` counts until it is worth the time to find out.
    int asks
    u64 asked
    u64 alone
    font_digest_t beside
}

// Whether no lookup of the plan starts at `glyph` when only glyphs of `beside` stand beside it: it is neither replaced nor
// moved then. Those left out are of features that are asked for around a fraction slash only.
fn ot_plan_t.leaves(*self, font_sfnt_t face, int glyph, font_digest_t beside):bool {
    if self.shaper != OT_SHAPER_DEFAULT || self.apply_morx || self.apply_kerx || self.apply_kern { return false }
    for table in 0..2 {
        var lookups = &self.map.gsub_lookups
        if table == 1 { lookups = &self.map.gpos_lookups }
        for i in 0..(*lookups).len() {
            if ((*lookups)[i].mask & self.map.global_mask) == 0 { continue }
            var scratch = font_lookup_t{}
            var lookup = font_lookup_get(face, table == 0, (*lookups)[i].index, &scratch)
            if lookup == null || lookup.count == 0 { continue }
            if lookup.subtables.len() == 0 { return false }
            if !lookup.digest.may_have(glyph) || !lookup.seconds_of(face).intersects(beside) { continue }
            for k in 0..lookup.count {
                var sub = &lookup.subtables[k]
                if sub.kind != 0 && sub.digest.may_have(glyph) && sub.index(face.data, lookup.limit, glyph) >= 0 { return false }
            }
        }
    }
    return true
}

// The kept advances and glyphs, emptied when they were of other coordinates.
fn ot_cached_plan_t.kept_at(*self, ptr<font_coords_t> coords):ptr<ot_kept_t> {
    if self.kept.len() == 0 {
        self.kept = vec<ot_kept_t>.alloc(&ac.heap, ot_kept_t{}, OT_KEPT * 2)
        self.coords = *coords
    } else if libc.memcmp(&self.coords as anyptr, coords as anyptr, @sizeof(font_coords_t) as u64) != 0 {
        libc.memset(&self.kept[0] as anyptr, 0, (OT_KEPT * 2 * @sizeof(ot_kept_t)) as u64)
        self.coords = *coords
    }
    return &self.kept[0]
}

pub type ot_shaper_t = struct {
    vec<ot_cached_plan_t> plans
    ot_engine_t engine
}

fn ot_shaper_new():ot_shaper_t {
    return ot_shaper_t{plans: vec<ot_cached_plan_t>.alloc(&ac.heap, ot_cached_plan_t{}, 0), engine: ot_engine_new()}
}

fn ot_shaper_t.drop_plans(*self):void {
    var i = 0
    for i < self.plans.len() {
        self.plans[i].plan.deinit()
        self.plans[i].settings.features.deinit()
        self.plans[i].kept.deinit()
        i += 1
    }
    self.plans.deinit()
    self.plans = vec<ot_cached_plan_t>.alloc(&ac.heap, ot_cached_plan_t{}, 0)
}

// Shaper::shape's features: liga and calt with ligatures, kern, tnum, then the app's.
fn ot_settings_features(shaper_settings_t settings):vec<ot_user_feature_t> {
    var list = vec<ot_user_feature_t>.alloc(&ac.heap, ot_user_feature_t{}, 0)
    var lig = 0 as u32
    if settings.ligatures { lig = 1 as u32 }
    var kern = 0 as u32
    if settings.kerning { kern = 1 as u32 }
    list.push(ot_user_feature_t{tag: font_sfnt_make_tag('liga'), value: lig})
    list.push(ot_user_feature_t{tag: font_sfnt_make_tag('calt'), value: lig})
    list.push(ot_user_feature_t{tag: font_sfnt_make_tag('kern'), value: kern})
    if settings.tabular { list.push(ot_user_feature_t{tag: font_sfnt_make_tag('tnum'), value: 1 as u32}) }
    if (settings.features as anyptr) != null {
        var i = 0
        for i < settings.features.len() {
            list.push(ot_user_feature_t{tag: settings.features[i].tag, value: settings.features[i].value})
            i += 1
        }
    }
    return list
}

fn ot_copy_features(vec<font_feature_t> features):vec<font_feature_t> {
    var copy = vec<font_feature_t>.alloc(&ac.heap, font_feature_t{}, 0)
    if (features as anyptr) == null { return copy }
    var i = 0
    for i < features.len() {
        copy.push(features[i])
        i += 1
    }
    return copy
}

fn ot_settings_direction(shaper_settings_t settings):int {
    if settings.rtl { return OT_DIR_RTL }
    return OT_DIR_LTR
}

// Loads the buffer with `cps` at byte offsets `clusters` for `plan`.
fn ot_shaper_t.load(*self, ptr<ot_cached_plan_t> entry, vec<int> cps, vec<u32> clusters):void {
    var buffer = &self.engine.buffer
    buffer.clear()
    var i = 0
    for i < cps.len() {
        buffer.push(cps[i], clusters[i] as int)
        i += 1
    }
    buffer.direction = entry.plan.direction
    buffer.script = entry.plan.script
}

// shaper.rs tracking: what shaping a lone space adds to its advance, with a `trak` table.
fn ot_shaper_t.tracking(*self, ptr<ot_cached_plan_t> entry, ptr<ot_font_t> font):int {
    if font.face.trak_off <= 0 { return 0 }
    var cps = vec<int>.alloc(&ac.heap, 32, 1)
    var clusters = vec<u32>.alloc(&ac.heap, 0 as u32, 1)
    self.load(entry, cps, clusters)
    cps.deinit()
    clusters.deinit()
    ot_shape(&entry.plan, font, &self.engine)
    var buffer = &self.engine.buffer
    if buffer.len == 0 { return 0 }
    var own = font.h_advance(buffer.info[0].glyph as int)
    return (buffer.pos[0].x_advance as int) - own
}

// Shaper::shape of the characters `cps` at byte offsets `clusters` (logical order) with the
// face of `settings.slot` at its optical size: the glyphs in harfrust's order (left to right),
// each with its cluster and the first character of it, advances and offsets in 64ths of a font
// unit, the tracking taken off the first glyph of each cluster.
pub fn font_system_t.shape_text(*self, shaper_settings_t settings, vec<int> cps, vec<u32> clusters):font_system_shaping_t {
    var res = font_system_shaping_t{
        ok: false,
        infos: vec<shaper_glyph_info_t>.alloc(&ac.heap, shaper_glyph_info_t{}, 0),
        positions: vec<shaper_glyph_position_t>.alloc(&ac.heap, shaper_glyph_position_t{}, 0),
    }
    res.ok = self.shape_text_into(settings, cps, clusters, &res.infos, &res.positions)
    return res
}

// The plan kept for `settings` of a face, or null.
fn ot_shaper_t.plan_of(*self, font_sfnt_t sfnt, shaper_settings_t settings):ptr<ot_cached_plan_t> {
    var i = 0
    for i < self.plans.len() {
        var p = &self.plans[i]
        if p.data == sfnt.data && p.face_offset == sfnt.face_offset && p.data_len == sfnt.len && shaper_settings_eq(p.settings, settings) { return p }
        i += 1
    }
    return null
}

// Whether each of the `count` characters, all between ' ' and '@', is shaped beside others as it is alone. False too when
// nothing was shaped with `settings` yet.
pub fn font_system_t.shapes_alone(*self, shaper_settings_t settings, ptr<text_simple_char_t> chars, int count):bool {
    var sid = settings.slot as int
    if sid < 0 || sid >= self.slots.len() || !self.slots[sid].has_loaded || self.shaper.len() == 0 { return false }
    var sfnt = self.slots[sid].sfnt
    sfnt.layout = &self.slots[sid].layout
    var entry = self.shaper[0].plan_of(sfnt, settings)
    if entry == null { return false }
    if entry.asks < SHAPES_ALONE_ASKS {
        entry.asks += 1
        return false
    }
    for i in 0..count {
        var own = text_simple_at(chars, i)
        var bit = (1 as u64) << (own.c as u64)
        if (entry.asked & bit) == 0 {
            if entry.asked == 0 {
                for c in 33..64 { entry.beside.include(font_sfnt_glyph(sfnt, c) as int) }
            }
            entry.asked = entry.asked | bit
            if entry.plan.leaves(sfnt, own.glyph as int, entry.beside) { entry.alone = entry.alone | bit }
        }
        if (entry.alone & bit) == 0 { return false }
    }
    return true
}

// shape_text, its glyphs appended to `infos` and `positions`.
pub fn font_system_t.shape_text_into(*self, shaper_settings_t settings, vec<int> cps, vec<u32> clusters, ptr<vec<shaper_glyph_info_t>> infos, ptr<vec<shaper_glyph_position_t>> positions):bool {
    var sid = settings.slot as int
    if sid < 0 || sid >= self.slots.len() || !self.slots[sid].has_loaded || self.shaper.len() == 0 { return false }
    var sfnt = self.slots[sid].sfnt
    sfnt.layout = &self.slots[sid].layout
    // shaper.rs shapes `face.at(settings.optical)`.
    var coords = self.coords_at(settings.slot, settings.optical)
    if coords.count > 0 { sfnt.coords = &coords as anyptr } else { sfnt.coords = null }
    var state = &self.shaper[0]
    var entry = state.plan_of(sfnt, settings)
    var font = ot_font_new(sfnt, coords)
    if entry == null {
        if state.plans.len() >= shaper_plan_entries() { state.drop_plans() }
        var features = ot_settings_features(settings)
        var plan = ot_plan_new(sfnt, ot_settings_direction(settings), ot_script_iso(settings.script), features)
        features.deinit()
        var key = settings
        key.features = ot_copy_features(settings.features)
        state.plans.push(ot_cached_plan_t{data: sfnt.data, face_offset: sfnt.face_offset, data_len: sfnt.len, settings: key, plan: plan})
        entry = &state.plans[state.plans.len() - 1]
        entry.tracked = state.tracking(entry, &font)
    }
    if cps.len() == 0 { return true }
    font.kept = entry.kept_at(&coords)
    state.load(entry, cps, clusters)
    ot_shape(&entry.plan, &font, &state.engine)
    var buffer = &state.engine.buffer
    var tracked = entry.tracked
    var k = 0
    for k < buffer.len {
        var info = &buffer.info[k]
        var pos = &buffer.pos[k]
        var advance = pos.x_advance as int
        if k == 0 || buffer.info[k - 1].cluster != info.cluster { advance -= tracked }
        // The character the cluster starts with.
        var lo = 0
        var hi = clusters.len()
        for lo < hi {
            var mid = (lo + hi) / 2
            if clusters[mid] < info.cluster { lo = mid + 1 } else { hi = mid }
        }
        var cp = 0
        if lo < cps.len() { cp = cps[lo] }
        infos.push(shaper_glyph_info_t{id: info.glyph as u16, cluster: info.cluster, codepoint: cp})
        positions.push(shaper_glyph_position_t{advance: advance as i32, x_offset: pos.x_offset, y_offset: pos.y_offset})
        k += 1
    }
    return true
}

// shape_text of glyph infos that carry their characters and own byte offsets.
pub fn font_system_t.shape_infos(self, shaper_settings_t settings, vec<shaper_glyph_info_t> infos):font_system_shaping_t {
    var cps = vec<int>.alloc(&ac.heap, 0, infos.len())
    var clusters = vec<u32>.alloc(&ac.heap, 0 as u32, infos.len())
    var i = 0
    for i < infos.len() {
        cps[i] = infos[i].codepoint
        clusters[i] = infos[i].cluster
        i += 1
    }
    var res = self.shape_text(settings, cps, clusters)
    cps.deinit()
    clusters.deinit()
    return res
}
