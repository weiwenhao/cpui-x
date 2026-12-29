mod font

import allocator as ac

// GPOS lookups, ported from harfrust 0.16.2 src/ot/lookup/gpos.rs and
// src/ot/gpos/mod.rs. Positions are in font units times 64 (cpui scales by
// upem * 64), so scale_x(v) = v * 64.

fn ot_scale_i(int v):int { return v * 64 }

// round(v * 64) with harfbuzz's _hb_roundf (round half up, in f64).
fn ot_scale_f(f32 v):int { return font_var_round64(v) }

fn ot_round_f(f32 v):int {
    var x = (v as f64) + 0.5
    var t = x as int
    if (t as f64) > x { t -= 1 }
    return t
}

fn ot_sat32(int v):int {
    if v > 2147483647 { return 2147483647 }
    if v < -2147483648 { return -2147483648 }
    return v
}

fn ot_value_size(int format):int {
    var n = 0
    var f = format & 0xFF
    for f != 0 {
        n += f & 1
        f = f >> 1
    }
    return n * 2
}

fn ot_apply_t.device_delta(*self, int base, int field):f32 {
    if self.var_store == 0 { return 0.0 }
    var device = font_sfnt_u16(self.data, self.len, field)
    if device <= 0 { return 0.0 }
    return font_var_device_delta(self.face, base, device, self.coords)
}

// Adds the value record at `at` (format `format`, devices relative to `base`)
// to the position of glyph idx.
fn ot_apply_t.apply_value(*self, int idx, int at, int format, int base):void {
    if format == 0 || idx < 0 || idx >= self.buffer.len { return }
    var horizontal = ot_dir_is_horizontal(self.buffer.direction)
    var pos = &self.buffer.pos[idx]
    var cursor = at
    if (format & 0x1) != 0 {
        pos.x_offset = ot_sat32((pos.x_offset as int) + ot_scale_i(self.ri16(cursor))) as i32
        cursor += 2
    }
    if (format & 0x2) != 0 {
        pos.y_offset = ot_sat32((pos.y_offset as int) + ot_scale_i(self.ri16(cursor))) as i32
        cursor += 2
    }
    if (format & 0x4) != 0 {
        if horizontal { pos.x_advance = ot_sat32((pos.x_advance as int) + ot_scale_i(self.ri16(cursor))) as i32 }
        cursor += 2
    }
    if (format & 0x8) != 0 {
        if !horizontal { pos.y_advance = ot_sat32((pos.y_advance as int) - ot_scale_i(self.ri16(cursor))) as i32 }
        cursor += 2
    }
    if (format & 0xF0) == 0 || self.var_store == 0 { return }
    if (format & 0x10) != 0 {
        pos.x_offset = ot_sat32((pos.x_offset as int) + ot_scale_f(self.device_delta(base, cursor))) as i32
        cursor += 2
    }
    if (format & 0x20) != 0 {
        pos.y_offset = ot_sat32((pos.y_offset as int) + ot_scale_f(self.device_delta(base, cursor))) as i32
        cursor += 2
    }
    if (format & 0x40) != 0 {
        if horizontal { pos.x_advance = ot_sat32((pos.x_advance as int) + ot_scale_f(self.device_delta(base, cursor))) as i32 }
        cursor += 2
    }
    if (format & 0x80) != 0 {
        if !horizontal { pos.y_advance = ot_sat32((pos.y_advance as int) - ot_scale_f(self.device_delta(base, cursor))) as i32 }
        cursor += 2
    }
}

type ot_anchor_t = struct {
    bool ok
    f32 x
    f32 y
}

// Reads the anchor table at `at`, adding variation deltas when the font
// is varied.
fn ot_apply_t.anchor(*self, int at):ot_anchor_t {
    if at <= 0 { return ot_anchor_t{} }
    var format = self.r16(at)
    if format < 1 || format > 3 { return ot_anchor_t{} }
    var a = ot_anchor_t{ok: true, x: self.ri16(at + 2) as f32, y: self.ri16(at + 4) as f32}
    if format == 3 && self.var_store != 0 {
        a.x = a.x + self.device_delta(at, at + 6)
        a.y = a.y + self.device_delta(at, at + 8)
    }
    return a
}

