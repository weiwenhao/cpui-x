mod font

import allocator as ac

// skrifa 0.50's outline/autohint/shape.rs in ShaperMode::BestEffort (the
// autohint_shaping feature): the GSUB walk that gives glyphs reached only
// through substitution a style, and the cluster shaper that maps the blue
// and standard characters, applying a style's feature when it has one.
//
// GSUB is read in place through the ot_map.x accessors (table 0). Of the
// beyond-64k subtable formats (SingleSubst 3/4, MultipleSubst 2 and the
// like) and FeatureVariations lookup variations, which read-fonts also
// reads, none are read here.

const AH_MAX_NESTING_DEPTH = 64
const AH_MAX_FEATURE_VARIATION_WORK = 65536
// The entries of features, lookups and coverages that are read to give the glyphs of a font their styles. Of the 710 fonts of
// a Linux desktop none has more than 10,000; one with wrong counts names the same few over and over, thousands of millions
// of times.
const AH_MAX_COVERAGE_WORK = 4194304

// ShaperCoverageKind.
pub const AH_COVERAGE_SCRIPT = 0
pub const AH_COVERAGE_DEFAULT = 1

pub type ah_shaper_t = struct {
    ptr<ah_context_t> ctx
    bool best_effort
    // GSUB, or 0 (none, or ShaperMode::Nominal).
    int gsub
    // How many more entries compute_coverage reads.
    int work
}

pub fn ah_shaper_new(ptr<ah_context_t> ctx, bool best_effort):ah_shaper_t {
    var s = ah_shaper_t{ctx: ctx, best_effort: best_effort, work: AH_MAX_COVERAGE_WORK}
    if best_effort { s.gsub = ot_table_base(ctx.f, 0) }
    return s
}

// FeatureVariations::index_for_coords_with_delta: the first record whose
// condition set holds at `coords`, -1 for none.
fn ah_feature_variation_index(font_sfnt_t f, int fv, font_coords_t coords):int {
    if fv == 0 || font_sfnt_u16(f.data, f.len, fv) != 1 { return -1 }
    var count = ot_feature_variation_count(f, fv)
    var i = 0
    for i < count {
        var rel = font_sfnt_u32(f.data, f.len, fv + 8 + i * 8)
        if rel == 0 { return i }
        if rel > 0 {
            var set = fv + rel
            var n = font_sfnt_u16(f.data, f.len, set)
            var ok = n >= 0
            var ops = 65536
            var k = 0
            for ok && k < n {
                var crel = font_sfnt_u32(f.data, f.len, set + 2 + k * 4)
                if crel > 0 && !ot_condition_eval(f, set + crel, coords, 8, &ops) { ok = false }
                k += 1
            }
            if ok { return i }
        }
        i += 1
    }
    return -1
}

// Adds lookup `index` to the lookups in order and once each. One of the `count` lookups of a font only: a feature with a
// wrong length names any number of others.
fn ah_add_lookup(ptr<vec<int>> lookups, int index, int count) {
    if index >= count { return }
    var n = lookups.len()
    var at = n
    for at > 0 && (*lookups)[at - 1] > index { at -= 1 }
    if at > 0 && (*lookups)[at - 1] == index { return }
    (*lookups).push(index)
    var v = *lookups
    for n > at {
        v[n] = v[n - 1]
        n -= 1
    }
    v[at] = index
}

// Whether `count` more entries may be read.
fn ah_shaper_t.spend(*self, int count):bool {
    self.work -= count
    return self.work >= 0
}

