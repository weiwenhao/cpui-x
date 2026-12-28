mod render

import allocator as ac

// The OpenType lookup engine, ported from harfrust 0.16.2 src/ot/apply.rs,
// src/ot/layout.rs (apply_string) and src/ot/lookup/{mod,gsub,context}.rs.
// Lookups and subtables come from font_lookup_get (font_coverage.x), which
// resolves extensions and caches coverage. Glyph flags are not produced.

const OT_MATCH_NONE = 0
const OT_MATCH_GLYPH = 1
const OT_MATCH_ALWAYS = 2
const OT_MATCH_CLASS = 3
const OT_MATCH_COVERAGE = 4

const OT_RESULT_MATCH = 0
const OT_RESULT_NOT = 1
const OT_RESULT_SKIP = 2

const OT_SKIP_NO = 0
const OT_SKIP_YES = 1
const OT_SKIP_MAYBE = 2

const OT_LOOKUP_RIGHT_TO_LEFT = 0x1
const OT_LOOKUP_IGNORE_MARKS = 0x8
const OT_LOOKUP_IGNORE_FLAGS = 0xE

type ot_matcher_t = struct {
    int lookup_props
    u32 mask
    bool ignore_zwnj
    bool ignore_zwj
    bool ignore_hidden
    bool per_syllable
}

type ot_skippy_t = struct {
    bool context
    int lookup_props
    int match_kind
    int match_table
    int match_sub
    font_class_t cls
    int buf_idx
    int buf_len
    int syllable
}

type ot_apply_t = struct {
    font_sfnt_t face
    anyptr data
    int len
    ptr<ot_buffer_t> buffer
    bool gpos
    u32 lookup_mask
    bool per_syllable
    int lookup_index
    int lookup_props
    int nesting_level_left
    bool auto_zwnj
    bool auto_zwj
    bool random
    int random_state
    int last_base
    int last_base_until
    ot_matcher_t matcher
    ot_matcher_t context_matcher
    vec<u32> positions
    int pos_base
    int match_positions_len
    bool has_glyph_classes
    int var_store
    font_coords_t coords
}

fn ot_apply_new():ot_apply_t {
    return ot_apply_t{positions: vec<u32>.alloc(&ac.heap, 0 as u32, 64 * (OT_MAX_NESTING_LEVEL + 2))}
}

// Resets the context for a table pass over buffer with face.
fn ot_apply_t.start(*self, font_sfnt_t face, ptr<ot_buffer_t> buffer, bool gpos):void {
    self.face = face
    self.data = face.data
    self.len = face.len
    self.buffer = buffer
    self.gpos = gpos
    self.lookup_mask = 1
    self.per_syllable = false
    self.lookup_index = 0xFFFF
    self.lookup_props = 0xFFFFFFFF
    self.nesting_level_left = OT_MAX_NESTING_LEVEL
    self.auto_zwnj = true
    self.auto_zwj = true
    self.random = false
    self.random_state = 1
    self.last_base = -1
    self.last_base_until = 0
    self.pos_base = 0
    self.match_positions_len = 0
    self.has_glyph_classes = ot_has_glyph_classes(face)
    self.var_store = ot_gdef_var_store(face)
    self.coords = ot_coords_of(face)
    self.update_matchers()
}

fn ot_apply_t.r16(*self, int off):int { return font_sfnt_u16(self.data, self.len, off) }
fn ot_apply_t.ri16(*self, int off):int { return font_sfnt_i16(self.data, self.len, off) }

fn ot_apply_t.rel(*self, int base, int field):int {
    var rel = font_sfnt_u16(self.data, self.len, field)
    if rel <= 0 { return 0 }
    return base + rel
}

fn ot_apply_t.mp(*self, int i):int { return self.positions[self.pos_base + i] as int }
fn ot_apply_t.set_mp(*self, int i, int v):void { self.positions[self.pos_base + i] = v as u32 }

fn ot_apply_t.set_lookup_mask(*self, u32 mask):void {
    self.lookup_mask = mask
    self.last_base = -1
    self.last_base_until = 0
}

fn ot_apply_t.random_number(*self):int {
    self.random_state = ((self.random_state * 48271) & 0xFFFFFFFF) % 2147483647
    return self.random_state
}

fn ot_apply_t.make_matcher(*self, bool context):ot_matcher_t {
    var m = ot_matcher_t{lookup_props: self.lookup_props}
    m.ignore_zwnj = self.gpos || (context && self.auto_zwnj)
    m.ignore_zwj = context || self.auto_zwj
    m.ignore_hidden = self.gpos
    if context { m.mask = 0xFFFFFFFF as u32 } else { m.mask = self.lookup_mask }
    m.per_syllable = !self.gpos && self.per_syllable
    return m
}

fn ot_apply_t.update_matchers(*self):void {
    self.matcher = self.make_matcher(false)
    self.context_matcher = self.make_matcher(true)
}

