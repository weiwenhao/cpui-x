mod render

import allocator as ac

// The shaping pipeline, ported from harfrust 0.16.2 src/shape.rs,
// src/normalize.rs, src/fallback.rs, src/aat/trak.rs, src/aat/kern.rs (simple
// subtables) and src/ot/layout.rs (apply_layout_table). Buffer flags are fixed
// to what cpui's Shaper sets: REMOVE_DEFAULT_IGNORABLES, no text context.

// --- the font ---------------------------------------------------------------------

type ot_font_t = struct {
    font_sfnt_t face
    font_coords_t coords
    int upem
    int cmap14
    // OT_KEPT advances at these coordinates and as many glyphs of characters, or null.
    ptr<ot_kept_t> kept
}

// What was read for the glyph or the character `key - 1`; 0 marks a free one.
type ot_kept_t = struct {
    i32 key
    i32 value
}

const OT_KEPT = 256

type ot_extents_t = struct {
    bool ok
    int x_bearing
    int y_bearing
    int width
    int height
}

fn ot_font_new(font_sfnt_t face, font_coords_t coords):ot_font_t {
    var f = ot_font_t{face: face, coords: coords, upem: face.units_per_em}
    if f.upem <= 0 { f.upem = 1000 }
    // The format 14 subtable (Unicode, variation sequences), if any.
    var cmap = face.cmap_table_off
    if cmap > 0 {
        var count = ot_u16(face, cmap + 2)
        var i = 0
        for i < count {
            var rec = cmap + 4 + 8 * i
            if ot_u16(face, rec) == 0 && ot_u16(face, rec + 2) == 5 {
                var off = ot_u32(face, rec + 4)
                if off > 0 && ot_u16(face, cmap + off) == 14 { f.cmap14 = cmap + off }
            }
            i += 1
        }
    }
    return f
}

// The glyph cmap maps cp to, or -1.
fn ot_font_t.nominal(*self, int cp):int {
    if (self.kept as anyptr) == null || cp < 0 || cp > 0x10FFFF { return self.nominal_read(cp) }
    var kept = self.kept_at(OT_KEPT + (cp & (OT_KEPT - 1)))
    if kept.key as int == cp + 1 { return kept.value as int }
    var g = self.nominal_read(cp)
    kept.key = (cp + 1) as i32
    kept.value = g as i32
    return g
}

fn ot_font_t.nominal_read(*self, int cp):int {
    var g = font_sfnt_glyph(self.face, cp) as int
    if g <= 0 { return -1 }
    return g
}

fn ot_font_t.kept_at(*self, int i):ptr<ot_kept_t> {
    return (self.kept as anyptr as int + i * @sizeof(ot_kept_t)) as anyptr as ptr<ot_kept_t>
}

fn ot_u24(font_sfnt_t face, int off):int {
    var a = ot_u16(face, off)
    var b = font_sfnt_u8(face.data, face.len, off + 2)
    if a < 0 || b < 0 { return -1 }
    return (a << 8) | b
}

// The glyph for cp followed by the variation selector vs, or -1.
fn ot_font_t.variation(*self, int cp, int vs):int {
    var table = self.cmap14
    if table <= 0 { return -1 }
    var face = self.face
    var count = ot_u32(face, table + 6)
    var lo = 0
    var hi = count
    var rec = -1
    for lo < hi {
        var mid = (lo + hi) / 2
        var at = table + 10 + 11 * mid
        var sel = ot_u24(face, at)
        if sel < 0 { return -1 }
        if sel == vs {
            rec = at
            break
        }
        if sel < vs { lo = mid + 1 } else { hi = mid }
    }
    if rec < 0 { return -1 }
    var default_off = ot_u32(face, rec + 3)
    if default_off > 0 {
        var d = table + default_off
        var n = ot_u32(face, d)
        var a = 0
        var b = n
        for a < b {
            var mid = (a + b) / 2
            var at = d + 4 + 4 * mid
            var start = ot_u24(face, at)
            var extra = font_sfnt_u8(face.data, face.len, at + 3)
            if start < 0 || extra < 0 { break }
            if cp < start {
                b = mid
            } else if cp > start + extra {
                a = mid + 1
            } else {
                return self.nominal(cp)
            }
        }
    }
    var non_default_off = ot_u32(face, rec + 7)
    if non_default_off > 0 {
        var d = table + non_default_off
        var n = ot_u32(face, d)
        var a = 0
        var b = n
        for a < b {
            var mid = (a + b) / 2
            var at = d + 4 + 5 * mid
            var u = ot_u24(face, at)
            if u < 0 { break }
            if cp < u {
                b = mid
            } else if cp > u {
                a = mid + 1
            } else {
                var g = ot_u16(face, at + 3)
                if g < 0 { return -1 }
                return g
            }
        }
    }
    return -1
}

fn ot_font_t.h_advance(*self, int glyph):int {
    if (self.kept as anyptr) == null { return self.h_advance_read(glyph) }
    var kept = self.kept_at(glyph & (OT_KEPT - 1))
    if kept.key as int == glyph + 1 { return kept.value as int }
    var a = self.h_advance_read(glyph)
    if a > 0x7fffffff { return a }
    kept.key = (glyph + 1) as i32
    kept.value = a as i32
    return a
}

fn ot_font_t.h_advance_read(*self, int glyph):int {
    var a = font_var_advance64(self.face, glyph as u16, self.coords)
    if a < 0 { a = 0 }
    return a
}

// The ink box of glyph from its glyf header, times 64; harfrust's height is
// negative (y up).
fn ot_font_t.extents(*self, int glyph):ot_extents_t {
    var f = self.face
    if f.glyf_off <= 0 { return ot_extents_t{} }
    var a = font_sfnt_loca(f, glyph)
    var b = font_sfnt_loca(f, glyph + 1)
    if a < 0 || b < 0 || b < a { return ot_extents_t{} }
    if a == b { return ot_extents_t{ok: true} }
    if b - a < 10 { return ot_extents_t{} }
    var base = f.glyf_off + a
    var x_min = font_sfnt_i16(f.data, f.len, base + 2)
    var y_min = font_sfnt_i16(f.data, f.len, base + 4)
    var x_max = font_sfnt_i16(f.data, f.len, base + 6)
    var y_max = font_sfnt_i16(f.data, f.len, base + 8)
    return ot_extents_t{ok: true, x_bearing: x_min * 64, y_bearing: y_max * 64, width: (x_max - x_min) * 64, height: (y_min - y_max) * 64}
}

// --- the engine ----------------------------------------------------------------------

type ot_engine_t = struct {
    ot_buffer_t buffer
    ot_apply_t apply
}

fn ot_engine_new():ot_engine_t {
    return ot_engine_t{buffer: ot_buffer_new(), apply: ot_apply_new()}
}

type ot_shape_ctx_t = struct {
    ptr<ot_plan_t> plan
    ptr<ot_font_t> font
    ptr<ot_buffer_t> buffer
    ptr<ot_apply_t> apply
    int target_direction
}

// Shapes the buffer's text (codepoints with clusters, direction and script
// set) with plan in font.
fn ot_shape(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_engine_t> engine):void {
    var buffer = &engine.buffer
    if buffer.len == 0 { return }
    buffer.enter()
    var c = ot_shape_ctx_t{plan: plan, font: font, buffer: buffer, apply: &engine.apply, target_direction: buffer.direction}
    c.shape_internal()
    buffer.leave()
}