fn ot_apply_t.apply_gpos_subtable(*self, int kind, int format, int target, int index):bool {
    if kind == 1 { return self.gpos_single(format, target, index) }
    if kind == 2 { return self.gpos_pair(format, target, index) }
    if kind == 3 { return format == 1 && self.gpos_cursive(target, index) }
    if kind == 4 { return format == 1 && self.gpos_mark_base(target, index) }
    if kind == 5 { return format == 1 && self.gpos_mark_lig(target, index) }
    if kind == 6 { return format == 1 && self.gpos_mark_mark(target, index) }
    if kind == 7 { return self.apply_context(false, format, target, index) }
    if kind == 8 { return self.apply_context(true, format, target, index) }
    return false
}

fn ot_apply_t.gpos_single(*self, int format, int target, int index):bool {
    var value_format = self.r16(target + 4)
    if format == 1 {
        self.apply_value(self.buffer.idx, target + 6, value_format, target)
        self.buffer.idx += 1
        return true
    }
    if format == 2 {
        var count = self.r16(target + 6)
        if index >= count { return false }
        self.apply_value(self.buffer.idx, target + 8 + index * ot_value_size(value_format), value_format, target)
        self.buffer.idx += 1
        return true
    }
    return false
}

// The glyph a pair starting at the current glyph pairs with, or -1.
fn ot_apply_t.pair_second(*self):int {
    var it = self.skippy(false, OT_MATCH_NONE, 0, 0)
    self.reset(&it, self.buffer.idx)
    if !self.next(&it, 0) { return -1 }
    return it.buf_idx
}

fn ot_apply_t.apply_pair(*self, int second, int v1, int f1, int b1, int v2, int f2, int b2):bool {
    if f1 != 0 { self.apply_value(self.buffer.idx, v1, f1, b1) }
    var buf_idx = second
    if f2 != 0 {
        self.apply_value(second, v2, f2, b2)
        buf_idx += 1
    }
    self.buffer.idx = buf_idx
    return true
}

fn ot_apply_t.gpos_pair(*self, int format, int target, int index):bool {
    var f1 = self.r16(target + 4)
    var f2 = self.r16(target + 6)
    if f1 < 0 || f2 < 0 { return false }
    var s1 = ot_value_size(f1)
    var s2 = ot_value_size(f2)
    if format == 1 {
        var count = self.r16(target + 8)
        if index >= count { return false }
        var set = self.rel(target, target + 10 + 2 * index)
        if set == 0 { return false }
        var second = self.pair_second()
        if second < 0 { return false }
        var glyph = self.buffer.info[second].glyph as int
        var record_len = 2 + s1 + s2
        var lo = 0
        var hi = self.r16(set)
        for lo < hi {
            var mid = (lo + hi) / 2
            var record = set + 2 + mid * record_len
            var g = self.r16(record)
            if g < 0 { return false }
            if g < glyph {
                lo = mid + 1
            } else if g > glyph {
                hi = mid
            } else {
                return self.apply_pair(second, record + 2, f1, set, record + 2 + s1, f2, set)
            }
        }
        return false
    }
    if format == 2 {
        var cd1 = self.rel(target, target + 8)
        var cd2 = self.rel(target, target + 10)
        var class1_count = self.r16(target + 12)
        var class2_count = self.r16(target + 14)
        if class1_count < 0 || class2_count < 0 { return false }
        var second = self.pair_second()
        if second < 0 { return false }
        var first = self.buffer.info[self.buffer.idx].glyph as int
        var class1 = 0
        var class2 = 0
        if cd1 > 0 { class1 = font_class_read(self.data, self.len, cd1).get(self.data, first) }
        if cd2 > 0 { class2 = font_class_read(self.data, self.len, cd2).get(self.data, self.buffer.info[second].glyph as int) }
        if class1 >= class1_count || class2 >= class2_count { return false }
        var record_len = s1 + s2
        var matrix = target + 16
        if matrix + class1_count * class2_count * record_len > self.len { return false }
        var record = matrix + (class1 * class2_count + class2) * record_len
        return self.apply_pair(second, record, f1, target, record + s1, f2, target)
    }
    return false
}