fn ot_apply_t.check_glyph_property(*self, ptr<ot_info_t> info, int match_props):bool {
    var gp = info.glyph_props as int
    if (gp & match_props & OT_LOOKUP_IGNORE_FLAGS) != 0 { return false }
    if (gp & OT_GPROPS_MARK) != 0 {
        if (match_props & 0x10) != 0 { return ot_is_mark_glyph(self.face, info.glyph as int, (match_props >> 16) & 0xFFFF) }
        if (match_props & 0xFF00) != 0 { return (match_props & 0xFF00) == (gp & 0xFF00) }
    }
    return true
}

// --- skipping iterator -------------------------------------------------------

fn ot_apply_t.skippy(*self, bool context, int kind, int table, int sub):ot_skippy_t {
    var it = ot_skippy_t{context: context, match_kind: kind, match_table: table, match_sub: sub, buf_len: self.buffer.len}
    if context { it.lookup_props = self.context_matcher.lookup_props } else { it.lookup_props = self.matcher.lookup_props }
    if kind == OT_MATCH_CLASS && table > 0 { it.cls = font_class_read(self.data, self.len, table) }
    return it
}

fn ot_apply_t.may_skip(*self, ptr<ot_skippy_t> it, ptr<ot_info_t> info):int {
    if !self.check_glyph_property(info, it.lookup_props) { return OT_SKIP_YES }
    var m = &self.matcher
    if it.context { m = &self.context_matcher }
    if info.is_default_ignorable() && (m.ignore_zwnj || !info.is_zwnj()) && (m.ignore_zwj || !info.is_zwj()) && (m.ignore_hidden || !info.is_hidden()) {
        return OT_SKIP_MAYBE
    }
    return OT_SKIP_NO
}

fn ot_apply_t.match_func(*self, ptr<ot_skippy_t> it, ptr<ot_info_t> info, int value):bool {
    var kind = it.match_kind
    if kind == OT_MATCH_GLYPH { return (info.glyph as int) == value }
    if kind == OT_MATCH_ALWAYS { return true }
    if kind == OT_MATCH_CLASS { return it.cls.get(self.data, info.glyph as int) == value }
    var cov = self.rel(it.match_sub, it.match_table + 2 * value)
    if cov == 0 { return false }
    return font_coverage_read(self.data, self.len, cov).get(self.data, self.len, info.glyph as int) >= 0
}

fn ot_apply_t.match_info(*self, ptr<ot_skippy_t> it, ptr<ot_info_t> info, int value):int {
    var m = &self.matcher
    if it.context { m = &self.context_matcher }
    if m.per_syllable && it.syllable != 0 && it.syllable != (info.syllable as int) { return OT_RESULT_NOT }
    var skip = self.may_skip(it, info)
    if skip == OT_SKIP_YES { return OT_RESULT_SKIP }
    var may = 2
    if (info.mask & m.mask) == 0 {
        may = 0
    } else if it.match_kind != OT_MATCH_NONE {
        if self.match_func(it, info, value) { may = 1 } else { may = 0 }
    }
    if may == 1 || (may == 2 && skip == OT_SKIP_NO) { return OT_RESULT_MATCH }
    if skip == OT_SKIP_NO { return OT_RESULT_NOT }
    return OT_RESULT_SKIP
}

fn ot_apply_t.reset(*self, ptr<ot_skippy_t> it, int start):void {
    it.buf_idx = start
    it.buf_len = self.buffer.len
    if self.buffer.idx < self.buffer.len { it.syllable = self.buffer.info[self.buffer.idx].syllable as int }
}

fn ot_apply_t.reset_back(*self, ptr<ot_skippy_t> it, int start):void {
    it.buf_idx = start
    if self.buffer.idx < self.buffer.len { it.syllable = self.buffer.info[self.buffer.idx].syllable as int }
}

fn ot_apply_t.next(*self, ptr<ot_skippy_t> it, int value):bool {
    var stop = it.buf_len - 1
    for it.buf_idx < stop {
        it.buf_idx += 1
        var r = self.match_info(it, &self.buffer.info[it.buf_idx], value)
        if r == OT_RESULT_MATCH { return true }
        if r == OT_RESULT_NOT { return false }
    }
    return false
}

fn ot_apply_t.prev(*self, ptr<ot_skippy_t> it, int value):bool {
    for it.buf_idx > 0 {
        it.buf_idx -= 1
        var r = self.match_info(it, self.buffer.out(it.buf_idx), value)
        if r == OT_RESULT_MATCH { return true }
        if r == OT_RESULT_NOT { return false }
    }
    return false
}

// --- sequence matching ---------------------------------------------------------