fn ot_shape_ctx_t.shape_internal(*self):void {
    var buffer = self.buffer
    self.set_unicode_props(self.plan.map.global_mask)
    ot_form_clusters(buffer)
    ot_ensure_native_direction(buffer)
    var shaper = self.plan.shaper
    if shaper == OT_SHAPER_THAI { ot_thai_preprocess_text(self.plan, self.font, buffer) }
    if shaper == OT_SHAPER_HANGUL { ot_hangul_preprocess_text(self.plan, self.font, buffer) }
    if shaper == OT_SHAPER_INDIC { ot_indic_preprocess_text(self.plan, self.font, buffer) }
    if shaper == OT_SHAPER_USE { ot_use_preprocess_text(self.plan, self.font, buffer) }
    self.substitute_pre()
    self.position()
    self.substitute_post()
    buffer.direction = self.target_direction
}

fn ot_shape_ctx_t.set_unicode_props(*self, u32 global_mask):void {
    var buffer = self.buffer
    var len = buffer.len
    var i = 0
    for i < len {
        var info = &buffer.info[i]
        info.mask = global_mask
        info.init_unicode_props(&buffer.scratch_flags)
        var u = info.glyph as int
        if u < 0x80 {
            i += 1
            continue
        }
        var gc = info.gc()
        if gc == OT_GC_LL || gc == OT_GC_LU || gc == OT_GC_LT || gc == OT_GC_LO || gc == OT_GC_ZS {
            i += 1
            continue
        }
        if gc == OT_GC_SK && u >= 0x1F3FB && u <= 0x1F3FF {
            info.set_continuation(&buffer.scratch_flags)
        } else if i != 0 && u >= 0x1F1E6 && u <= 0x1F1FF {
            var prev = &buffer.info[i - 1]
            var p = prev.glyph as int
            if p >= 0x1F1E6 && p <= 0x1F1FF && !prev.is_continuation() { info.set_continuation(&buffer.scratch_flags) }
        } else if info.is_zwj() {
            info.set_continuation(&buffer.scratch_flags)
            if i + 1 < len {
                var next = &buffer.info[i + 1]
                if ot_is_ext_pict(next.glyph as int) {
                    next.mask = global_mask
                    next.init_unicode_props(&buffer.scratch_flags)
                    next.set_continuation(&buffer.scratch_flags)
                    i += 1
                }
            }
        } else if (u >= 0xFF9E && u <= 0xFF9F) || (u >= 0xE0020 && u <= 0xE007F) {
            info.set_continuation(&buffer.scratch_flags)
        } else if u == 0x2044 {
            buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_FRACTION_SLASH as u32)
        }
        i += 1
    }
}

fn ot_form_clusters(ptr<ot_buffer_t> buffer):void {
    if (buffer.scratch_flags & (OT_SCRATCH_CONTINUATIONS as u32)) == 0 { return }
    var start = 0
    for start < buffer.len {
        var end = buffer.group_end(start, OT_GROUP_GRAPHEME)
        if end - start >= 2 { buffer.merge_clusters(start, end) }
        start = end
    }
}

fn ot_ensure_native_direction(ptr<ot_buffer_t> buffer):void {
    var dir = buffer.direction
    var hor = OT_DIR_LTR
    if buffer.script != 0 { hor = ot_script_direction(buffer.script) }
    if hor == OT_DIR_RTL && dir == OT_DIR_LTR {
        var found_number = false
        var found_letter = false
        var found_ri = false
        var i = 0
        for i < buffer.len {
            var info = &buffer.info[i]
            var gc = info.gc()
            var u = info.glyph as int
            if gc == OT_GC_ND {
                found_number = true
            } else if ot_gc_is_letter(gc) {
                found_letter = true
                break
            } else if u >= 0x1F1E6 && u <= 0x1F1FF {
                found_ri = true
            }
            i += 1
        }
        if (found_number || found_ri) && !found_letter { hor = OT_DIR_LTR }
    }
    if (ot_dir_is_horizontal(dir) && dir != hor && hor != OT_DIR_INVALID) || (!ot_dir_is_horizontal(dir) && dir != OT_DIR_TTB) {
        buffer.reverse_groups(OT_GROUP_GRAPHEME, false)
        buffer.direction = ot_dir_reverse(buffer.direction)
    }
}

// --- substitution ------------------------------------------------------------------

fn ot_shape_ctx_t.substitute_pre(*self):void {
    self.substitute_default()
    self.substitute_plan()
    if self.plan.apply_morx && self.plan.apply_gpos { self.remove_deleted_glyphs() }
}

// aat/layout.rs remove_deleted_glyphs.
fn ot_shape_ctx_t.remove_deleted_glyphs(*self):void {
    var buffer = self.buffer
    if (buffer.scratch_flags & (OT_SCRATCH_AAT_HAS_DELETED as u32)) != 0 {
        buffer.delete_glyphs_inplace(OT_DELETE_AAT_DELETED)
    }
}

fn ot_shape_ctx_t.substitute_default(*self):void {
    self.rotate_chars()
    ot_normalize(self.plan, self.font, self.buffer)
    self.setup_masks()
    if self.plan.fallback_mark_positioning { ot_recategorize_marks(self.buffer) }
    var buffer = self.buffer
    var i = 0
    for i < buffer.len {
        buffer.info[i].glyph = buffer.info[i].glyph_index
        i += 1
    }
}

fn ot_shape_ctx_t.rotate_chars(*self):void {
    if !ot_dir_is_backward(self.target_direction) { return }
    var buffer = self.buffer
    var rtlm_mask = self.plan.rtlm_mask
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        var c = ot_mirror(info.glyph as int)
        if c != 0 && self.font.nominal(c) >= 0 {
            info.glyph = c as u32
        } else {
            info.mask = info.mask | rtlm_mask
        }
        i += 1
    }
}

fn ot_shape_ctx_t.setup_masks(*self):void {
    self.setup_masks_fraction()
    var shaper = self.plan.shaper
    if shaper == OT_SHAPER_ARABIC { ot_arabic_setup_masks(self.plan, self.buffer) }
    if shaper == OT_SHAPER_HANGUL { ot_hangul_setup_masks(self.plan, self.buffer) }
    if shaper == OT_SHAPER_INDIC { ot_indic_setup_masks(self.plan, self.buffer) }
    if shaper == OT_SHAPER_KHMER { ot_khmer_setup_masks(self.plan, self.buffer) }
    if shaper == OT_SHAPER_MYANMAR { ot_myanmar_setup_masks(self.plan, self.buffer) }
    if shaper == OT_SHAPER_USE { ot_use_setup_masks(self.plan, self.buffer) }
    // Every feature cpui passes is global, so no ranged masks follow.
}

fn ot_shape_ctx_t.setup_masks_fraction(*self):void {
    var buffer = self.buffer
    var plan = self.plan
    if (buffer.scratch_flags & (OT_SCRATCH_FRACTION_SLASH as u32)) == 0 || !plan.has_frac { return }
    var pre_mask = plan.numr_mask | plan.frac_mask
    var post_mask = plan.frac_mask | plan.dnom_mask
    if ot_dir_is_backward(buffer.direction) {
        pre_mask = plan.frac_mask | plan.dnom_mask
        post_mask = plan.numr_mask | plan.frac_mask
    }
    var len = buffer.len
    var i = 0
    for i < len {
        if buffer.info[i].glyph == 0x2044 {
            var start = i
            for start > 0 && buffer.info[start - 1].gc() == OT_GC_ND {
                start -= 1
            }
            var end = i + 1
            for end < len && buffer.info[end].gc() == OT_GC_ND {
                end += 1
            }
            if start == i || end == i + 1 {
                i += 1
                continue
            }
            var k = start
            for k < i {
                buffer.info[k].mask = buffer.info[k].mask | pre_mask
                k += 1
            }
            buffer.info[i].mask = buffer.info[i].mask | plan.frac_mask
            k = i + 1
            for k < end {
                buffer.info[k].mask = buffer.info[k].mask | post_mask
                k += 1
            }
            i = end
        } else {
            i += 1
        }
    }
}