fn ot_apply_t.gpos_cursive(*self, int target, int index):bool {
    var count = self.r16(target + 4)
    if index >= count { return false }
    var entry_this = self.rel(target, target + 6 + 4 * index)
    if entry_this == 0 { return false }
    var buffer = self.buffer
    var it = self.skippy(false, OT_MATCH_NONE, 0, 0)
    it.buf_idx = buffer.idx
    if !self.prev(&it, 0) { return false }
    var i = it.buf_idx
    var cov = self.rel(target, target + 2)
    if cov == 0 { return false }
    var index_prev = font_coverage_read(self.data, self.len, cov).get(self.data, self.len, buffer.info[i].glyph as int)
    if index_prev < 0 || index_prev >= count { return false }
    var exit_prev = self.rel(target, target + 6 + 4 * index_prev + 2)
    if exit_prev == 0 { return false }
    var exit = self.anchor(exit_prev)
    var entry = self.anchor(entry_this)
    if !exit.ok || !entry.ok { return false }
    var exit_xf = exit.x * (64.0 as f32)
    var exit_yf = exit.y * (64.0 as f32)
    var entry_xf = entry.x * (64.0 as f32)
    var entry_yf = entry.y * (64.0 as f32)
    var x_offset = ot_round_f(entry_xf - exit_xf)
    var y_offset = ot_round_f(entry_yf - exit_yf)
    var exit_x = ot_round_f(exit_xf)
    var exit_y = ot_round_f(exit_yf)
    var entry_x = ot_round_f(entry_xf)
    var entry_y = ot_round_f(entry_yf)
    var direction = buffer.direction
    var j = buffer.idx
    var prev_pos = buffer.pos[i]
    var this_pos = buffer.pos[j]
    if direction == OT_DIR_LTR {
        prev_pos.x_advance = ot_sat32(exit_x + (prev_pos.x_offset as int)) as i32
        var d = ot_sat32(entry_x + (this_pos.x_offset as int))
        this_pos.x_advance = ot_sat32((this_pos.x_advance as int) - d) as i32
        this_pos.x_offset = ot_sat32((this_pos.x_offset as int) - d) as i32
    } else if direction == OT_DIR_RTL {
        var d = ot_sat32(exit_x + (prev_pos.x_offset as int))
        prev_pos.x_advance = ot_sat32((prev_pos.x_advance as int) - d) as i32
        prev_pos.x_offset = ot_sat32((prev_pos.x_offset as int) - d) as i32
        this_pos.x_advance = ot_sat32(entry_x + (this_pos.x_offset as int)) as i32
    } else if direction == OT_DIR_TTB {
        prev_pos.y_advance = ot_sat32(exit_y + (prev_pos.y_offset as int)) as i32
        var d = ot_sat32(entry_y + (this_pos.y_offset as int))
        this_pos.y_advance = ot_sat32((this_pos.y_advance as int) - d) as i32
        this_pos.y_offset = ot_sat32((this_pos.y_offset as int) - d) as i32
    } else if direction == OT_DIR_BTT {
        var d = ot_sat32(exit_y + (prev_pos.y_offset as int))
        prev_pos.y_advance = ot_sat32((prev_pos.y_advance as int) - d) as i32
        prev_pos.y_offset = ot_sat32((prev_pos.y_offset as int) - d) as i32
        this_pos.y_advance = entry_y as i32
    }
    buffer.pos[i] = prev_pos
    buffer.pos[j] = this_pos
    var child = i
    var parent = j
    if (self.lookup_props & OT_LOOKUP_RIGHT_TO_LEFT) == 0 {
        child = j
        parent = i
        x_offset = -x_offset
        y_offset = -y_offset
    }
    self.reverse_cursive_minor_offset(child, parent)
    var child_pos = &buffer.pos[child]
    child_pos.attach_type = OT_ATTACH_CURSIVE as u8
    var chain = parent - child
    if chain > 32767 || chain <= -32768 { chain = 0 }
    child_pos.attach_chain = chain as i16
    var horizontal = ot_dir_is_horizontal(direction)
    if horizontal { child_pos.y_offset = y_offset as i32 } else { child_pos.x_offset = x_offset as i32 }
    var child_chain = child_pos.attach_chain as int
    buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32)
    var parent_pos = &buffer.pos[parent]
    if (parent_pos.attach_chain as int) == -child_chain {
        parent_pos.attach_chain = 0
        if horizontal { parent_pos.y_offset = 0 } else { parent_pos.x_offset = 0 }
    }
    buffer.idx += 1
    return true
}