// The i-th value of a rule sequence: a u16 array at `at`, or the index itself.
fn ot_apply_t.seq(*self, int at, bool indices, int i):int {
    if indices { return i }
    return font_sfnt_u16(self.data, self.len, at + 2 * i)
}

fn ot_apply_t.match_input(*self, int n, int at, bool indices, int kind, int table, int sub, ptr<int> end_position, ptr<int> total_component_count):bool {
    var buffer = self.buffer
    var count = n + 1
    if count == 1 {
        *end_position = buffer.idx + 1
        self.match_positions_len = 1
        self.set_mp(0, buffer.idx)
        if total_component_count != null { *total_component_count = buffer.info[buffer.idx].lig_num_comps() }
        return true
    }
    if count > OT_MAX_CONTEXT_LENGTH { return false }
    self.match_positions_len = count
    var it = self.skippy(false, kind, table, sub)
    self.reset(&it, buffer.idx)
    var first = buffer.info[buffer.idx]
    var first_lig_id = first.lig_id()
    var first_lig_comp = first.lig_comp()
    var total = 0
    var ligbase = 0
    var i = 0
    for i < n {
        if !self.next(&it, self.seq(at, indices, i)) {
            *end_position = it.buf_idx + 1
            return false
        }
        self.set_mp(i + 1, it.buf_idx)
        var cur_info = &buffer.info[it.buf_idx]
        var this_lig_id = cur_info.lig_id()
        var this_lig_comp = cur_info.lig_comp()
        if first_lig_id != 0 && first_lig_comp != 0 {
            if first_lig_id != this_lig_id || first_lig_comp != this_lig_comp {
                if ligbase == 0 {
                    var j = buffer.out_len
                    var found = false
                    for j > 0 {
                        var o = buffer.out(j - 1)
                        if o.lig_id() != first_lig_id { break }
                        j -= 1
                        if o.lig_comp() == 0 {
                            found = true
                            break
                        }
                    }
                    if found && self.may_skip(&it, buffer.out(j)) == OT_SKIP_YES { ligbase = 2 } else { ligbase = 1 }
                }
                if ligbase == 1 { return false }
            }
        } else if this_lig_id != 0 && this_lig_comp != 0 && this_lig_id != first_lig_id {
            return false
        }
        total += cur_info.lig_num_comps_in_ligation()
        i += 1
    }
    *end_position = it.buf_idx + 1
    if total_component_count != null { *total_component_count = total + first.lig_num_comps() }
    self.set_mp(0, buffer.idx)
    return true
}

fn ot_apply_t.match_backtrack(*self, int n, int at, bool indices, int kind, int table, int sub, ptr<int> match_start):bool {
    if n == 0 {
        *match_start = self.buffer.backtrack_len()
        return true
    }
    var it = self.skippy(true, kind, table, sub)
    self.reset_back(&it, self.buffer.backtrack_len())
    var i = 0
    for i < n {
        if !self.prev(&it, self.seq(at, indices, i)) { return false }
        i += 1
    }
    *match_start = it.buf_idx
    return true
}

fn ot_apply_t.match_lookahead(*self, int n, int at, bool indices, int kind, int table, int sub, int start_index, ptr<int> end_index):bool {
    if n == 0 {
        *end_index = start_index
        return true
    }
    var it = self.skippy(true, kind, table, sub)
    self.reset(&it, start_index - 1)
    var i = 0
    for i < n {
        if !self.next(&it, self.seq(at, indices, i)) { return false }
        i += 1
    }
    *end_index = it.buf_idx + 1
    return true
}

fn ot_apply_t.move_positions(*self, int from, int to, int count):void {
    if count <= 0 || from == to { return }
    if to > from {
        var k = count - 1
        for k >= 0 {
            self.set_mp(to + k, self.mp(from + k))
            k -= 1
        }
    } else {
        var k = 0
        for k < count {
            self.set_mp(to + k, self.mp(from + k))
            k += 1
        }
    }
}