fn ot_set_glyph_props(font_sfnt_t face, ptr<ot_buffer_t> buffer, bool digest):void {
    if digest { buffer.digest = font_digest_t{} }
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        if digest { buffer.digest.include(info.glyph as int) }
        info.glyph_props = ot_glyph_props(face, info.glyph as int) as u16
        info.lig_props = 0
        i += 1
    }
}

fn ot_synthesize_glyph_classes(ptr<ot_buffer_t> buffer):void {
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        if info.gc() != OT_GC_MN || info.is_default_ignorable() {
            info.glyph_props = OT_GPROPS_BASE as u16
        } else {
            info.glyph_props = OT_GPROPS_MARK as u16
        }
        i += 1
    }
}

fn ot_shape_ctx_t.substitute_plan(*self):void {
    var plan = self.plan
    var buffer = self.buffer
    var face = self.font.face
    if plan.apply_morx {
        ot_set_glyph_props(face, buffer, false)
        if plan.fallback_glyph_classes { ot_synthesize_glyph_classes(buffer) }
        self.morx()
        if plan.apply_gpos { buffer.update_digest() }
    } else {
        ot_set_glyph_props(face, buffer, true)
        if plan.fallback_glyph_classes { ot_synthesize_glyph_classes(buffer) }
        self.apply_layout_table(false)
    }
}

// AAT morx (font_morx.x) on the buffer's glyphs; each output glyph keeps the
// properties of the input glyph it came from.
fn ot_shape_ctx_t.morx(*self):void {
    var buffer = self.buffer
    var n = buffer.len
    var glyphs = vec<u16>.alloc(&ac.heap, 0 as u16, n)
    var clusters = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var i = 0
    for i < n {
        glyphs[i] = buffer.info[i].glyph as u16
        clusters[i] = buffer.info[i].cluster
        i += 1
    }
    var mb = morx_buffer_new(glyphs, clusters)
    var tags = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var values = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    i = 0
    for i < self.plan.features.len() {
        tags.push(self.plan.features[i].tag)
        values.push(self.plan.features[i].value)
        i += 1
    }
    font_sfnt_morx_apply(self.font.face, &mb, tags, values, ot_dir_is_backward(buffer.direction))
    var saved = vec<ot_info_t>.alloc(&ac.heap, ot_info_t{}, n)
    i = 0
    for i < n {
        saved[i] = buffer.info[i]
        i += 1
    }
    if buffer.ensure(mb.n) {
        i = 0
        for i < mb.n {
            var info = saved[mb.source[i]]
            info.glyph = mb.glyphs[i] as u32
            info.cluster = mb.cluster[i]
            if mb.glyphs[i] as int == MORX_DELETED {
                // AatApplyContext::delete_glyph: kept until remove_deleted_glyphs.
                info.set_aat_deleted()
                buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_AAT_HAS_DELETED as u32)
            }
            buffer.info[i] = info
            i += 1
        }
        buffer.len = mb.n
    }
    if !mb.ok { buffer.successful = false }
    saved.deinit()
    mb.deinit()
    tags.deinit()
    values.deinit()
    glyphs.deinit()
    clusters.deinit()
}

fn ot_shape_ctx_t.substitute_post(*self):void {
    var buffer = self.buffer
    if self.plan.apply_morx && !self.plan.apply_gpos { self.remove_deleted_glyphs() }
    // deal_with_variation_selectors: without a not-found glyph, nothing.
    // hide_default_ignorables with REMOVE_DEFAULT_IGNORABLES.
    if (buffer.scratch_flags & (OT_SCRATCH_DEFAULT_IGNORABLES as u32)) != 0 {
        buffer.delete_glyphs_inplace(OT_DELETE_DEFAULT_IGNORABLE)
    }
    if self.plan.shaper == OT_SHAPER_ARABIC { ot_arabic_postprocess_glyphs(self.plan, self.font, buffer) }
}

// --- layout tables --------------------------------------------------------------------

fn ot_shape_ctx_t.apply_layout_table(*self, bool gpos):void {
    var plan = self.plan
    var buffer = self.buffer
    var ctx = self.apply
    ctx.start(self.font.face, buffer, gpos)
    var stages = &plan.map.gsub_stages
    var lookups = &plan.map.gsub_lookups
    if gpos {
        stages = &plan.map.gpos_stages
        lookups = &plan.map.gpos_lookups
    }
    var has_table = ot_table_base(self.font.face, 0) != 0
    if gpos { has_table = ot_table_base(self.font.face, 1) != 0 }
    var start = 0
    var s = 0
    for s < stages.len() {
        var stage = (*stages)[s]
        if has_table {
            var k = start
            for k < stage.last_lookup {
                var lm = (*lookups)[k]
                k += 1
                var scratch = font_lookup_t{}
                var lookup = font_lookup_get(self.font.face, !gpos, lm.index, &scratch)
                if lookup == null || lookup.count == 0 { continue }
                var digest = lookup.digest
                if lookup.subtables.len() == 0 { digest.fill() }
                if !digest.intersects(buffer.digest) { continue }
                ctx.lookup_index = lm.index
                ctx.set_lookup_mask(lm.mask)
                ctx.auto_zwj = lm.auto_zwj
                ctx.auto_zwnj = lm.auto_zwnj
                ctx.random = lm.random
                ctx.per_syllable = lm.per_syllable
                ctx.apply_string(lookup)
            }
        }
        start = stage.last_lookup
        if stage.pause != OT_PAUSE_NONE {
            if ot_pause(plan, self.font, buffer, stage.pause) { buffer.update_digest() }
        }
        s += 1
    }
}

// Runs a pause function; returns whether it may have changed the glyphs.
fn ot_pause(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int pause):bool {
    if pause == OT_PAUSE_ARABIC_STCH { return ot_arabic_record_stch(plan, buffer) }
    if pause == OT_PAUSE_ARABIC_DEALLOC { return false }
    if pause == OT_PAUSE_ARABIC_FALLBACK { return ot_arabic_fallback_shape(plan, font, buffer) }
    if pause == OT_PAUSE_INDIC_SETUP_SYLLABLES { return ot_indic_setup_syllables(plan, font, buffer) }
    if pause == OT_PAUSE_INDIC_INITIAL_REORDERING { return ot_indic_initial_reordering(plan, font, buffer) }
    if pause == OT_PAUSE_INDIC_FINAL_REORDERING { return ot_indic_final_reordering(plan, font, buffer) }
    if pause == OT_PAUSE_KHMER_SETUP_SYLLABLES { return ot_khmer_setup_syllables(plan, font, buffer) }
    if pause == OT_PAUSE_KHMER_REORDER { return ot_khmer_reorder(plan, font, buffer) }
    if pause == OT_PAUSE_MYANMAR_SETUP_SYLLABLES { return ot_myanmar_setup_syllables(plan, font, buffer) }
    if pause == OT_PAUSE_MYANMAR_REORDER { return ot_myanmar_reorder(plan, font, buffer) }
    if pause == OT_PAUSE_USE_SETUP_SYLLABLES { return ot_use_setup_syllables(plan, font, buffer) }
    if pause == OT_PAUSE_USE_CLEAR_SUBSTITUTION_FLAGS { return ot_use_clear_substitution_flags(plan, font, buffer) }
    if pause == OT_PAUSE_USE_RECORD_RPHF { return ot_use_record_rphf(plan, font, buffer) }
    if pause == OT_PAUSE_USE_RECORD_PREF { return ot_use_record_pref(plan, font, buffer) }
    if pause == OT_PAUSE_USE_REORDER { return ot_use_reorder(plan, font, buffer) }
    if pause == OT_PAUSE_CLEAR_SYLLABLES { return ot_clear_syllables(buffer) }
    return true
}