fn ot_apply_t.reverse_cursive_minor_offset(*self, int start, int new_parent):void {
    var buffer = self.buffer
    var len = buffer.len
    var horizontal = ot_dir_is_horizontal(buffer.direction)
    // (i, j, chain, type) links, at most MAX_NESTING_LEVEL + 1 of them.
    if buffer.links.len() == 0 { buffer.links = vec<int>.alloc(&ac.heap, 0, 4 * (OT_MAX_NESTING_LEVEL + 2)) }
    var n = 0
    var i = start
    for var step = 0; step <= OT_MAX_NESTING_LEVEL; step += 1 {
        if i < 0 || i >= len { return }
        var p = &buffer.pos[i]
        var chain = p.attach_chain as int
        var kind = p.attach_type as int
        if chain == 0 || (kind & OT_ATTACH_CURSIVE) == 0 { break }
        p.attach_chain = 0
        var j = i + chain
        if j < 0 || j >= len || j == new_parent { break }
        buffer.links[4 * n] = i
        buffer.links[4 * n + 1] = j
        buffer.links[4 * n + 2] = chain
        buffer.links[4 * n + 3] = kind
        n += 1
        i = j
    }
    var k = n - 1
    for k >= 0 {
        var cur = buffer.pos[buffer.links[4 * k]]
        var offset = cur.x_offset as int
        if horizontal { offset = cur.y_offset as int }
        var next = &buffer.pos[buffer.links[4 * k + 1]]
        if horizontal { next.y_offset = ot_sat32(-offset) as i32 } else { next.x_offset = ot_sat32(-offset) as i32 }
        next.attach_chain = (-buffer.links[4 * k + 2]) as i16
        next.attach_type = buffer.links[4 * k + 3] as u8
        k -= 1
    }
}

// The offset in the cross direction accumulated along the cursive chain
// from glyph index.
fn ot_apply_t.cross_offset(*self, int index):int {
    var len = self.buffer.len
    if index < 0 || index >= len { return 0 }
    var horizontal = ot_dir_is_horizontal(self.buffer.direction)
    var cur = self.buffer.pos[index]
    var offset = cur.x_offset as int
    if horizontal { offset = cur.y_offset as int }
    for var step = 1; step < len; step += 1 {
        if ((cur.attach_type as int) & OT_ATTACH_CURSIVE) == 0 || cur.attach_chain == 0 { break }
        var parent = index + (cur.attach_chain as int)
        if parent < 0 || parent >= len { break }
        index = parent
        cur = self.buffer.pos[index]
        if horizontal { offset = ot_sat32(offset + (cur.y_offset as int)) } else { offset = ot_sat32(offset + (cur.x_offset as int)) }
    }
    return offset
}