// Applies the SequenceLookupRecords at `records` to the matched input.
fn ot_apply_t.apply_lookup(*self, int input_len, int match_end, int records, int record_count):void {
    var buffer = self.buffer
    var count = input_len + 1
    var backtrack_len = buffer.backtrack_len()
    var delta0 = backtrack_len - buffer.idx
    var j = 0
    for j < count {
        self.set_mp(j, self.mp(j) + delta0)
        j += 1
    }
    var end = backtrack_len + match_end - buffer.idx
    var r = 0
    for r < record_count {
        if !buffer.successful { break }
        var idx = self.r16(records + 4 * r)
        var lookup_index = self.r16(records + 4 * r + 2)
        r += 1
        if idx < 0 || idx >= count {
            buffer.charge_ops(1)
            continue
        }
        var orig_len = buffer.backtrack_len() + buffer.lookahead_len()
        if self.mp(idx) >= orig_len {
            buffer.charge_ops(1)
            continue
        }
        if !buffer.move_to(self.mp(idx)) { break }
        if buffer.max_ops <= 0 { break }
        if !self.recurse(lookup_index) { continue }
        var new_len = buffer.backtrack_len() + buffer.lookahead_len()
        var delta = new_len - orig_len
        if delta == 0 { continue }
        end += delta
        if end < self.mp(idx) {
            delta += self.mp(idx) - end
            end = self.mp(idx)
        }
        var next = idx + 1
        if delta > 0 {
            if delta + count > OT_MAX_CONTEXT_LENGTH { break }
        } else {
            if delta < next - count { delta = next - count }
            next = next - delta
        }
        self.move_positions(next, next + delta, count - next)
        next = next + delta
        count = count + delta
        self.match_positions_len = count
        j = idx + 1
        for j < next {
            self.set_mp(j, self.mp(j - 1) + 1)
            j += 1
        }
        for next < count {
            self.set_mp(next, self.mp(next) + delta)
            next += 1
        }
    }
    buffer.move_to(end)
}

fn ot_apply_t.recurse(*self, int sub_lookup_index):bool {
    if self.nesting_level_left == 0 {
        self.buffer.successful = false
        return false
    }
    self.buffer.max_ops -= 1
    if self.buffer.max_ops < 0 {
        self.buffer.successful = false
        return false
    }
    self.nesting_level_left -= 1
    var saved_props = self.lookup_props
    var saved_index = self.lookup_index
    var saved_len = self.match_positions_len
    self.pos_base += 64
    self.match_positions_len = 0
    self.lookup_index = sub_lookup_index
    var applied = false
    var scratch = font_lookup_t{}
    var lookup = font_lookup_get(self.face, !self.gpos, sub_lookup_index, &scratch)
    if lookup != null && lookup.count > 0 {
        self.lookup_props = lookup.props
        self.update_matchers()
        applied = self.walk(lookup)
    }
    self.lookup_props = saved_props
    self.lookup_index = saved_index
    self.update_matchers()
    self.pos_base -= 64
    self.match_positions_len = saved_len
    self.nesting_level_left += 1
    return applied
}

// --- substitution helpers --------------------------------------------------------

fn ot_apply_t.set_glyph_class(*self, int glyph, int class_guess, bool ligature, bool component):void {
    self.buffer.digest.include(glyph)
    var cur = &self.buffer.info[self.buffer.idx]
    var props = (cur.glyph_props as int) | OT_GPROPS_SUBSTITUTED
    if ligature {
        props |= OT_GPROPS_LIGATED
        props &= ~OT_GPROPS_MULTIPLIED
    }
    if component { props |= OT_GPROPS_MULTIPLIED }
    if self.has_glyph_classes {
        props &= OT_GPROPS_PRESERVE
        cur.glyph_props = (props | ot_glyph_props(self.face, glyph)) as u16
    } else if class_guess != 0 {
        props &= OT_GPROPS_PRESERVE
        cur.glyph_props = (props | class_guess) as u16
    } else {
        cur.glyph_props = props as u16
    }
}

fn ot_apply_t.replace_glyph(*self, int glyph):void {
    self.set_glyph_class(glyph, 0, false, false)
    self.buffer.replace_glyph(glyph)
}

fn ot_apply_t.replace_glyph_inplace(*self, int glyph):void {
    self.set_glyph_class(glyph, 0, false, false)
    self.buffer.info[self.buffer.idx].glyph = glyph as u32
}

fn ot_apply_t.replace_glyph_with_ligature(*self, int glyph, int class_guess):void {
    self.set_glyph_class(glyph, class_guess, true, false)
    self.buffer.replace_glyph(glyph)
}

fn ot_apply_t.output_glyph_for_component(*self, int glyph, int class_guess):void {
    self.set_glyph_class(glyph, class_guess, false, true)
    self.buffer.output_glyph(glyph)
}