fn ot_clear_syllables(ptr<ot_buffer_t> buffer):bool {
    var i = 0
    for i < buffer.len {
        buffer.info[i].syllable = 0
        i += 1
    }
    return false
}

// --- positioning ----------------------------------------------------------------------

fn ot_shape_ctx_t.position(*self):void {
    var buffer = self.buffer
    buffer.clear_positions()
    self.position_default()
    self.position_plan()
    if ot_dir_is_backward(buffer.direction) { buffer.reverse() }
}

fn ot_shape_ctx_t.position_default(*self):void {
    var buffer = self.buffer
    var i = 0
    for i < buffer.len {
        buffer.pos[i].x_advance = self.font.h_advance(buffer.info[i].glyph as int) as i32
        i += 1
    }
    if (buffer.scratch_flags & (OT_SCRATCH_SPACE_FALLBACK as u32)) != 0 { ot_fallback_spaces(self.font, buffer) }
}

fn ot_zero_mark_widths_by_gdef(ptr<ot_buffer_t> buffer, bool adjust):void {
    var i = 0
    for i < buffer.len {
        if buffer.info[i].is_mark() {
            var pos = &buffer.pos[i]
            if adjust {
                pos.x_offset = ot_sat32((pos.x_offset as int) - (pos.x_advance as int)) as i32
                pos.y_offset = ot_sat32((pos.y_offset as int) - (pos.y_advance as int)) as i32
            }
            pos.x_advance = 0
            pos.y_advance = 0
        }
        i += 1
    }
}

fn ot_shape_ctx_t.position_plan(*self):void {
    var plan = self.plan
    var buffer = self.buffer
    var adjust = plan.adjust_mark_positioning_when_zeroing && !ot_dir_is_backward(buffer.direction)
    ot_position_start(buffer)
    var zero = ot_shaper_zero_width_marks(plan.shaper)
    if plan.zero_marks && zero == OT_ZERO_EARLY { ot_zero_mark_widths_by_gdef(buffer, adjust) }
    if plan.apply_gpos { self.apply_layout_table(true) }
    if plan.apply_kerx { self.kerx() }
    if plan.apply_kern { self.kern() }
    if plan.apply_trak { self.track() }
    if plan.zero_marks && zero == OT_ZERO_LATE { ot_zero_mark_widths_by_gdef(buffer, adjust) }
    // zero_width_default_ignorables: nothing with REMOVE_DEFAULT_IGNORABLES.
    ot_position_finish_offsets(buffer)
    if plan.fallback_mark_positioning { ot_fallback_position_marks(plan, self.font, buffer, adjust) }
}

// --- trak ---------------------------------------------------------------------------------

fn ot_fixed_f32(int bits):f32 { return ((bits as f64) / 65536.0) as f32 }

fn ot_i32_of_u32(int v):int {
    if v >= 2147483648 { return v - 4294967296 }
    return v
}

fn ot_trak_value(font_sfnt_t face, int base, int entry, int sizes, int n, f32 ptem):f32 {
    if n == 0 { return 0.0 }
    var values = base + ot_u16(face, entry + 6)
    var i = 0
    for i < n {
        var size_pt = ot_fixed_f32(ot_i32_of_u32(ot_u32(face, sizes + 4 * i)))
        if size_pt >= ptem {
            if i == 0 { return ot_i16(face, values) as f32 }
            var s0 = ot_fixed_f32(ot_i32_of_u32(ot_u32(face, sizes + 4 * (i - 1))))
            var s1 = size_pt
            var v0 = ot_i16(face, values + 2 * (i - 1)) as f32
            var v1 = ot_i16(face, values + 2 * i) as f32
            var ds = s1 - s0
            if ds < 0.0 { ds = -ds }
            if ds < (0.00000011920929 as f32) { return (v0 + v1) / (2.0 as f32) }
            var t = (ptem - s0) / (s1 - s0)
            return v0 + t * (v1 - v0)
        }
        i += 1
    }
    return ot_i16(face, values + 2 * (n - 1)) as f32
}

fn ot_trak_tracking(font_sfnt_t face, f32 ptem, f32 track):f32 {
    var base = face.trak_off
    if base <= 0 { return 0.0 }
    var horiz = ot_u16(face, base + 6)
    if horiz <= 0 { return 0.0 }
    var data = base + horiz
    var n_tracks = ot_u16(face, data)
    var n_sizes = ot_u16(face, data + 2)
    var sizes = base + ot_u32(face, data + 4)
    if n_sizes <= 0 || n_tracks <= 0 { return 0.0 }
    var entries = data + 8
    if n_tracks == 1 { return ot_trak_value(face, base, entries, sizes, n_sizes, ptem) }
    var i = 0
    var j = n_tracks - 1
    for i + 1 < n_tracks && ot_fixed_f32(ot_i32_of_u32(ot_u32(face, entries + 8 * (i + 1)))) <= track {
        i += 1
    }
    for j > 0 && ot_fixed_f32(ot_i32_of_u32(ot_u32(face, entries + 8 * (j - 1)))) >= track {
        j -= 1
    }
    if i == j { return ot_trak_value(face, base, entries + 8 * i, sizes, n_sizes, ptem) }
    var t0 = ot_fixed_f32(ot_i32_of_u32(ot_u32(face, entries + 8 * i)))
    var t1 = ot_fixed_f32(ot_i32_of_u32(ot_u32(face, entries + 8 * j)))
    var a = ot_trak_value(face, base, entries + 8 * i, sizes, n_sizes, ptem)
    var b = ot_trak_value(face, base, entries + 8 * j, sizes, n_sizes, ptem)
    if t0 == t1 { return (a + b) / (2.0 as f32) }
    var interp = (track - t0) / (t1 - t0)
    return a + interp * (b - a)
}

fn ot_shape_ctx_t.track(*self):void {
    var buffer = self.buffer
    // No point size is given, so CoreText's 12 applies.
    var add = ot_scale_f(ot_trak_tracking(self.font.face, 12.0 as f32, 0.0 as f32))
    var start = 0
    for start < buffer.len {
        var end = buffer.group_end(start, OT_GROUP_GRAPHEME)
        buffer.pos[start].x_advance = ot_sat32((buffer.pos[start].x_advance as int) + add) as i32
        start = end
    }
}

// --- kern (the legacy table) -------------------------------------------------------------

fn ot_kern_pair0(font_sfnt_t face, int pairs, int n, int left, int right):int {
    var key = (left << 16) | right
    var lo = 0
    var hi = n
    for lo < hi {
        var mid = (lo + hi) / 2
        var at = pairs + 6 * mid
        var l = ot_u16(face, at)
        var r = ot_u16(face, at + 2)
        if l < 0 || r < 0 { return 0 }
        var k = (l << 16) | r
        if k == key { return ot_i16(face, at + 4) }
        if k < key { lo = mid + 1 } else { hi = mid }
    }
    return 0
}

// A kern subtable of format 0, 2 or 3: where it is and how to read a pair.
type ot_kern_sub_t = struct {
    int format
    int sub
    int header
    int end
}