fn ot_apply_t.attach_mark(*self, int base_anchor, int mark_anchor, int base_pos):bool {
    var base = self.anchor(base_anchor)
    var mark = self.anchor(mark_anchor)
    if !base.ok || !mark.ok { return false }
    var x_offset = ot_scale_f(base.x - mark.x)
    var y_offset = ot_scale_f(base.y - mark.y)
    var base_offset = self.cross_offset(base_pos)
    var buffer = self.buffer
    var idx = buffer.idx
    var chain = base_pos - idx
    var pos = &buffer.pos[idx]
    if chain > 32767 || chain < -32768 {
        pos.attach_chain = 0
        buffer.idx += 1
        return true
    }
    pos.x_offset = x_offset as i32
    pos.y_offset = y_offset as i32
    if ot_dir_is_horizontal(buffer.direction) {
        pos.y_offset = ot_sat32(y_offset + base_offset) as i32
    } else {
        pos.x_offset = ot_sat32(x_offset + base_offset) as i32
    }
    pos.attach_type = OT_ATTACH_MARK as u8
    pos.attach_chain = chain as i16
    buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32)
    buffer.idx += 1
    return true
}

fn ot_accept_base(ptr<ot_buffer_t> buffer, int idx):bool {
    var info = &buffer.info[idx]
    if !info.multiplied() || info.lig_comp() == 0 || idx == 0 { return true }
    var prev = &buffer.info[idx - 1]
    return prev.is_mark() || !prev.multiplied() || info.lig_id() != prev.lig_id() || info.lig_comp() != prev.lig_comp() + 1
}

fn ot_accept_ligature(ptr<ot_buffer_t> buffer, int idx):bool {
    var info = &buffer.info[idx]
    return !info.multiplied() || info.lig_comp() == 0
}

// Searches back for the base (ligature when lig) a mark attaches to.
fn ot_apply_t.find_mark_base(*self, bool lig, int coverage):int {
    var buffer = self.buffer
    if self.last_base_until > buffer.idx {
        self.last_base_until = 0
        self.last_base = -1
    }
    var last_base = self.last_base
    var it = self.skippy(false, OT_MATCH_NONE, 0, 0)
    it.lookup_props = OT_LOOKUP_IGNORE_MARKS
    var cov = font_coverage_read(self.data, self.len, coverage)
    var j = buffer.idx
    for j > self.last_base_until {
        var matched = self.match_info(&it, &buffer.info[j - 1], 0)
        if matched == OT_RESULT_MATCH {
            var accepted = false
            if lig { accepted = ot_accept_ligature(buffer, j - 1) } else { accepted = ot_accept_base(buffer, j - 1) }
            if !accepted && cov.get(self.data, self.len, buffer.info[j - 1].glyph as int) < 0 { matched = OT_RESULT_SKIP }
        }
        if matched != OT_RESULT_SKIP {
            if matched == OT_RESULT_MATCH { last_base = j - 1 } else { last_base = -1 }
            break
        }
        j -= 1
    }
    if !buffer.charge_ops(buffer.idx - j) { return -1 }
    self.last_base_until = buffer.idx
    self.last_base = last_base
    return last_base
}

// The anchor and class of mark `index` in the MarkArray at `marks`.
fn ot_apply_t.mark_record(*self, int marks, int index, ptr<int> mark_class):int {
    var count = self.r16(marks)
    if index < 0 || index >= count { return 0 }
    var record = marks + 2 + 4 * index
    var cls = self.r16(record)
    var off = self.r16(record + 2)
    if cls < 0 || off < 0 { return 0 }
    *mark_class = cls
    return marks + off
}

// The anchor in `row`, column `column`, of an anchor matrix (BaseArray,
// LigatureAttach, Mark2Array) at `at` with `columns` columns.
fn ot_apply_t.anchor_cell(*self, int at, int row, int column, int columns):int {
    var rows = self.r16(at)
    if row < 0 || row >= rows || column < 0 || column >= columns { return 0 }
    var field = at + 2 + 2 * (row * columns + column)
    if field + 2 > self.len { return 0 }
    return self.rel(at, field)
}