// Shaper::lookup_indices: the lookups of feature `feature_ix`, with those
// of the feature variations in effect (all of them for `all_locations`).
fn ah_shaper_t.lookup_indices(*self, int feature_ix, bool all_locations, ptr<vec<int>> lookups):bool {
    if self.gsub == 0 { return false }
    var f = self.ctx.f
    var feature = ot_feature_offset(f, 0, feature_ix)
    if feature == 0 { return false }
    var known = self.lookup_count()
    var n = ot_u16(f, feature + 2)
    if !self.spend(n) { return false }
    var i = 0
    for i < n {
        ah_add_lookup(lookups, ot_u16(f, feature + 4 + 2 * i), known)
        i += 1
    }
    var fv = ot_feature_variations_table(f, 0)
    if fv == 0 { return true }
    var selected = -1
    if !all_locations { selected = ah_feature_variation_index(f, fv, self.ctx.coords) }
    var budget = AH_MAX_FEATURE_VARIATION_WORK
    var count = ot_feature_variation_count(f, fv)
    var index = 0
    for index < count && self.spend(1) {
        if all_locations || selected == index {
            var rel = ot_u32(f, fv + 8 + index * 8 + 4)
            if rel > 0 {
                var subst = fv + rel
                var subs = ot_u16(f, subst + 4)
                if budget < subs || !self.spend(subs) { break }
                budget -= subs
                var alt = ot_feature_substitution(f, 0, index, feature_ix)
                if alt != 0 {
                    var m = ot_u16(f, alt + 2)
                    if budget < m || !self.spend(m) { break }
                    budget -= m
                    if !all_locations {
                        frame_vec_truncate_ot(lookups, 0)
                    }
                    var k = 0
                    for k < m {
                        ah_add_lookup(lookups, ot_u16(f, alt + 4 + 2 * k), known)
                        k += 1
                    }
                }
            }
        }
        index += 1
    }
    return true
}

pub fn ah_shaper_t.lookup_count(*self):int {
    if self.gsub == 0 { return 0 }
    return ot_lookup_count(self.ctx.f, 0)
}

// The subtables of lookup `index`: their offsets and their type, with an
// extension lookup resolved. Type 0 for none.
fn ah_shaper_t.subtables(*self, int index, ptr<vec<int>> offsets):int {
    var f = self.ctx.f
    var list = ot_lookup_list(f, 0)
    if list == 0 || index < 0 || index >= ot_u16(f, list) { return 0 }
    var lookup = ot_rel16(f, list, list + 2 + 2 * index)
    if lookup == 0 { return 0 }
    var kind = ot_u16(f, lookup)
    var count = ot_u16(f, lookup + 4)
    if kind == 7 {
        var ext_kind = 0
        var i = 0
        for i < count && ext_kind == 0 {
            var sub = ot_rel16(f, lookup, lookup + 6 + 2 * i)
            if sub != 0 && ot_u16(f, sub) == 1 { ext_kind = ot_u16(f, sub + 2) }
            i += 1
        }
        if ext_kind == 0 { return 0 }
        i = 0
        for i < count {
            var sub = ot_rel16(f, lookup, lookup + 6 + 2 * i)
            if sub != 0 && ot_u16(f, sub) == 1 {
                var rel = ot_u32(f, sub + 4)
                if rel > 0 { (*offsets).push(sub + rel) }
            }
            i += 1
        }
        return ext_kind
    }
    var i = 0
    for i < count {
        var sub = ot_rel16(f, lookup, lookup + 6 + 2 * i)
        if sub != 0 { (*offsets).push(sub) }
        i += 1
    }
    return kind
}

// CoverageTable::get: the coverage index of `glyph`, -1 when not covered.
fn ah_coverage_get(font_sfnt_t f, int cov, int glyph):int {
    if cov == 0 { return -1 }
    var format = ot_u16(f, cov)
    var count = ot_u16(f, cov + 2)
    if format == 1 {
        var lo = 0
        var hi = count
        for lo < hi {
            var mid = (lo + hi) / 2
            var g = ot_u16(f, cov + 4 + 2 * mid)
            if g < glyph {
                lo = mid + 1
            } else if g > glyph {
                hi = mid
            } else {
                return mid
            }
        }
        return -1
    }
    if format == 2 {
        var lo = 0
        var hi = count
        for lo < hi {
            var mid = (lo + hi) / 2
            var at = cov + 4 + 6 * mid
            var start = ot_u16(f, at)
            var end = ot_u16(f, at + 2)
            if glyph < start {
                hi = mid
            } else if glyph > end {
                lo = mid + 1
            } else {
                return ot_u16(f, at + 4) + glyph - start
            }
        }
        return -1
    }
    return -1
}