fn ot_kern_class2(font_sfnt_t face, int table, int glyph):int {
    var first = ot_u16(face, table)
    var count = ot_u16(face, table + 2)
    if first < 0 || count < 0 || glyph < first || glyph - first >= count { return 0 }
    var v = ot_u16(face, table + 4 + 2 * (glyph - first))
    if v < 0 { return 0 }
    return v
}

fn ot_kern_class2_has(font_sfnt_t face, int table, int glyph):bool {
    var first = ot_u16(face, table)
    var count = ot_u16(face, table + 2)
    if first < 0 || count < 0 { return false }
    var last = first
    if count > 0 { last = first + count - 1 }
    return glyph >= first && glyph <= last
}

fn ot_kern_value(font_sfnt_t face, ptr<ot_kern_sub_t> k, int left, int right):int {
    var sub = k.sub
    var data = sub + k.header
    if k.format == 0 { return ot_kern_pair0(face, data + 8, ot_u16(face, data), left, right) }
    if k.format == 2 {
        var left_table = ot_u16(face, data + 2)
        var right_table = ot_u16(face, data + 4)
        var array = ot_u16(face, data + 6)
        if left_table < k.header || right_table < k.header || array < k.header { return 0 }
        // KernSubtableCache sets: both glyphs within their class tables.
        if !ot_kern_class2_has(face, sub + left_table, left) || !ot_kern_class2_has(face, sub + right_table, right) { return 0 }
        var lv = ot_kern_class2(face, sub + left_table, left)
        var rv = ot_kern_class2(face, sub + right_table, right)
        if lv < k.header || lv < array { return 0 }
        var at = sub + lv + rv
        if at + 2 > k.end { return 0 }
        var v = ot_i16(face, at)
        if v == -1 && ot_u16(face, at) < 0 { return 0 }
        return v
    }
    if k.format == 3 {
        var glyph_count = ot_u16(face, data)
        var value_count = font_sfnt_u8(face.data, face.len, data + 2)
        var left_classes = font_sfnt_u8(face.data, face.len, data + 3)
        var right_classes = font_sfnt_u8(face.data, face.len, data + 4)
        if glyph_count < 0 || value_count < 0 || left_classes < 0 || right_classes < 0 { return 0 }
        if left >= glyph_count || right >= glyph_count { return 0 }
        var values = data + 6
        var lefts = values + 2 * value_count
        var rights = lefts + glyph_count
        var indices = rights + glyph_count
        var lc = font_sfnt_u8(face.data, face.len, lefts + left)
        var rc = font_sfnt_u8(face.data, face.len, rights + right)
        if lc < 0 || rc < 0 || lc >= left_classes || rc >= right_classes { return 0 }
        var index = font_sfnt_u8(face.data, face.len, indices + lc * right_classes + rc)
        if index < 0 || index >= value_count { return 0 }
        return ot_i16(face, values + 2 * index)
    }
    return 0
}

fn ot_shape_ctx_t.kern(*self):void {
    var face = self.font.face
    var plan = self.plan
    var buffer = self.buffer
    if face.kern_off <= 0 || face.kern_len < 4 { return }
    var base = face.kern_off
    var end = base + face.kern_len
    var version = ot_u16(face, base)
    var count = 0
    var at = 0
    if version == 0 {
        count = ot_u16(face, base + 2)
        at = base + 4
    } else if version == 1 {
        count = ot_u32(face, base + 4)
        at = base + 8
    } else {
        return
    }
    var horizontal = ot_dir_is_horizontal(buffer.direction)
    var reversed = false
    var seen_cross = false
    var s = 0
    for s < count && at < end {
        var length = 0
        var format = 0
        var cross = false
        var sub_horizontal = true
        var variable = false
        var header = 0
        if version == 0 {
            length = ot_u16(face, at + 2)
            var coverage = ot_u16(face, at + 4)
            format = (coverage >> 8) & 0xFF
            sub_horizontal = (coverage & 0x1) != 0
            cross = (coverage & 0x4) != 0
            header = 6
        } else {
            length = ot_u32(face, at)
            var coverage = ot_u16(face, at + 4)
            format = coverage & 0xFF
            sub_horizontal = (coverage & 0x8000) == 0
            cross = (coverage & 0x4000) != 0
            variable = (coverage & 0x2000) != 0
            header = 8
        }
        if length < header { return }
        var sub = at
        at += length
        s += 1
        if variable || horizontal != sub_horizontal { continue }
        if plan.apply_gpos && (cross || format == 1) { continue }
        // An unreadable subtable starts on no glyph, so it is skipped.
        if format > 3 { continue }
        var desc = ot_kern_sub_t{format: format, sub: sub, header: header, end: sub + length}
        var machine = ot_aat_stl_t{}
        if format == 1 {
            machine = ot_aat_stl(face, sub + header, sub + length)
            if !machine.ok || !machine.intersects(face, buffer) { continue }
        } else if cross && !seen_cross && !self.kern_pairs_intersect(&desc) {
            continue
        }
        if !seen_cross && cross {
            seen_cross = true
            ot_aat_chain_all(buffer)
        }
        var reverse = ot_dir_is_backward(buffer.direction)
        if reverse != reversed {
            buffer.reverse()
            reversed = !reversed
        }
        if format == 1 {
            self.kern_state_machine(&machine, cross)
        } else if plan.requested_kerning {
            self.machine_kern(&desc, cross)
        }
        if !buffer.successful { break }
    }
    if reversed { buffer.reverse() }
}

fn ot_shape_ctx_t.machine_kern(*self, ptr<ot_kern_sub_t> desc, bool cross):void {
    var face = self.font.face
    var buffer = self.buffer
    var ctx = self.apply
    var kern_mask = self.plan.kern_mask
    ctx.start(face, buffer, true)
    ctx.set_lookup_mask(kern_mask)
    ctx.lookup_props = OT_LOOKUP_IGNORE_MARKS
    ctx.update_matchers()
    var horizontal = ot_dir_is_horizontal(buffer.direction)
    var it = ctx.skippy(false, OT_MATCH_NONE, 0, 0)
    var i = 0
    for i < buffer.len {
        if (buffer.info[i].mask & kern_mask) == 0 {
            i += 1
            continue
        }
        var j = i + 1
        var direct = j < buffer.len && (buffer.info[j].mask & kern_mask) != 0 && !buffer.info[j].is_mark() && !buffer.info[j].is_default_ignorable()
        if !direct {
            it.buf_idx = i
            it.buf_len = buffer.len
            if !ctx.next(&it, 0) {
                i = it.buf_idx + 1
                continue
            }
            j = it.buf_idx
        }
        var kern = ot_kern_value(face, desc, buffer.info[i].glyph as int, buffer.info[j].glyph as int)
        if kern != 0 {
            ot_apply_pair_kerning(buffer, i, j, kern, horizontal, cross)
            if cross { buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32) }
        }
        i = j
    }
}

fn ot_apply_pair_kerning(ptr<ot_buffer_t> buffer, int i, int j, int kern, bool horizontal, bool cross):void {
    if cross && kern == -32768 {
        var second = &buffer.pos[j]
        second.attach_type = 0
        second.attach_chain = 0
        if horizontal { second.y_offset = 0 } else { second.x_offset = 0 }
        return
    }
    var k = kern * 64
    if cross {
        var second = &buffer.pos[j]
        if horizontal { second.y_offset = k as i32 } else { second.x_offset = k as i32 }
        return
    }
    var k1 = k >> 1
    var k2 = k - k1
    var first = &buffer.pos[i]
    if horizontal {
        first.x_advance = ot_sat32((first.x_advance as int) + k1) as i32
    } else {
        first.y_advance = ot_sat32((first.y_advance as int) - k1) as i32
    }
    var second = &buffer.pos[j]
    if horizontal {
        second.x_advance = ot_sat32((second.x_advance as int) + k2) as i32
        second.x_offset = ot_sat32((second.x_offset as int) + k2) as i32
    } else {
        second.y_advance = ot_sat32((second.y_advance as int) - k2) as i32
        second.y_offset = ot_sat32((second.y_offset as int) - k2) as i32
    }
}