fn ot_apply_t.ligate_input(*self, int count, int match_end, int total_component_count, int lig_glyph):void {
    var buffer = self.buffer
    var first = &buffer.info[self.mp(0)]
    var is_base_ligature = first.is_base_glyph()
    var is_mark_ligature = first.is_mark()
    var i = 1
    for i < count {
        if !buffer.info[self.mp(i)].is_mark() {
            is_base_ligature = false
            is_mark_ligature = false
        }
        i += 1
    }
    buffer.merge_clusters(buffer.idx, match_end)
    var is_ligature = !is_base_ligature && !is_mark_ligature
    var klass = 0
    var lig_id = 0
    if is_ligature {
        klass = OT_GPROPS_LIGATURE
        lig_id = buffer.allocate_lig_id()
    }
    var cur = &buffer.info[buffer.idx]
    var last_lig_id = cur.lig_id()
    var last_num_comps = cur.lig_num_comps()
    var comps_so_far = last_num_comps
    if is_ligature {
        cur.set_lig_props_for_ligature(lig_id, total_component_count)
        if cur.gc() == OT_GC_MN { cur.set_gc(OT_GC_LO) }
    }
    self.replace_glyph_with_ligature(lig_glyph, klass)
    i = 1
    for i < count {
        for buffer.idx < self.mp(i) && buffer.successful {
            if is_ligature {
                var c = &buffer.info[buffer.idx]
                var this_comp = c.lig_comp()
                if this_comp == 0 { this_comp = last_num_comps }
                var low = this_comp
                if last_num_comps < low { low = last_num_comps }
                c.set_lig_props_for_mark(lig_id, comps_so_far - last_num_comps + low)
            }
            buffer.next_glyph()
        }
        if buffer.idx >= buffer.len { return }
        var c2 = &buffer.info[buffer.idx]
        last_lig_id = c2.lig_id()
        last_num_comps = c2.lig_num_comps_in_ligation()
        comps_so_far += last_num_comps
        buffer.idx += 1
        i += 1
    }
    if !is_mark_ligature && last_lig_id != 0 {
        var k = buffer.idx
        var walked = 0
        for k < buffer.len {
            var info = &buffer.info[k]
            if last_lig_id != info.lig_id() { break }
            walked += 1
            var this_comp = info.lig_comp()
            if this_comp == 0 { break }
            var low = this_comp
            if last_num_comps < low { low = last_num_comps }
            info.set_lig_props_for_mark(lig_id, comps_so_far - last_num_comps + low)
            k += 1
        }
        buffer.charge_ops(walked)
    }
}

// --- lookup walking -----------------------------------------------------------------

// Applies the first subtable of lookup that applies at the buffer's position.
fn ot_apply_t.walk(*self, ptr<font_lookup_t> lookup):bool {
    var buffer = self.buffer
    if buffer.idx >= buffer.len { return false }
    var glyph = buffer.info[buffer.idx].glyph as int
    var prepared = lookup.subtables.len() > 0
    var position = 0
    for position < lookup.count {
        var tmp = font_subtable_t{}
        var sub = &tmp
        if prepared {
            sub = &lookup.subtables[position]
            if sub.kind == 0 || !sub.digest.may_have(glyph) {
                position += 1
                continue
            }
        } else {
            tmp = lookup.read_subtable(self.data, position)
            if !self.gpos && ((tmp.kind == 8) != lookup.reverse) {
                position += 1
                continue
            }
        }
        position += 1
        var index = sub.index(self.data, lookup.limit, glyph)
        if index < 0 { continue }
        var applied = false
        if self.gpos {
            applied = self.apply_gpos_subtable(sub.kind, sub.format, sub.target, index)
        } else {
            applied = self.apply_gsub_subtable(sub.kind, sub.format, sub.target, index)
        }
        if applied { return true }
        if !buffer.successful { return false }
    }
    return false
}

fn ot_apply_t.apply_gsub_subtable(*self, int kind, int format, int target, int index):bool {
    if kind == 1 { return self.gsub_single(format, target, index) }
    if kind == 2 { return format == 1 && self.gsub_multiple(target, index) }
    if kind == 3 { return format == 1 && self.gsub_alternate(target, index) }
    if kind == 4 { return format == 1 && self.gsub_ligature(target, index) }
    if kind == 5 { return self.apply_context(false, format, target, index) }
    if kind == 6 { return self.apply_context(true, format, target, index) }
    if kind == 8 { return format == 1 && self.gsub_reverse_chain(target, index) }
    return false
}

fn ot_apply_t.gsub_single(*self, int format, int target, int index):bool {
    var glyph = self.buffer.info[self.buffer.idx].glyph as int
    if format == 1 {
        var delta = self.ri16(target + 4)
        self.replace_glyph((glyph + delta) & 0xFFFF)
        return true
    }
    if format == 2 {
        var count = self.r16(target + 4)
        if index >= count { return false }
        self.replace_glyph(self.r16(target + 6 + 2 * index))
        return true
    }
    return false
}

fn ot_apply_t.gsub_multiple(*self, int target, int index):bool {
    var count = self.r16(target + 4)
    if index >= count { return false }
    var seq = self.rel(target, target + 6 + 2 * index)
    if seq == 0 { return false }
    var n = self.r16(seq)
    if n < 0 { return false }
    var buffer = self.buffer
    if n == 0 {
        buffer.delete_glyph()
        return true
    }
    if n == 1 {
        self.replace_glyph(self.r16(seq + 2))
        return true
    }
    var cur = &buffer.info[buffer.idx]
    var klass = 0
    if cur.is_ligature() { klass = OT_GPROPS_BASE }
    var lig_id = cur.lig_id()
    var k = 0
    for k < n {
        if lig_id == 0 { buffer.info[buffer.idx].set_lig_props_for_component(k) }
        self.output_glyph_for_component(self.r16(seq + 2 + 2 * k), klass)
        k += 1
    }
    buffer.skip_glyph()
    return true
}