// The glyphs of a coverage table, in its order.
fn ah_shaper_t.coverage_glyphs(*self, int cov, ptr<vec<int>> out) {
    var f = self.ctx.f
    var format = ot_u16(f, cov)
    var count = ot_u16(f, cov + 2)
    var i = 0
    if format == 1 {
        for i < count && self.spend(1) {
            (*out).push(ot_u16(f, cov + 4 + 2 * i))
            i += 1
        }
    } else if format == 2 {
        for i < count && self.spend(1) {
            var at = cov + 4 + 6 * i
            var g = ot_u16(f, at)
            var end = ot_u16(f, at + 2)
            for g <= end && self.spend(1) {
                (*out).push(g)
                g += 1
            }
            i += 1
        }
    }
}

fn ah_single_subst1(int gid, int delta):int {
    return (gid & ~0xFFFF) | ((gid + delta) & 0xFFFF)
}

// ClusterShaper: Nominal (no lookups) or the lookups of a style's feature.
pub type ah_cluster_shaper_t = struct {
    ptr<ah_shaper_t> shaper
    bool has_lookups
    vec<int> lookups
}

pub fn ah_cluster_shaper_t.release(*self) {
    self.lookups.deinit()
}

// Shaper::cluster_shaper.
pub fn ah_shaper_t.cluster_shaper(*self, int style):ah_cluster_shaper_t {
    var cs = ah_cluster_shaper_t{shaper: self, lookups: vec<int>.alloc(&ac.heap, 0, 0)}
    var feature_tag = ah_style_feature[style] as int
    if !self.best_effort || feature_tag == 0 || self.gsub == 0 { return cs }
    var f = self.ctx.f
    var list = ot_script_list(f, 0)
    if list == 0 { return cs }
    // ScriptList::select over ScriptTags::from_unicode, then DFLT, dflt and latn.
    var tags = ot_script_tags(ah_script_tag[ah_style_script[style] as int])
    var script_index = -1
    var k = 0
    for k < tags.n && script_index < 0 {
        script_index = ot_script_index_for_tag(f, list, tags.v[k])
        k += 1
    }
    if script_index < 0 { script_index = ot_script_index_for_tag(f, list, 0x44464C54 as u32) }
    if script_index < 0 { script_index = ot_script_index_for_tag(f, list, 0x64666C74 as u32) }
    if script_index < 0 { script_index = ot_script_index_for_tag(f, list, 0x6C61746E as u32) }
    if script_index < 0 { return cs }
    var lang_sys = ot_langsys(f, 0, script_index, -1)
    if lang_sys == 0 { return cs }
    if ot_feature_list(f, 0) == 0 { return cs }
    // LangSys::feature_index_for_tag.
    var feature_ix = -1
    var n = ot_u16(f, lang_sys + 4)
    var i = 0
    for i < n && feature_ix < 0 {
        var ix = ot_u16(f, lang_sys + 6 + 2 * i)
        if (ot_feature_tag(f, 0, ix) as int) == feature_tag { feature_ix = ix }
        i += 1
    }
    if feature_ix < 0 { return cs }
    var lookups = &cs.lookups
    if !self.lookup_indices(feature_ix, false, lookups) { return cs }
    if ot_lookup_list(f, 0) == 0 { return cs }
    cs.has_lookups = true
    return cs
}