// --- normalization ----------------------------------------------------------------------

fn ot_shape_decompose(ptr<ot_plan_t> plan, int ab):(int, int) {
    if plan.shaper == OT_SHAPER_INDIC { return ot_indic_decompose(plan, ab) }
    if plan.shaper == OT_SHAPER_KHMER { return ot_khmer_decompose(ab) }
    return ot_decompose(ab)
}

fn ot_shape_compose(ptr<ot_plan_t> plan, int a, int b):int {
    if plan.shaper == OT_SHAPER_HEBREW { return ot_hebrew_compose(plan, a, b) }
    if plan.shaper == OT_SHAPER_INDIC { return ot_indic_compose(a, b) }
    if plan.shaper == OT_SHAPER_KHMER { return ot_khmer_compose(a, b) }
    if plan.shaper == OT_SHAPER_USE { return ot_use_compose(a, b) }
    return ot_compose(a, b)
}

fn ot_norm_output_char(ptr<ot_buffer_t> buffer, int unichar, int glyph):void {
    buffer.info[buffer.idx].glyph_index = glyph as u32
    buffer.output_glyph(unichar)
    buffer.prev().init_unicode_props(&buffer.scratch_flags)
}

fn ot_norm_next_char(ptr<ot_buffer_t> buffer, int glyph):void {
    buffer.info[buffer.idx].glyph_index = glyph as u32
    buffer.next_glyph()
}

fn ot_norm_decompose(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, bool shortest, int ab):int {
    var (a, b) = ot_shape_decompose(plan, ab)
    if a == 0 && b == 0 { return 0 }
    var a_glyph = font.nominal(a)
    var b_glyph = -1
    if b != 0 {
        b_glyph = font.nominal(b)
        if b_glyph < 0 { return 0 }
    }
    if a_glyph >= 0 && shortest {
        ot_norm_output_char(buffer, a, a_glyph)
        if b != 0 {
            ot_norm_output_char(buffer, b, b_glyph)
            return 2
        }
        return 1
    }
    var ret = ot_norm_decompose(plan, font, buffer, shortest, a)
    if ret != 0 {
        if b != 0 {
            ot_norm_output_char(buffer, b, b_glyph)
            return ret + 1
        }
        return ret
    }
    if a_glyph >= 0 {
        ot_norm_output_char(buffer, a, a_glyph)
        if b != 0 {
            ot_norm_output_char(buffer, b, b_glyph)
            return 2
        }
        return 1
    }
    return 0
}

fn ot_norm_decompose_current(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, bool shortest):void {
    var u = buffer.info[buffer.idx].glyph as int
    var glyph = font.nominal(u)
    if glyph >= 0 && shortest {
        ot_norm_next_char(buffer, glyph)
        return
    }
    if ot_norm_decompose(plan, font, buffer, shortest, u) > 0 {
        buffer.skip_glyph()
        return
    }
    if glyph >= 0 {
        ot_norm_next_char(buffer, glyph)
        return
    }
    if buffer.info[buffer.idx].is_unicode_space() {
        var space_type = ot_space_fallback(u)
        if space_type != OT_SPACE_NOT {
            var space_glyph = font.nominal(0x20)
            if space_glyph >= 0 {
                buffer.info[buffer.idx].set_space_fallback(space_type)
                ot_norm_next_char(buffer, space_glyph)
                buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_SPACE_FALLBACK as u32)
                return
            }
        }
    }
    if u == 0x2011 {
        var other = font.nominal(0x2010)
        if other >= 0 {
            ot_norm_next_char(buffer, other)
            return
        }
    }
    ot_norm_next_char(buffer, 0)
}

fn ot_norm_set_current_glyph(ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    var info = &buffer.info[buffer.idx]
    var g = font.nominal(info.glyph as int)
    if g < 0 { g = 0 }
    info.glyph_index = g as u32
}

fn ot_norm_handle_variation_selector_cluster(ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int end):void {
    for buffer.idx < end - 1 && buffer.successful {
        if ot_is_variation_selector(buffer.info[buffer.idx + 1].glyph as int) {
            var base = buffer.info[buffer.idx].glyph as int
            var selector = buffer.info[buffer.idx + 1].glyph as int
            var g = font.variation(base, selector)
            if g >= 0 {
                buffer.info[buffer.idx].glyph_index = g as u32
                [u32; 1] unicode = [buffer.info[buffer.idx].glyph]
                buffer.replace_glyphs(2, 1, &unicode[0])
            } else {
                ot_norm_set_current_glyph(font, buffer)
                buffer.next_glyph()
                buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_VS_FALLBACK as u32)
                buffer.info[buffer.idx].set_variation_selector(true)
                ot_norm_set_current_glyph(font, buffer)
                buffer.next_glyph()
            }
            for buffer.idx < end && ot_is_variation_selector(buffer.info[buffer.idx].glyph as int) {
                ot_norm_set_current_glyph(font, buffer)
                buffer.next_glyph()
            }
        } else {
            ot_norm_set_current_glyph(font, buffer)
            buffer.next_glyph()
        }
    }
    if buffer.idx < end {
        ot_norm_set_current_glyph(font, buffer)
        buffer.next_glyph()
    }
}

fn ot_norm_decompose_multi_char_cluster(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int end, bool short_circuit):void {
    var i = buffer.idx
    for i < end && buffer.successful {
        if ot_is_variation_selector(buffer.info[i].glyph as int) {
            ot_norm_handle_variation_selector_cluster(font, buffer, end)
            return
        }
        i += 1
    }
    for buffer.idx < end && buffer.successful {
        ot_norm_decompose_current(plan, font, buffer, short_circuit)
    }
}