fn ot_trailing_zeros(u32 v):int {
    if v == 0 { return 32 }
    var n = 0
    var x = v
    for (x & 1) == 0 {
        x = x >> 1
        n += 1
    }
    return n
}

fn ot_apply_t.gsub_alternate(*self, int target, int index):bool {
    var count = self.r16(target + 4)
    if index >= count { return false }
    var set = self.rel(target, target + 6 + 2 * index)
    if set == 0 { return false }
    var n = self.r16(set)
    if n <= 0 { return false }
    var glyph_mask = self.buffer.info[self.buffer.idx].mask
    var alt_index = ((self.lookup_mask & glyph_mask) >> (ot_trailing_zeros(self.lookup_mask) as u32)) as int
    if alt_index == OT_MAX_VALUE && self.random {
        alt_index = self.random_number() % n + 1
    }
    if alt_index == 0 || alt_index > 65535 { return false }
    var i = alt_index - 1
    if i >= n { return false }
    self.replace_glyph(self.r16(set + 2 + 2 * i))
    return true
}

fn ot_apply_t.gsub_ligature(*self, int target, int index):bool {
    var count = self.r16(target + 4)
    if index >= count { return false }
    var set = self.rel(target, target + 6 + 2 * index)
    if set == 0 { return false }
    var n = self.r16(set)
    if n <= 0 { return false }
    // The second glyph, when it can't be skipped, rules out every ligature
    // whose first component differs (harfrust apply_ligature_set).
    var second = -1
    if n > 1 {
        var it = self.skippy(true, OT_MATCH_ALWAYS, 0, 0)
        self.reset(&it, self.buffer.idx)
        if self.next(&it, 0) {
            var info = &self.buffer.info[it.buf_idx]
            if self.may_skip(&it, info) == OT_SKIP_NO { second = info.glyph as int }
        }
    }
    var k = 0
    for k < n {
        var lig = self.rel(set, set + 2 + 2 * k)
        k += 1
        if lig == 0 { continue }
        var comp_count = self.r16(lig + 2)
        if second >= 0 && comp_count > 1 && self.r16(lig + 4) != second { continue }
        if self.apply_ligature(lig) { return true }
    }
    return false
}

fn ot_apply_t.apply_ligature(*self, int lig):bool {
    if !self.buffer.successful { return false }
    var lig_glyph = self.r16(lig)
    var comp_count = self.r16(lig + 2)
    if comp_count <= 1 {
        self.replace_glyph(lig_glyph)
        return true
    }
    var match_end = 0
    var total = 0
    if !self.match_input(comp_count - 1, lig + 4, false, OT_MATCH_GLYPH, 0, 0, &match_end, &total) { return false }
    self.ligate_input(comp_count, match_end, total, lig_glyph)
    return true
}

fn ot_apply_t.gsub_reverse_chain(*self, int target, int index):bool {
    if self.nesting_level_left != OT_MAX_NESTING_LEVEL { return false }
    var back_count = self.r16(target + 4)
    var back = target + 6
    var ahead_field = back + 2 * back_count
    var ahead_count = self.r16(ahead_field)
    var ahead = ahead_field + 2
    var subst_field = ahead + 2 * ahead_count
    var glyph_count = self.r16(subst_field)
    if index >= glyph_count { return false }
    var substitute = self.r16(subst_field + 2 + 2 * index)
    var start_index = 0
    var end_index = 0
    if self.match_backtrack(back_count, 0, true, OT_MATCH_COVERAGE, back, target, &start_index) &&
        self.match_lookahead(ahead_count, 0, true, OT_MATCH_COVERAGE, ahead, target, self.buffer.idx + 1, &end_index) {
        self.replace_glyph_inplace(substitute)
        return true
    }
    return false
}

// --- (chain) context --------------------------------------------------------------------