fn ot_apply_t.gpos_mark_base(*self, int target, int index):bool {
    var base_cov = self.rel(target, target + 4)
    var classes = self.r16(target + 6)
    var marks = self.rel(target, target + 8)
    var bases = self.rel(target, target + 10)
    if base_cov == 0 || marks == 0 || bases == 0 { return false }
    var base_pos = self.find_mark_base(false, base_cov)
    if base_pos < 0 { return false }
    var base_index = font_coverage_read(self.data, self.len, base_cov).get(self.data, self.len, self.buffer.info[base_pos].glyph as int)
    if base_index < 0 { return false }
    var mark_class = 0
    var mark_anchor = self.mark_record(marks, index, &mark_class)
    if mark_anchor == 0 { return false }
    var base_anchor = self.anchor_cell(bases, base_index, mark_class, classes)
    if base_anchor == 0 { return false }
    return self.attach_mark(base_anchor, mark_anchor, base_pos)
}

fn ot_apply_t.gpos_mark_lig(*self, int target, int index):bool {
    var lig_cov = self.rel(target, target + 4)
    var classes = self.r16(target + 6)
    var marks = self.rel(target, target + 8)
    var ligs = self.rel(target, target + 10)
    if lig_cov == 0 || marks == 0 || ligs == 0 { return false }
    var lig_pos = self.find_mark_base(true, lig_cov)
    if lig_pos < 0 { return false }
    var lig_info = self.buffer.info[lig_pos]
    var lig_id = lig_info.lig_id()
    var lig_index = font_coverage_read(self.data, self.len, lig_cov).get(self.data, self.len, lig_info.glyph as int)
    if lig_index < 0 { return false }
    var lig_count = self.r16(ligs)
    if lig_index >= lig_count { return false }
    var attach = self.rel(ligs, ligs + 2 + 2 * lig_index)
    if attach == 0 { return false }
    var comp_count = self.r16(attach)
    if comp_count <= 0 { return false }
    var cur = self.buffer.info[self.buffer.idx]
    var mark_id = cur.lig_id()
    var mark_comp = cur.lig_comp()
    var comp_index = comp_count
    if lig_id != 0 && lig_id == mark_id && mark_comp > 0 {
        comp_index = mark_comp
        if comp_count < comp_index { comp_index = comp_count }
    }
    comp_index -= 1
    var mark_class = 0
    var mark_anchor = self.mark_record(marks, index, &mark_class)
    if mark_anchor == 0 { return false }
    var base_anchor = self.anchor_cell(attach, comp_index, mark_class, classes)
    if base_anchor == 0 { return false }
    return self.attach_mark(base_anchor, mark_anchor, lig_pos)
}

fn ot_apply_t.gpos_mark_mark(*self, int target, int index):bool {
    var mark2_cov = self.rel(target, target + 4)
    var classes = self.r16(target + 6)
    var marks1 = self.rel(target, target + 8)
    var marks2 = self.rel(target, target + 10)
    if mark2_cov == 0 || marks1 == 0 || marks2 == 0 { return false }
    var buffer = self.buffer
    var it = self.skippy(false, OT_MATCH_NONE, 0, 0)
    it.buf_idx = buffer.idx
    it.lookup_props = self.lookup_props & ~OT_LOOKUP_IGNORE_FLAGS
    if !self.prev(&it, 0) { return false }
    var mark2_pos = it.buf_idx
    var mark2 = buffer.info[mark2_pos]
    if !mark2.is_mark() { return false }
    var cur = buffer.info[buffer.idx]
    var id1 = cur.lig_id()
    var comp1 = cur.lig_comp()
    var id2 = mark2.lig_id()
    var comp2 = mark2.lig_comp()
    var matches = false
    if id1 == id2 {
        matches = id1 == 0 || comp1 == comp2
    } else {
        matches = (id1 > 0 && comp1 == 0) || (id2 > 0 && comp2 == 0)
    }
    if !matches { return false }
    var mark2_index = font_coverage_read(self.data, self.len, mark2_cov).get(self.data, self.len, mark2.glyph as int)
    if mark2_index < 0 { return false }
    var mark_class = 0
    var mark1_anchor = self.mark_record(marks1, index, &mark_class)
    if mark1_anchor == 0 { return false }
    var mark2_anchor = self.anchor_cell(marks2, mark2_index, mark_class, classes)
    if mark2_anchor == 0 { return false }
    return self.attach_mark(mark2_anchor, mark1_anchor, mark2_pos)
}