fn ot_normalize(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    if buffer.len == 0 { return }
    var mode = ot_shaper_normalization(plan.shaper)
    if mode == OT_NORM_AUTO { mode = OT_NORM_COMPOSED }
    var always_short_circuit = mode == OT_NORM_NONE
    var might_short_circuit = always_short_circuit || (mode != OT_NORM_DECOMPOSED && mode != OT_NORM_COMPOSED_NO_SHORT_CIRCUIT)
    var all_simple = true
    buffer.clear_output()
    var count = buffer.len
    buffer.idx = 0
    for true {
        var end = buffer.idx + 1
        for end < count && !buffer.info[end].is_unicode_mark() {
            end += 1
        }
        if end < count { end -= 1 }
        if might_short_circuit {
            // nominal_glyphs: map until the first character the font lacks.
            var done = 0
            var k = buffer.idx
            for k < end {
                var g = font.nominal(buffer.info[k].glyph as int)
                if g < 0 { break }
                buffer.info[k].glyph_index = g as u32
                done += 1
                k += 1
            }
            buffer.next_glyphs(done)
        }
        for buffer.idx < end && buffer.successful {
            ot_norm_decompose_current(plan, font, buffer, might_short_circuit)
        }
        if buffer.idx == count || !buffer.successful { break }
        all_simple = false
        end = buffer.idx + 1
        for end < count && buffer.info[end].is_unicode_mark() {
            end += 1
        }
        ot_norm_decompose_multi_char_cluster(plan, font, buffer, end, always_short_circuit)
        if buffer.idx >= count || !buffer.successful { break }
    }
    if buffer.successful && buffer.out_len != count { all_simple = false }
    buffer.sync()
    if !all_simple {
        count = buffer.len
        var i = 0
        for i < count {
            if buffer.info[i].mcc() == 0 {
                i += 1
                continue
            }
            var end = i + 1
            for end < count && buffer.info[end].mcc() != 0 {
                end += 1
            }
            if end - i <= 32 {
                buffer.sort(i, end, OT_SORT_MCC)
                if plan.shaper == OT_SHAPER_ARABIC { ot_arabic_reorder_marks(buffer, i, end) }
                if plan.shaper == OT_SHAPER_HEBREW { ot_hebrew_reorder_marks(buffer, i, end) }
            }
            i = end + 1
        }
    }
    if (buffer.scratch_flags & (OT_SCRATCH_CGJ as u32)) != 0 {
        var i = 1
        for i + 1 < buffer.len {
            if buffer.info[i].glyph == 0x034F {
                var last = buffer.info[i - 1].mcc()
                var next = buffer.info[i + 1].mcc()
                if next == 0 || last <= next { buffer.info[i].unhide() }
            }
            i += 1
        }
    }
    if !all_simple && buffer.successful && (mode == OT_NORM_COMPOSED || mode == OT_NORM_COMPOSED_NO_SHORT_CIRCUIT) {
        count = buffer.len
        var starter = 0
        buffer.clear_output()
        buffer.next_glyph()
        for buffer.idx < count && buffer.successful {
            var cur = buffer.info[buffer.idx]
            if cur.is_unicode_mark() && (starter == buffer.out_len - 1 || buffer.prev().mcc() < cur.mcc()) {
                var composed = ot_shape_compose(plan, buffer.out(starter).glyph as int, cur.glyph as int)
                if composed != 0 {
                    var glyph = font.nominal(composed)
                    if glyph >= 0 {
                        buffer.next_glyph()
                        if !buffer.successful { return }
                        buffer.merge_out_clusters(starter, buffer.out_len)
                        buffer.out_len -= 1
                        var info = buffer.out(starter)
                        info.glyph = composed as u32
                        info.glyph_index = glyph as u32
                        info.init_unicode_props(&buffer.scratch_flags)
                        continue
                    }
                }
            }
            buffer.next_glyph()
            if buffer.prev().mcc() == 0 { starter = buffer.out_len - 1 }
        }
        buffer.sync()
    }
}

// --- fallback positioning ---------------------------------------------------------------

const OT_CC_ATTACHED_BELOW_LEFT = 200
const OT_CC_ATTACHED_BELOW = 202
const OT_CC_ATTACHED_ABOVE = 214
const OT_CC_ATTACHED_ABOVE_RIGHT = 216
const OT_CC_BELOW_LEFT = 218
const OT_CC_BELOW = 220
const OT_CC_BELOW_RIGHT = 222
const OT_CC_ABOVE_LEFT = 228
const OT_CC_ABOVE = 230
const OT_CC_ABOVE_RIGHT = 232
const OT_CC_DOUBLE_BELOW = 233
const OT_CC_DOUBLE_ABOVE = 234

fn ot_recategorize_combining_class(int u, int class_in):int {
    var c = class_in
    if c >= 200 { return c }
    if (u & ~0xFF) == 0x0E00 {
        if c == 0 {
            if u == 0x0E31 || u == 0x0E34 || u == 0x0E35 || u == 0x0E36 || u == 0x0E37 || u == 0x0E47 || u == 0x0E4C || u == 0x0E4D || u == 0x0E4E {
                c = OT_CC_ABOVE_RIGHT
            } else if u == 0x0EB1 || u == 0x0EB4 || u == 0x0EB5 || u == 0x0EB6 || u == 0x0EB7 || u == 0x0EBB || u == 0x0ECC || u == 0x0ECD {
                c = OT_CC_ABOVE
            } else if u == 0x0EBC {
                c = OT_CC_BELOW
            }
        } else if u == 0x0E3A {
            c = OT_CC_BELOW_RIGHT
        }
    }
    // Modified classes: CCC10..CCC36 are Hebrew and Arabic, then Thai, Lao, Tibetan.
    if c == 22 || c == 15 || c == 16 || c == 17 || c == 23 || c == 18 || c == 19 || c == 20 || c == 21 || c == 24 || c == 25 { return OT_CC_BELOW }
    if c == 13 { return OT_CC_ATTACHED_ABOVE }
    if c == 10 { return OT_CC_ABOVE_RIGHT }
    if c == 11 || c == 14 { return OT_CC_ABOVE_LEFT }
    if c == 26 { return OT_CC_ABOVE }
    if c == 12 { return c }
    if c == 28 || c == 29 || c == 31 || c == 32 || c == 27 || c == 34 || c == 35 || c == 36 { return OT_CC_ABOVE }
    if c == 30 || c == 33 { return OT_CC_BELOW }
    if c == 3 { return OT_CC_BELOW_RIGHT }
    if c == 107 { return OT_CC_ABOVE_RIGHT }
    if c == 118 { return OT_CC_BELOW }
    if c == 122 { return OT_CC_ABOVE }
    if c == 129 { return OT_CC_BELOW }
    if c == 132 { return OT_CC_ABOVE }
    if c == 131 { return OT_CC_BELOW }
    return c
}

fn ot_recategorize_marks(ptr<ot_buffer_t> buffer):void {
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        if info.gc() == OT_GC_MN {
            info.set_mcc(ot_recategorize_combining_class(info.glyph as int, info.mcc()))
        }
        i += 1
    }
}

fn ot_fallback_zero_mark_advances(ptr<ot_buffer_t> buffer, int start, int end, bool adjust):void {
    var i = start
    for i < end {
        if buffer.info[i].gc() == OT_GC_MN {
            var pos = &buffer.pos[i]
            if adjust {
                pos.x_offset = ot_sat32((pos.x_offset as int) - (pos.x_advance as int)) as i32
                pos.y_offset = ot_sat32((pos.y_offset as int) - (pos.y_advance as int)) as i32
            }
            pos.x_advance = 0
            pos.y_advance = 0
        }
        i += 1
    }
}