// One rule of a format 1 or 2 (chain) context subtable at `rule`.
fn ot_apply_t.apply_rule(*self, bool chained, int rule, int kind, int back_table, int input_table, int ahead_table):bool {
    if !self.buffer.successful { return false }
    var back_count = 0
    var back_at = 0
    var input_count = 0
    var input_at = 0
    var ahead_count = 0
    var ahead_at = 0
    var record_count = 0
    var records = 0
    if chained {
        back_count = self.r16(rule)
        back_at = rule + 2
        var input_field = back_at + 2 * back_count
        input_count = self.r16(input_field)
        input_at = input_field + 2
        var n = input_count - 1
        if n < 0 { n = 0 }
        var ahead_field = input_at + 2 * n
        ahead_count = self.r16(ahead_field)
        ahead_at = ahead_field + 2
        var record_field = ahead_at + 2 * ahead_count
        record_count = self.r16(record_field)
        records = record_field + 2
        if back_count < 0 || input_count < 0 || ahead_count < 0 || record_count < 0 { return false }
    } else {
        input_count = self.r16(rule)
        record_count = self.r16(rule + 2)
        input_at = rule + 4
        var n2 = input_count - 1
        if n2 < 0 { n2 = 0 }
        records = input_at + 2 * n2
        if input_count < 0 || record_count < 0 { return false }
    }
    var input_len = input_count - 1
    if input_len < 0 { input_len = 0 }
    var input_kind = kind
    var input_tab = input_table
    var match_end = 0
    if !self.match_input(input_len, input_at, false, input_kind, input_tab, 0, &match_end, null) { return false }
    if !chained {
        self.apply_lookup(input_len, match_end, records, record_count)
        return true
    }
    var end_index = match_end
    if !self.match_lookahead(ahead_count, ahead_at, false, kind, ahead_table, 0, match_end, &end_index) { return false }
    var start_index = self.buffer.out_len
    if !self.match_backtrack(back_count, back_at, false, kind, back_table, 0, &start_index) { return false }
    self.apply_lookup(input_len, match_end, records, record_count)
    return true
}

fn ot_apply_t.apply_rule_set(*self, bool chained, int set, int kind, int back_table, int input_table, int ahead_table):bool {
    var n = self.r16(set)
    var k = 0
    for k < n {
        var rule = self.rel(set, set + 2 + 2 * k)
        k += 1
        if rule == 0 { continue }
        if self.apply_rule(chained, rule, kind, back_table, input_table, ahead_table) { return true }
    }
    return false
}

fn ot_apply_t.apply_context(*self, bool chained, int format, int target, int index):bool {
    if format == 1 {
        var count = self.r16(target + 4)
        if index >= count { return false }
        var set = self.rel(target, target + 6 + 2 * index)
        if set == 0 { return false }
        return self.apply_rule_set(chained, set, OT_MATCH_GLYPH, 0, 0, 0)
    }
    if format == 2 {
        var back_cd = 0
        var input_cd = 0
        var ahead_cd = 0
        var sets = 0
        if chained {
            back_cd = self.rel(target, target + 4)
            input_cd = self.rel(target, target + 6)
            ahead_cd = self.rel(target, target + 8)
            sets = target + 10
        } else {
            input_cd = self.rel(target, target + 4)
            sets = target + 6
        }
        var glyph = self.buffer.info[self.buffer.idx].glyph as int
        var klass = 0
        if input_cd != 0 { klass = font_class_read(self.data, self.len, input_cd).get(self.data, glyph) }
        var count = self.r16(sets)
        if klass >= count { return false }
        var set = self.rel(target, sets + 2 + 2 * klass)
        if set == 0 { return false }
        return self.apply_class_rule_set(chained, set, back_cd, input_cd, ahead_cd)
    }
    if format == 3 { return self.apply_context3(chained, target) }
    return false
}

// Format 2 rule sets match each sequence against its own class definition.
fn ot_apply_t.apply_class_rule_set(*self, bool chained, int set, int back_cd, int input_cd, int ahead_cd):bool {
    var n = self.r16(set)
    var k = 0
    for k < n {
        var rule = self.rel(set, set + 2 + 2 * k)
        k += 1
        if rule == 0 { continue }
        if self.apply_class_rule(chained, rule, back_cd, input_cd, ahead_cd) { return true }
    }
    return false
}

fn ot_apply_t.apply_class_rule(*self, bool chained, int rule, int back_cd, int input_cd, int ahead_cd):bool {
    if !self.buffer.successful { return false }
    var back_count = 0
    var back_at = 0
    var input_count = 0
    var input_at = 0
    var ahead_count = 0
    var ahead_at = 0
    var record_count = 0
    var records = 0
    if chained {
        back_count = self.r16(rule)
        back_at = rule + 2
        var input_field = back_at + 2 * back_count
        input_count = self.r16(input_field)
        input_at = input_field + 2
        var n = input_count - 1
        if n < 0 { n = 0 }
        var ahead_field = input_at + 2 * n
        ahead_count = self.r16(ahead_field)
        ahead_at = ahead_field + 2
        var record_field = ahead_at + 2 * ahead_count
        record_count = self.r16(record_field)
        records = record_field + 2
        if back_count < 0 || input_count < 0 || ahead_count < 0 || record_count < 0 { return false }
    } else {
        input_count = self.r16(rule)
        record_count = self.r16(rule + 2)
        input_at = rule + 4
        var n2 = input_count - 1
        if n2 < 0 { n2 = 0 }
        records = input_at + 2 * n2
        if input_count < 0 || record_count < 0 { return false }
    }
    var input_len = input_count - 1
    if input_len < 0 { input_len = 0 }
    var match_end = 0
    if !self.match_input(input_len, input_at, false, OT_MATCH_CLASS, input_cd, 0, &match_end, null) { return false }
    if !chained {
        self.apply_lookup(input_len, match_end, records, record_count)
        return true
    }
    var end_index = match_end
    if !self.match_lookahead(ahead_count, ahead_at, false, OT_MATCH_CLASS, ahead_cd, 0, match_end, &end_index) { return false }
    var start_index = self.buffer.out_len
    if !self.match_backtrack(back_count, back_at, false, OT_MATCH_CLASS, back_cd, 0, &start_index) { return false }
    self.apply_lookup(input_len, match_end, records, record_count)
    return true
}