// ClusterShaper::shape: the glyphs of the characters [at, at + len) of
// ah_chars, substituted by the style's feature. Leaves `out` empty when the
// feature substitutes nothing.
pub fn ah_cluster_shaper_t.shape(*self, int at, int len, ptr<vec<int>> out) {
    frame_vec_truncate_ot(out, 0)
    var ctx = self.shaper.ctx
    var i = 0
    for i < len {
        (*out).push(ctx.map(ah_chars[at + i] as int))
        i += 1
    }
    if !self.has_lookups {
        if !self.shaper.best_effort && (*out).len() > 1 {
            frame_vec_truncate_ot(out, 0)
        }
        return
    }
    var did_subst = false
    var l = 0
    for l < self.lookups.len() {
        var glyph_ix = 0
        for glyph_ix < (*out).len() {
            if self.apply_lookup(self.lookups[l], out, glyph_ix, 0) { did_subst = true }
            glyph_ix += 1
        }
        l += 1
    }
    if !did_subst {
        frame_vec_truncate_ot(out, 0)
    }
}

// ClusterShaper::apply_lookup: single substitutions only.
fn ah_cluster_shaper_t.apply_lookup(*self, int lookup_index, ptr<vec<int>> cluster, int glyph_ix, int depth):bool {
    if depth > AH_MAX_NESTING_DEPTH { return false }
    if glyph_ix >= (*cluster).len() { return false }
    var shaper = self.shaper
    var f = shaper.ctx.f
    var offsets = vec<int>.alloc(&ac.heap, 0, 0)
    var kind = shaper.subtables(lookup_index, &offsets)
    var done = false
    if kind == 1 {
        var glyph = (*cluster)[glyph_ix]
        var s = 0
        for s < offsets.len() && !done {
            var t = offsets[s]
            var format = ot_u16(f, t)
            var cov = ot_rel16(f, t, t + 2)
            if format == 1 {
                if ah_coverage_get(f, cov, glyph) >= 0 {
                    (*cluster)[glyph_ix] = ah_single_subst1(glyph, ot_i16(f, t + 4))
                    done = true
                }
            } else if format == 2 {
                var cov_ix = ah_coverage_get(f, cov, glyph)
                if cov_ix >= 0 && cov_ix < ot_u16(f, t + 4) {
                    (*cluster)[glyph_ix] = ot_u16(f, t + 6 + 2 * cov_ix)
                    done = true
                }
            }
            s += 1
        }
    }
    offsets.deinit()
    return done
}

// GsubHandler.
type ah_gsub_handler_t = struct {
    ptr<ah_shaper_t> shaper
    int style
    ptr<vec<int>> glyph_styles
    bool need_blue_substs
    int min_gid
    int max_gid
    int lookup_depth
    ptr<vec<u8>> visited
}

// VisitedLookupSet::insert.
fn ah_gsub_handler_t.visit(*self, int lookup_index):bool {
    var byte_ix = lookup_index / 8
    var mask = 1 << (lookup_index % 8)
    var v = *self.visited
    if byte_ix >= v.len() { return false }
    var b = v[byte_ix] as int
    if (b & mask) != 0 { return false }
    v[byte_ix] = (b | mask) as u8
    return true
}

// process_lookup: false for ProcessLookupError::ExceededMaxDepth.
fn ah_gsub_handler_t.process_lookup(*self, int lookup_index):bool {
    if self.lookup_depth == AH_MAX_NESTING_DEPTH { return false }
    if !self.visit(lookup_index) { return true }
    self.lookup_depth += 1
    var result = self.process_lookup_inner(lookup_index)
    self.lookup_depth -= 1
    return result
}

fn ah_gsub_handler_t.capture_glyph(*self, int gid) {
    var styles = *self.glyph_styles
    if gid < 0 || gid >= styles.len() { return }
    styles[gid] = styles[gid] | AH_GLYPH_FROM_GSUB_OUTPUT
    if gid < self.min_gid { self.min_gid = gid }
    if gid > self.max_gid { self.max_gid = gid }
}