// --- position start / finish ------------------------------------------------------

fn ot_position_start(ptr<ot_buffer_t> buffer):void {
    for var i = 0; i < buffer.len; i += 1 {
        buffer.pos[i].attach_chain = 0
        buffer.pos[i].attach_type = 0
    }
}

fn ot_propagate_attachment(ptr<ot_buffer_t> buffer, int i, int nesting_level):void {
    var len = buffer.len
    var direction = buffer.direction
    var p = &buffer.pos[i]
    var chain = p.attach_chain as int
    var kind = p.attach_type as int
    p.attach_chain = 0
    var j = i + chain
    if j < 0 || j >= len { return }
    if nesting_level == 0 { return }
    if buffer.pos[j].attach_chain != 0 { ot_propagate_attachment(buffer, j, nesting_level - 1) }
    var parent = buffer.pos[j]
    var cur = buffer.pos[i]
    if kind == OT_ATTACH_MARK {
        if ot_dir_is_horizontal(direction) {
            cur.x_offset = ot_sat32((cur.x_offset as int) + (parent.x_offset as int)) as i32
        } else {
            cur.y_offset = ot_sat32((cur.y_offset as int) + (parent.y_offset as int)) as i32
        }
        var start = 0
        var end = 0
        var sign = 1
        var forward = !ot_dir_is_backward(direction)
        if j < i {
            if forward {
                start = j
                end = i
                sign = -1
            } else {
                start = j + 1
                end = i + 1
            }
        } else {
            if forward {
                start = i
                end = j
            } else {
                start = i + 1
                end = j + 1
                sign = -1
            }
        }
        var dx = (buffer.sums[2 * end] as int) - (buffer.sums[2 * start] as int)
        var dy = (buffer.sums[2 * end + 1] as int) - (buffer.sums[2 * start + 1] as int)
        cur.x_offset = ot_sat32((cur.x_offset as int) + sign * dx) as i32
        cur.y_offset = ot_sat32((cur.y_offset as int) + sign * dy) as i32
    } else if kind == OT_ATTACH_CURSIVE {
        if ot_dir_is_horizontal(direction) {
            cur.y_offset = ot_sat32((cur.y_offset as int) + (parent.y_offset as int)) as i32
        } else {
            cur.x_offset = ot_sat32((cur.x_offset as int) + (parent.x_offset as int)) as i32
        }
    }
    buffer.pos[i] = cur
}

fn ot_position_finish_offsets(ptr<ot_buffer_t> buffer):void {
    if (buffer.scratch_flags & (OT_SCRATCH_GPOS_ATTACHMENT as u32)) == 0 { return }
    var len = buffer.len
    // Running advance totals, x and y interleaved, over pos[..k].
    ot_vec_resize(&buffer.sums, 2 * (len + 1))
    var x = 0
    var y = 0
    buffer.sums[0] = 0 as i64
    buffer.sums[1] = 0 as i64
    for var k = 0; k < len; k += 1 {
        x += buffer.pos[k].x_advance as int
        y += buffer.pos[k].y_advance as int
        buffer.sums[2 * k + 2] = x as i64
        buffer.sums[2 * k + 3] = y as i64
    }
    if !ot_dir_is_backward(buffer.direction) {
        for var i = 0; i < len; i += 1 {
            if buffer.pos[i].attach_chain != 0 { ot_propagate_attachment(buffer, i, OT_MAX_NESTING_LEVEL) }
        }
    } else {
        var i = len - 1
        for i >= 0 {
            if buffer.pos[i].attach_chain != 0 { ot_propagate_attachment(buffer, i, OT_MAX_NESTING_LEVEL) }
            i -= 1
        }
    }
}