fn ot_apply_t.apply_context3(*self, bool chained, int target):bool {
    var back_count = 0
    var back = 0
    var input_count = 0
    var inputs = 0
    var ahead_count = 0
    var ahead = 0
    var record_count = 0
    var records = 0
    if chained {
        back_count = self.r16(target + 2)
        back = target + 4
        var input_field = back + 2 * back_count
        input_count = self.r16(input_field)
        inputs = input_field + 2
        var ahead_field = inputs + 2 * input_count
        ahead_count = self.r16(ahead_field)
        ahead = ahead_field + 2
        var record_field = ahead + 2 * ahead_count
        record_count = self.r16(record_field)
        records = record_field + 2
    } else {
        input_count = self.r16(target + 2)
        record_count = self.r16(target + 4)
        inputs = target + 6
        records = inputs + 2 * input_count
    }
    if input_count <= 0 || back_count < 0 || ahead_count < 0 || record_count < 0 { return false }
    // The first input coverage is the subtable's coverage; the rest are matched.
    var rest = inputs + 2
    var input_len = input_count - 1
    var match_end = 0
    var input_matches = self.match_input(input_len, 0, true, OT_MATCH_COVERAGE, rest, target, &match_end, null)
    if !chained {
        if !input_matches { return false }
        self.apply_lookup(input_len, match_end, records, record_count)
        return true
    }
    if !input_matches { return false }
    var end_index = match_end
    if !self.match_lookahead(ahead_count, 0, true, OT_MATCH_COVERAGE, ahead, target, match_end, &end_index) { return false }
    var start_index = self.buffer.out_len
    if !self.match_backtrack(back_count, 0, true, OT_MATCH_COVERAGE, back, target, &start_index) { return false }
    self.apply_lookup(input_len, match_end, records, record_count)
    return true
}

// --- string application --------------------------------------------------------------

fn ot_apply_t.apply_forward(*self, ptr<font_lookup_t> lookup):bool {
    var buffer = self.buffer
    var ret = false
    var digest = lookup.digest
    if lookup.subtables.len() == 0 { digest.fill() }
    var mask = self.lookup_mask
    var props = self.lookup_props
    for buffer.successful {
        var j = buffer.idx
        for j < buffer.len {
            var info = &buffer.info[j]
            if digest.may_have(info.glyph as int) && (info.mask & mask) != 0 && self.check_glyph_property(info, props) { break }
            j += 1
        }
        if j > buffer.idx { buffer.next_glyphs(j - buffer.idx) }
        if buffer.idx >= buffer.len { break }
        if self.walk(lookup) {
            ret = true
        } else {
            buffer.next_glyph()
        }
    }
    return ret
}

fn ot_apply_t.apply_backward(*self, ptr<font_lookup_t> lookup):bool {
    var buffer = self.buffer
    var ret = false
    var digest = lookup.digest
    if lookup.subtables.len() == 0 { digest.fill() }
    var mask = self.lookup_mask
    var props = self.lookup_props
    for true {
        var k = buffer.idx
        for k >= 0 {
            var info = &buffer.info[k]
            if digest.may_have(info.glyph as int) && (info.mask & mask) != 0 && self.check_glyph_property(info, props) { break }
            k -= 1
        }
        if k < 0 {
            buffer.idx = 0
            break
        }
        buffer.idx = k
        if self.walk(lookup) { ret = true }
        if !buffer.successful { break }
        if k == 0 { break }
        buffer.idx = k - 1
    }
    return ret
}

fn ot_apply_t.apply_string(*self, ptr<font_lookup_t> lookup):bool {
    var buffer = self.buffer
    if buffer.len == 0 || self.lookup_mask == 0 { return false }
    if !buffer.charge_ops(buffer.len / 16) { return false }
    self.lookup_props = lookup.props
    self.update_matchers()
    var ret = false
    if !lookup.reverse || self.gpos {
        if !self.gpos { buffer.clear_output() }
        buffer.idx = 0
        ret = self.apply_forward(lookup)
        if !self.gpos { buffer.sync() }
    } else {
        buffer.idx = buffer.len - 1
        ret = self.apply_backward(lookup)
    }
    return ret
}