// check_blue_coverage: blue substitutions are not needed once a character
// of a blue string maps to a covered glyph.
fn ah_gsub_handler_t.check_blue_coverage(*self, int cov) {
    if cov == 0 { return }
    var ctx = self.shaper.ctx
    var f = ctx.f
    var script = ah_style_script[self.style] as int
    var first = ah_script_blue_first[script] as int
    var count = ah_script_blue_count[script] as int
    var b = 0
    for b < count {
        var at = ah_blue_off[first + b] as int
        var len = ah_blue_len[first + b] as int
        var i = 0
        for i < len {
            var gid = ctx.map(ah_chars[at + i] as int)
            if gid != 0 && ah_coverage_get(f, cov, gid) >= 0 {
                self.need_blue_substs = false
                return
            }
            i += 1
        }
        b += 1
    }
}

// The lookup records [at, at + count) of a contextual rule, processed.
fn ah_gsub_handler_t.process_records(*self, int at, int count):bool {
    if !self.shaper.spend(count) { return false }
    var f = self.shaper.ctx.f
    var i = 0
    for i < count {
        if !self.process_lookup(ot_u16(f, at + 4 * i + 2)) { return false }
        i += 1
    }
    return true
}

// The rules of the rule sets at `sets` (`n` offsets from `base`), each with
// its lookup records found by `rule_records`.
fn ah_gsub_handler_t.process_rule_sets(*self, int base, int sets, int n, bool chained):bool {
    var f = self.shaper.ctx.f
    var s = 0
    for s < n {
        var set = ot_rel16(f, base, sets + 2 * s)
        if set != 0 {
            var rules = ot_u16(f, set)
            var r = 0
            for r < rules {
                var rule = ot_rel16(f, set, set + 2 + 2 * r)
                if !self.shaper.spend(1) { return false }
                if rule != 0 {
                    if chained {
                        var bt = ot_u16(f, rule)
                        var at = rule + 2 + 2 * bt
                        var input = ot_u16(f, at)
                        if input > 0 { at = at + 2 + 2 * (input - 1) } else { at = at + 2 }
                        var la = ot_u16(f, at)
                        at = at + 2 + 2 * la
                        var count = ot_u16(f, at)
                        if !self.process_records(at + 2, count) { return false }
                    } else {
                        var glyphs = ot_u16(f, rule)
                        var count = ot_u16(f, rule + 2)
                        var at = rule + 4
                        if glyphs > 0 { at = at + 2 * (glyphs - 1) }
                        if !self.process_records(at, count) { return false }
                    }
                }
                r += 1
            }
        }
        s += 1
    }
    return true
}