fn ot_fallback_position_mark(ptr<ot_font_t> font, int direction, int glyph, ptr<ot_pos_t> pos, ptr<ot_extents_t> base, int cc):void {
    var mark = font.extents(glyph)
    if !mark.ok { return }
    var y_gap = (font.upem / 16) * 64
    pos.x_offset = 0
    pos.y_offset = 0
    var x = 0
    if (cc == OT_CC_DOUBLE_BELOW || cc == OT_CC_DOUBLE_ABOVE) && ot_dir_is_horizontal(direction) {
        x = base.x_bearing
        if !ot_dir_is_backward(direction) { x += base.width }
        x = x - mark.width / 2 - mark.x_bearing
    } else if cc == OT_CC_ATTACHED_BELOW_LEFT || cc == OT_CC_BELOW_LEFT || cc == OT_CC_ABOVE_LEFT {
        x = base.x_bearing - mark.x_bearing
    } else if cc == OT_CC_ATTACHED_ABOVE_RIGHT || cc == OT_CC_BELOW_RIGHT || cc == OT_CC_ABOVE_RIGHT {
        x = base.x_bearing + base.width - mark.width - mark.x_bearing
    } else {
        x = base.x_bearing + (base.width - mark.width) / 2 - mark.x_bearing
    }
    pos.x_offset = ot_sat32(x) as i32
    var attached = cc == OT_CC_ATTACHED_BELOW_LEFT || cc == OT_CC_ATTACHED_BELOW || cc == OT_CC_ATTACHED_ABOVE || cc == OT_CC_ATTACHED_ABOVE_RIGHT
    if cc == OT_CC_DOUBLE_BELOW || cc == OT_CC_BELOW_LEFT || cc == OT_CC_BELOW || cc == OT_CC_BELOW_RIGHT || cc == OT_CC_ATTACHED_BELOW_LEFT || cc == OT_CC_ATTACHED_BELOW {
        if !attached { base.height -= y_gap }
        var y = base.y_bearing + base.height - mark.y_bearing
        if (y_gap > 0) == (y > 0) {
            base.height -= y
            y = 0
        }
        pos.y_offset = y as i32
        base.height += mark.height
    } else if cc == OT_CC_DOUBLE_ABOVE || cc == OT_CC_ABOVE_LEFT || cc == OT_CC_ABOVE || cc == OT_CC_ABOVE_RIGHT || cc == OT_CC_ATTACHED_ABOVE || cc == OT_CC_ATTACHED_ABOVE_RIGHT {
        if !attached {
            base.y_bearing += y_gap
            base.height -= y_gap
        }
        var y = base.y_bearing - (mark.y_bearing + mark.height)
        if (y_gap > 0) != (y > 0) {
            var correction = -(y / 2)
            base.y_bearing += correction
            base.height -= correction
            y += correction
        }
        pos.y_offset = y as i32
        base.y_bearing -= mark.height
        base.height += mark.height
    }
}

fn ot_fallback_position_around_base(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int base, int end, bool adjust):void {
    var horizontal_dir = OT_DIR_INVALID
    var base_info = buffer.info[base]
    var base_pos = buffer.pos[base]
    var base_glyph = base_info.glyph as int
    var base_extents = font.extents(base_glyph)
    if !base_extents.ok {
        ot_fallback_zero_mark_advances(buffer, base + 1, end, adjust)
        return
    }
    base_extents.y_bearing += base_pos.y_offset as int
    base_extents.x_bearing = base_pos.x_offset as int
    base_extents.width = font.h_advance(base_glyph)
    var lig_id = base_info.lig_id()
    var num_lig_components = base_info.lig_num_comps()
    var x_offset = 0
    var y_offset = 0
    var direction = buffer.direction
    if !ot_dir_is_backward(direction) {
        x_offset = -(base_pos.x_advance as int)
        y_offset = -(base_pos.y_advance as int)
    }
    var last_lig_component = -1
    var last_combining_class = 255
    var component_extents = base_extents
    var cluster_extents = base_extents
    var i = base + 1
    for i < end {
        var info = buffer.info[i]
        var pos = &buffer.pos[i]
        if info.mcc() != 0 {
            if num_lig_components > 1 {
                var this_lig_id = info.lig_id()
                var this_lig_component = info.lig_comp() - 1
                if lig_id == 0 || lig_id != this_lig_id || this_lig_component >= num_lig_components { this_lig_component = num_lig_components - 1 }
                if last_lig_component != this_lig_component {
                    last_lig_component = this_lig_component
                    last_combining_class = 255
                    component_extents = base_extents
                    if horizontal_dir == OT_DIR_INVALID {
                        if ot_dir_is_horizontal(plan.direction) {
                            horizontal_dir = plan.direction
                        } else {
                            horizontal_dir = ot_script_direction(plan.script)
                            if horizontal_dir == OT_DIR_INVALID { horizontal_dir = OT_DIR_LTR }
                        }
                    }
                    var component = this_lig_component
                    if horizontal_dir != OT_DIR_LTR { component = num_lig_components - 1 - this_lig_component }
                    component_extents.x_bearing = ot_sat32(component_extents.x_bearing + component * component_extents.width / num_lig_components)
                    component_extents.width = component_extents.width / num_lig_components
                }
            }
            var cc = info.mcc()
            if last_combining_class != cc {
                last_combining_class = cc
                cluster_extents = component_extents
            }
            ot_fallback_position_mark(font, direction, info.glyph as int, pos, &cluster_extents, cc)
            pos.x_advance = 0
            pos.y_advance = 0
            pos.x_offset = ot_sat32((pos.x_offset as int) + x_offset) as i32
            pos.y_offset = ot_sat32((pos.y_offset as int) + y_offset) as i32
        } else if !ot_dir_is_backward(direction) {
            x_offset -= pos.x_advance as int
            y_offset -= pos.y_advance as int
        } else {
            x_offset += pos.x_advance as int
            y_offset += pos.y_advance as int
        }
        i += 1
    }
}

fn ot_fallback_position_cluster(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, int start, int end, bool adjust):void {
    if end - start < 2 { return }
    var i = start
    for i < end {
        if !buffer.info[i].is_unicode_mark() {
            var j = i + 1
            for j < end && (buffer.info[j].is_hidden() || buffer.info[j].is_default_ignorable() || buffer.info[j].is_unicode_mark()) {
                j += 1
            }
            ot_fallback_position_around_base(plan, font, buffer, i, j, adjust)
            i = j - 1
        }
        i += 1
    }
}

fn ot_fallback_position_marks(ptr<ot_plan_t> plan, ptr<ot_font_t> font, ptr<ot_buffer_t> buffer, bool adjust):void {
    var start = 0
    var len = buffer.len
    var i = 1
    for i < len {
        var info = &buffer.info[i]
        if !info.is_unicode_mark() && !info.is_hidden() && !info.is_default_ignorable() {
            ot_fallback_position_cluster(plan, font, buffer, start, i, adjust)
            start = i
        }
        i += 1
    }
    ot_fallback_position_cluster(plan, font, buffer, start, len, adjust)
}

fn ot_fallback_spaces(ptr<ot_font_t> font, ptr<ot_buffer_t> buffer):void {
    var horizontal = ot_dir_is_horizontal(buffer.direction)
    var upem = font.upem
    var i = 0
    for i < buffer.len {
        var info = &buffer.info[i]
        var pos = &buffer.pos[i]
        if info.is_unicode_space() && !info.ligated() {
            var t = info.space_fallback()
            if t == OT_SPACE_EM || t == OT_SPACE_EM_2 || t == OT_SPACE_EM_3 || t == OT_SPACE_EM_4 || t == OT_SPACE_EM_5 || t == OT_SPACE_EM_6 || t == OT_SPACE_EM_16 {
                var length = (upem + t / 2) / t
                if horizontal { pos.x_advance = (length * 64) as i32 } else { pos.y_advance = (-(length * 64)) as i32 }
            } else if t == OT_SPACE_4_EM_18 {
                var length = upem * 4 / 18
                if horizontal { pos.x_advance = (length * 64) as i32 } else { pos.y_advance = (-(length * 64)) as i32 }
            } else if t == OT_SPACE_FIGURE {
                var u = 0x30
                for u <= 0x39 {
                    var g = font.nominal(u)
                    if g >= 0 {
                        if horizontal { pos.x_advance = font.h_advance(g) as i32 }
                        break
                    }
                    u += 1
                }
            } else if t == OT_SPACE_PUNCTUATION {
                var g = font.nominal(0x2E)
                if g < 0 { g = font.nominal(0x2C) }
                if g >= 0 && horizontal { pos.x_advance = font.h_advance(g) as i32 }
            } else if t == OT_SPACE_NARROW {
                if horizontal { pos.x_advance = pos.x_advance / 2 } else { pos.y_advance = pos.y_advance / 2 }
            }
        }
        i += 1
    }
}