fn ah_gsub_handler_t.process_lookup_inner(*self, int lookup_index):bool {
    var shaper = self.shaper
    var f = shaper.ctx.f
    var offsets = vec<int>.alloc(&ac.heap, 0, 0)
    var kind = shaper.subtables(lookup_index, &offsets)
    var ok = true
    var s = 0
    for s < offsets.len() && ok && shaper.spend(1) {
        var t = offsets[s]
        var format = ot_u16(f, t)
        if kind == 1 {
            var cov = ot_rel16(f, t, t + 2)
            if format == 1 {
                if cov != 0 {
                    var delta = ot_i16(f, t + 4)
                    var glyphs = vec<int>.alloc(&ac.heap, 0, 0)
                    shaper.coverage_glyphs(cov, &glyphs)
                    var g = 0
                    for g < glyphs.len() {
                        self.capture_glyph(ah_single_subst1(glyphs[g], delta))
                        g += 1
                    }
                    glyphs.deinit()
                    if self.need_blue_substs && self.lookup_depth == 1 { self.check_blue_coverage(cov) }
                }
            } else if format == 2 {
                var n = ot_u16(f, t + 4)
                var g = 0
                for g < n && shaper.spend(1) {
                    self.capture_glyph(ot_u16(f, t + 6 + 2 * g))
                    g += 1
                }
                if self.need_blue_substs && self.lookup_depth == 1 { self.check_blue_coverage(cov) }
            }
        } else if kind == 2 {
            if format == 1 {
                var n = ot_u16(f, t + 4)
                var q = 0
                for q < n {
                    var seq = ot_rel16(f, t, t + 6 + 2 * q)
                    if seq != 0 {
                        var m = ot_u16(f, seq)
                        if !shaper.spend(m) { break }
                        var g = 0
                        for g < m {
                            self.capture_glyph(ot_u16(f, seq + 2 + 2 * g))
                            g += 1
                        }
                    }
                    q += 1
                }
                if self.need_blue_substs && self.lookup_depth == 1 { self.check_blue_coverage(ot_rel16(f, t, t + 2)) }
            }
        } else if kind == 3 {
            if format == 1 {
                var n = ot_u16(f, t + 4)
                var q = 0
                for q < n {
                    var set = ot_rel16(f, t, t + 6 + 2 * q)
                    if set != 0 {
                        var m = ot_u16(f, set)
                        if !shaper.spend(m) { break }
                        var g = 0
                        for g < m {
                            self.capture_glyph(ot_u16(f, set + 2 + 2 * g))
                            g += 1
                        }
                    }
                    q += 1
                }
            }
        } else if kind == 4 {
            if format == 1 {
                var n = ot_u16(f, t + 4)
                var q = 0
                for q < n {
                    var set = ot_rel16(f, t, t + 6 + 2 * q)
                    if set != 0 {
                        var m = ot_u16(f, set)
                        if !shaper.spend(m) { break }
                        var g = 0
                        for g < m {
                            var lig = ot_rel16(f, set, set + 2 + 2 * g)
                            if lig != 0 { self.capture_glyph(ot_u16(f, lig)) }
                            g += 1
                        }
                    }
                    q += 1
                }
            }
        } else if kind == 5 {
            if format == 1 {
                ok = self.process_rule_sets(t, t + 6, ot_u16(f, t + 4), false)
            } else if format == 2 {
                ok = self.process_rule_sets(t, t + 8, ot_u16(f, t + 6), false)
            } else if format == 3 {
                var glyphs = ot_u16(f, t + 2)
                var count = ot_u16(f, t + 4)
                ok = self.process_records(t + 6 + 2 * glyphs, count)
            }
        } else if kind == 6 {
            if format == 1 {
                ok = self.process_rule_sets(t, t + 6, ot_u16(f, t + 4), true)
            } else if format == 2 {
                ok = self.process_rule_sets(t, t + 12, ot_u16(f, t + 10), true)
            } else if format == 3 {
                var at = t + 2
                var bt = ot_u16(f, at)
                at = at + 2 + 2 * bt
                var input = ot_u16(f, at)
                at = at + 2 + 2 * input
                var la = ot_u16(f, at)
                at = at + 2 + 2 * la
                var count = ot_u16(f, at)
                ok = self.process_records(at + 2, count)
            }
        } else if kind == 8 {
            if format == 1 {
                var at = t + 4
                var bt = ot_u16(f, at)
                at = at + 2 + 2 * bt
                var la = ot_u16(f, at)
                at = at + 2 + 2 * la
                var n = ot_u16(f, at)
                var g = 0
                for g < n && shaper.spend(1) {
                    self.capture_glyph(ot_u16(f, at + 2 + 2 * g))
                    g += 1
                }
            }
        }
        s += 1
    }
    offsets.deinit()
    return ok
}

// GsubHandler::finish: the range of glyphs reached, unless the style needs
// blue substitutions it did not find. (-1, -1) for none.
fn ah_gsub_handler_t.finish(*self):(int, int) {
    var v = *self.visited
    var i = 0
    for i < v.len() {
        v[i] = 0 as u8
        i += 1
    }
    var styles = *self.glyph_styles
    if self.min_gid > self.max_gid || styles.len() == 0 { return (-1, -1) }
    if self.need_blue_substs {
        var g = self.min_gid
        for g <= self.max_gid && g < styles.len() {
            styles[g] = styles[g] & ~AH_GLYPH_FROM_GSUB_OUTPUT
            g += 1
        }
        return (-1, -1)
    }
    return (self.min_gid, self.max_gid + 1)
}

// Shaper::compute_coverage: gives the glyphs the style's script (or the
// default script) substitutes to the style.
pub fn ah_shaper_t.compute_coverage(*self, int style, int kind, ptr<vec<int>> glyph_styles, ptr<vec<u8>> visited):bool {
    if self.gsub == 0 { return false }
    var f = self.ctx.f
    var script_list = ot_script_list(f, 0)
    var feature_list = ot_feature_list(f, 0)
    var lookup_list = ot_lookup_list(f, 0)
    if script_list == 0 || feature_list == 0 || lookup_list == 0 { return false }
    [int; 3] script_tags = [0, 0, 0]
    var tags = ot_script_tags(ah_script_tag[ah_style_script[style] as int])
    var k = 0
    for k < tags.n && k < 3 {
        script_tags[k] = tags.v[k] as int
        k += 1
    }
    var dflt = 0x44464C54
    if kind == AH_COVERAGE_DEFAULT {
        if script_tags[0] == 0 {
            script_tags[0] = dflt
        } else if script_tags[1] == 0 {
            script_tags[1] = dflt
        } else if script_tags[1] != dflt {
            script_tags[2] = dflt
        }
    } else {
        // NON_STANDARD_TAGS: Khms, Latb, Latp.
        if script_tags[0] == 0x4B686D73 || script_tags[0] == 0x4C617462 || script_tags[0] == 0x4C617470 { return false }
    }
    var feature_tag = ah_style_feature[style] as int
    var handler = ah_gsub_handler_t{shaper: self, style: style, glyph_styles: glyph_styles, need_blue_substs: feature_tag != 0, min_gid: (*glyph_styles).len(), visited: visited}
    var lookups = vec<int>.alloc(&ac.heap, 0, 0)
    var t = 0
    for t < 3 {
        var tag = script_tags[t]
        var script_index = -1
        if tag != 0 { script_index = ot_script_index_for_tag(f, script_list, tag as u32) }
        var script = 0
        if script_index >= 0 { script = ot_script_offset(f, 0, script_index) }
        if script != 0 {
            var langs = ot_u16(f, script + 2)
            var l = 0
            for l <= langs {
                // The language systems, then the default one.
                var lang_sys = 0
                if l < langs {
                    lang_sys = ot_rel16(f, script, script + 4 + l * 6 + 4)
                } else {
                    lang_sys = ot_rel16(f, script, script)
                }
                if lang_sys != 0 {
                    var n = ot_u16(f, lang_sys + 4)
                    var i = 0
                    for i < n && self.spend(1) {
                        var feature_ix = ot_u16(f, lang_sys + 6 + 2 * i)
                        if feature_ix < ot_u16(f, feature_list) {
                            var rec_tag = ot_feature_tag(f, 0, feature_ix) as int
                            if feature_tag == rec_tag || feature_tag == 0 {
                                frame_vec_truncate_ot(&lookups, 0)
                                if self.lookup_indices(feature_ix, true, &lookups) {
                                    var j = 0
                                    for j < lookups.len() {
                                        handler.process_lookup(lookups[j])
                                        j += 1
                                    }
                                }
                            }
                        }
                        i += 1
                    }
                }
                l += 1
            }
        }
        t += 1
    }
    lookups.deinit()
    var range = handler.finish()
    if range[0] < 0 { return false }
    var result = false
    var styles = *glyph_styles
    var g = range[0]
    for g < range[1] {
        if ah_glyph_style_assign_gsub_output(&styles[g], style) { result = true }
        g += 1
    }
    return result
}
