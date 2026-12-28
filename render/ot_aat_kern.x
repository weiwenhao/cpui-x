mod render

import allocator as ac

// Port of harfrust 0.16.2 aat/kerx.rs and of the format 1 state machine of
// aat/kern.rs, with what they read through read-fonts 0.47 (kerx, kern, ankr,
// AAT lookups and state tables). As in font_morx.x, unsafe-to-break flags and
// the accelerators (class caches, digests, the start-state fast path) are left
// out: they move no glyph. The glyph-set tests that decide whether a subtable
// runs at all are kept where they can: a state machine none of whose start
// glyphs is in the buffer is skipped, and so is any subtable before the first
// cross-stream one chains the glyphs.

const OT_AAT_EOT = 0
const OT_AAT_OOB = 1
const OT_AAT_DELETED_CLASS = 2
const OT_AAT_DELETED = 0xFFFF

fn ot_aat_value(font_sfnt_t face, int end, int at, int vsize):int {
    if vsize == 4 { return font_sfnt_u32(face.data, end, at) }
    return font_sfnt_u16(face.data, end, at)
}

fn ot_aat_signed16(int v):int {
    if v >= 32768 { return v - 65536 }
    return v
}

fn ot_aat_signed32(int v):int {
    if v >= 0x80000000 { return v - 0x100000000 }
    return v
}

fn ot_aat_lookup_valid(font_sfnt_t face, int off, int end):bool {
    var format = font_sfnt_u16(face.data, end, off)
    return format == 0 || format == 2 || format == 4 || format == 6 || format == 8 || format == 10
}

// read-fonts aat Lookup::value for values vsize bytes wide: the value of glyph
// in the lookup table at off, or -1 where it has none.
fn ot_aat_lookup(font_sfnt_t face, int off, int end, int glyph, int vsize):int {
    if off < 0 || glyph < 0 || glyph > 0xFFFF { return -1 }
    var d = face.data
    var format = font_sfnt_u16(d, end, off)
    if format == 0 { return ot_aat_value(face, end, off + 2 + glyph * vsize, vsize) }
    if format == 2 || format == 4 {
        var unit = 6
        if format == 2 { unit = 4 + vsize }
        var count = font_sfnt_u16(d, end, off + 4)
        if count <= 0 || off + 12 + count * unit > end { return -1 }
        var lo = 0
        var hi = count
        for lo < hi {
            var mid = (lo + hi) / 2
            if font_sfnt_u16(d, end, off + 12 + mid * unit + 2) <= glyph { lo = mid + 1 } else { hi = mid }
        }
        var ix = lo - 1
        if ix < 0 { ix = 0 }
        var seg = off + 12 + ix * unit
        var last = font_sfnt_u16(d, end, seg)
        var first = font_sfnt_u16(d, end, seg + 2)
        if glyph < first || glyph > last { return -1 }
        if format == 2 { return ot_aat_value(face, end, seg + 4, vsize) }
        var values = font_sfnt_u16(d, end, seg + 4)
        return ot_aat_value(face, end, off + values + (glyph - first) * vsize, vsize)
    }
    if format == 6 {
        var unit = 2 + vsize
        var count = font_sfnt_u16(d, end, off + 4)
        if count <= 0 || off + 12 + count * unit > end { return -1 }
        var lo = 0
        var hi = count
        for lo < hi {
            var mid = (lo + hi) / 2
            var at = off + 12 + mid * unit
            var g = font_sfnt_u16(d, end, at)
            if g == glyph { return ot_aat_value(face, end, at + 2, vsize) }
            if g < glyph { lo = mid + 1 } else { hi = mid }
        }
        return -1
    }
    if format == 8 {
        var first = font_sfnt_u16(d, end, off + 2)
        var count = font_sfnt_u16(d, end, off + 4)
        var ix = glyph - first
        if first < 0 || count < 0 || ix < 0 || ix >= count { return -1 }
        return font_sfnt_u16(d, end, off + 6 + ix * 2)
    }
    if format == 10 {
        var unit = font_sfnt_u16(d, end, off + 2)
        var first = font_sfnt_u16(d, end, off + 4)
        var count = font_sfnt_u16(d, end, off + 6)
        var ix = glyph - first
        if unit < 0 || first < 0 || count < 0 || ix < 0 || ix >= count { return -1 }
        var at = off + 8 + ix * unit
        var v = -1
        if unit == 1 {
            v = font_sfnt_u8(d, end, at)
        } else if unit == 2 {
            v = font_sfnt_u16(d, end, at)
        } else if unit == 4 {
            v = font_sfnt_u32(d, end, at)
        }
        if v < 0 { return -1 }
        if vsize == 2 { return v & 0xFFFF }
        return v
    }
    return -1
}

// Applies one kerning value v (font units) of a state machine to glyph idx:
// kern.rs state_machine_transition and kerx.rs Driver1::perform_action.
fn ot_aat_machine_kern(ptr<ot_buffer_t> buffer, int idx, int v, bool cross, u32 kern_mask):void {
    var scaled = v * 64
    var pos = &buffer.pos[idx]
    var mask = buffer.info[idx].mask
    if ot_dir_is_horizontal(buffer.direction) {
        if cross {
            if v == -0x8000 {
                pos.attach_type = 0
                pos.attach_chain = 0
                pos.y_offset = 0
            } else if pos.attach_type != 0 {
                pos.y_offset = ot_sat32((pos.y_offset as int) + scaled) as i32
                buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32)
            }
        } else if (mask & kern_mask) != 0 {
            pos.x_advance = ot_sat32((pos.x_advance as int) + scaled) as i32
            pos.x_offset = ot_sat32((pos.x_offset as int) + scaled) as i32
        }
    } else {
        if cross {
            if v == -0x8000 {
                pos.attach_type = 0
                pos.attach_chain = 0
                pos.x_offset = 0
            } else if pos.attach_type != 0 {
                pos.x_offset = ot_sat32((pos.x_offset as int) + scaled) as i32
                buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32)
            }
        } else if (mask & kern_mask) != 0 {
            pos.y_advance = ot_sat32((pos.y_advance as int) - scaled) as i32
            pos.y_offset = ot_sat32((pos.y_offset as int) - scaled) as i32
        }
    }
}

// Chains all glyphs cursively before the first cross-stream subtable.
fn ot_aat_chain_all(ptr<ot_buffer_t> buffer):void {
    var k = 0
    for k < buffer.len {
        buffer.pos[k].attach_type = OT_ATTACH_CURSIVE as u8
        if ot_dir_is_backward(buffer.direction) { buffer.pos[k].attach_chain = 1 } else { buffer.pos[k].attach_chain = -1 }
        k += 1
    }
}

// --- kern format 1: a legacy state table (read-fonts aat::StateTable) --------------------

type ot_aat_stl_t = struct {
    bool ok
    int base
    int end
    int classes
    int first_glyph
    int glyph_count
    int class_array
    int state_off
    int entry_off
}

fn ot_aat_stl(font_sfnt_t face, int base, int end):ot_aat_stl_t {
    var t = ot_aat_stl_t{base: base, end: end}
    var d = face.data
    var classes = font_sfnt_u16(d, end, base)
    var class_off = font_sfnt_u16(d, end, base + 2)
    var state_off = font_sfnt_u16(d, end, base + 4)
    var entry_off = font_sfnt_u16(d, end, base + 6)
    if classes <= 0 || class_off < 0 || state_off < 0 || entry_off < 0 { return t }
    var first = font_sfnt_u16(d, end, base + class_off)
    var count = font_sfnt_u16(d, end, base + class_off + 2)
    if first < 0 || count < 0 || base + class_off + 4 + count > end { return t }
    if base + state_off > end || base + entry_off > end { return t }
    t.ok = true
    t.classes = classes
    t.first_glyph = first
    t.glyph_count = count
    t.class_array = base + class_off + 4
    t.state_off = state_off
    t.entry_off = entry_off
    return t
}

fn ot_aat_stl_t.class_of(self, font_sfnt_t face, int glyph):int {
    if glyph == OT_AAT_DELETED { return OT_AAT_DELETED_CLASS }
    var ix = glyph - self.first_glyph
    if glyph > 0xFFFF || ix < 0 || ix >= self.glyph_count { return OT_AAT_OOB }
    return font_sfnt_u8(face.data, self.end, self.class_array + ix)
}

// The entry for state and class, or -1. Rows before the state array are
// negative states.
fn ot_aat_stl_t.entry(self, font_sfnt_t face, int state, int class):int {
    var c = class
    if c >= self.classes { c = OT_AAT_OOB }
    var cell = self.state_off + state * self.classes + c
    if cell < 0 { return -1 }
    var index = font_sfnt_u8(face.data, self.end, self.base + cell)
    if index < 0 { return -1 }
    var entry = self.base + self.entry_off + index * 4
    if entry + 4 > self.end { return -1 }
    return entry
}

// The entry's new state: a byte offset into the state array, as a row.
fn ot_aat_stl_t.new_state(self, font_sfnt_t face, int entry):int {
    var diff = font_sfnt_u16(face.data, self.end, entry) - self.state_off
    if diff >= 0 { return diff / self.classes }
    return -((-diff) / self.classes)
}

// kern.rs collect_initial_glyphs, for the glyphs of the buffer.
fn ot_aat_stl_t.intersects(self, font_sfnt_t face, ptr<ot_buffer_t> buffer):bool {
    var i = 0
    for i < buffer.len {
        var g = buffer.info[i].glyph as int
        var class = -1
        if g == OT_AAT_DELETED {
            class = OT_AAT_DELETED_CLASS
        } else if g >= self.first_glyph && g - self.first_glyph < self.glyph_count {
            class = font_sfnt_u8(face.data, self.end, self.class_array + g - self.first_glyph)
        }
        if class >= 0 && class < self.classes {
            var entry = self.entry(face, 0, class)
            if entry >= 0 {
                var flags = font_sfnt_u16(face.data, self.end, entry + 2)
                if self.new_state(face, entry) != 0 || (flags & 0x8000) != 0 || (flags & 0x3FFF) != 0 { return true }
            }
        }
        i += 1
    }
    return false
}

// kern.rs apply_state_machine_kerning.
fn ot_shape_ctx_t.kern_state_machine(*self, ptr<ot_aat_stl_t> t, bool cross):void {
    var face = self.font.face
    var buffer = self.buffer
    var kern_mask = self.plan.kern_mask
    [int; 8] stack = [0, 0, 0, 0, 0, 0, 0, 0]
    var depth = 0
    var state = 0
    buffer.idx = 0
    for true {
        var class = OT_AAT_EOT
        if buffer.idx < buffer.len { class = t.class_of(face, buffer.info[buffer.idx].glyph as int) }
        var entry = t.entry(face, state, class)
        if entry < 0 { break }
        var next = t.new_state(face, entry)
        var flags = font_sfnt_u16(face.data, t.end, entry + 2)
        if (flags & 0x8000) != 0 {
            if depth < 8 {
                stack[depth] = buffer.idx
                depth += 1
            } else {
                depth = 0
            }
        }
        if (flags & 0x3FFF) != 0 && depth != 0 {
            var value_offset = flags & 0x3FFF
            var raw = font_sfnt_u16(face.data, t.end, t.base + value_offset)
            if raw < 0 {
                depth = 0
            } else {
                var value = ot_aat_signed16(raw)
                var last = false
                for !last && depth != 0 {
                    depth -= 1
                    var idx = stack[depth]
                    var v = value
                    value_offset = (value_offset + 2) & 0xFFFF
                    var next_raw = font_sfnt_u16(face.data, t.end, t.base + value_offset)
                    value = 0
                    if next_raw >= 0 { value = ot_aat_signed16(next_raw) }
                    if idx >= buffer.len { continue }
                    last = (v & 1) != 0
                    v = v & -2
                    ot_aat_machine_kern(buffer, idx, v, cross, kern_mask)
                }
            }
        }
        state = next
        if buffer.idx >= buffer.len { break }
        if (flags & 0x4000) == 0 {
            buffer.next_glyph()
            if !buffer.successful { break }
        } else if !buffer.charge_ops(1) {
            break
        }
    }
}

// Whether a kern subtable of format 0, 2 or 3 has a first glyph in the buffer
// (kern.rs KernSubtableCache::new first_set).
fn ot_shape_ctx_t.kern_pairs_intersect(*self, ptr<ot_kern_sub_t> k):bool {
    var face = self.font.face
    var buffer = self.buffer
    var data = k.sub + k.header
    var i = 0
    for i < buffer.len {
        var g = buffer.info[i].glyph as int
        if k.format == 0 {
            var n = ot_u16(face, data)
            var lo = 0
            var hi = n
            for lo < hi {
                var mid = (lo + hi) / 2
                var l = ot_u16(face, data + 8 + 6 * mid)
                if l < 0 { return false }
                if l < g { lo = mid + 1 } else { hi = mid }
            }
            if lo < n && ot_u16(face, data + 8 + 6 * lo) == g { return true }
        } else if k.format == 2 {
            var left_table = ot_u16(face, data + 2)
            var first = ot_u16(face, k.sub + left_table)
            var count = ot_u16(face, k.sub + left_table + 2)
            var last = first
            if count > 0 { last = first + count - 1 }
            if first >= 0 && g >= first && g <= last { return true }
        } else if k.format == 3 {
            var glyph_count = ot_u16(face, data)
            var last = 0
            if glyph_count > 0 { last = glyph_count - 1 }
            if g <= last { return true }
        }
        i += 1
    }
    return false
}

// --- kerx ------------------------------------------------------------------------------

// A kerx subtable, parsed as read-fonts SubtableKind; ok is false where that
// fails.
type ot_kerx_sub_t = struct {
    bool ok
    int format
    int data
    int end
    int tuple_count
    // Format 0.
    int pairs
    int n_pairs
    // Formats 2 and 6: the lookups and the kerning array, absolute.
    int left
    int right
    int array
    int vector
    bool long
    // Formats 1 and 4.
    morx_machine_t machine
    int values
    int action_type
}

fn ot_kerx_sub(font_sfnt_t face, int sub, int end):ot_kerx_sub_t {
    var d = face.data
    var coverage = font_sfnt_u32(d, end, sub + 4)
    var data = sub + 12
    var k = ot_kerx_sub_t{format: coverage & 0xFF, data: data, end: end, tuple_count: font_sfnt_u32(d, end, sub + 8), vector: -1}
    if k.format == 0 {
        var n = font_sfnt_u32(d, end, data)
        if n < 0 || data + 16 + n * 6 > end { return k }
        k.pairs = data + 16
        k.n_pairs = n
        k.ok = true
        return k
    }
    if k.format == 1 || k.format == 4 {
        var m = morx_machine(face, data, end, 2)
        if !m.ok || !ot_aat_lookup_valid(face, m.class_off, end) { return k }
        k.machine = m
        var field = font_sfnt_u32(d, end, data + 16)
        if field < 0 { return k }
        if k.format == 1 {
            if data + field > end { return k }
            k.values = data + field
        } else {
            k.action_type = (field >> 30) & 3
            var offset = field & 0x00FFFFFF
            if k.action_type == 3 || data + offset > end { return k }
            k.values = data + offset
        }
        k.ok = true
        return k
    }
    if k.format == 2 {
        var left = font_sfnt_u32(d, end, data + 4)
        var right = font_sfnt_u32(d, end, data + 8)
        var array = font_sfnt_u32(d, end, data + 12)
        if left < 12 || right < 12 || array < 12 { return k }
        k.left = sub + left
        k.right = sub + right
        k.array = sub + array
        if !ot_aat_lookup_valid(face, k.left, end) || !ot_aat_lookup_valid(face, k.right, end) || k.array > end { return k }
        k.ok = true
        return k
    }
    if k.format == 6 {
        var flags = font_sfnt_u32(d, end, data)
        var rows = font_sfnt_u32(d, end, data + 8)
        var columns = font_sfnt_u32(d, end, data + 12)
        var array = font_sfnt_u32(d, end, data + 16)
        if flags < 0 || rows < 12 || columns < 12 || array < 12 { return k }
        if k.tuple_count != 0 {
            var vector = font_sfnt_u32(d, end, data + 20)
            if vector < 12 || sub + vector > end { return k }
            k.vector = sub + vector
        }
        k.left = sub + rows
        k.right = sub + columns
        k.array = sub + array
        k.long = (flags & 1) != 0
        if !ot_aat_lookup_valid(face, k.left, end) || !ot_aat_lookup_valid(face, k.right, end) || k.array > end { return k }
        k.ok = true
        return k
    }
    return k
}

// The value of an i16 array at base with to end, or -1 past it.
fn ot_kerx_i16_at(font_sfnt_t face, int base, int end, int index, ptr<int> out):bool {
    if index < 0 { return false }
    var at = base + index * 2
    if at + 2 > end { return false }
    var v = font_sfnt_u16(face.data, end, at)
    if v < 0 { return false }
    *out = ot_aat_signed16(v)
    return true
}

// kerx.rs resolve_tuple_kerning: a tuple value is the offset of its first FWORD.
fn ot_kerx_sub_t.tuple(self, font_sfnt_t face, int value):int {
    if self.tuple_count == 0 { return value }
    if value < 0 { return 0 }
    var raw = font_sfnt_u16(face.data, self.end, self.data + value)
    if raw < 0 { return 0 }
    return ot_aat_signed16(raw)
}

// The value of the left and right lookups (with LookupU16 or LookupU32 values).
fn ot_kerx_sub_t.vsize(self):int {
    if self.format == 6 && self.long { return 4 }
    return 2
}

// kerx.rs apply_simple_kerning's set test and SimpleKerning::simple_kerning.
fn ot_kerx_sub_t.kerning(self, font_sfnt_t face, int left, int right):int {
    if self.format == 0 {
        if left > 0xFFFF || right > 0xFFFF { return 0 }
        var key = (left << 16) | right
        var lo = 0
        var hi = self.n_pairs
        for lo < hi {
            var mid = (lo + hi) / 2
            var at = self.pairs + 6 * mid
            var k = (font_sfnt_u16(face.data, self.end, at) << 16) | font_sfnt_u16(face.data, self.end, at + 2)
            if k == key { return self.tuple(face, ot_aat_signed16(font_sfnt_u16(face.data, self.end, at + 4))) }
            if k < key { lo = mid + 1 } else { hi = mid }
        }
        return 0
    }
    var vsize = self.vsize()
    var l = ot_aat_lookup(face, self.left, self.end, left, vsize)
    var r = ot_aat_lookup(face, self.right, self.end, right, vsize)
    if l < 0 || r < 0 { return 0 }
    if self.format == 2 {
        var v = 0
        if !ot_kerx_i16_at(face, self.array, self.end, (l + r) / 2, &v) { return 0 }
        return self.tuple(face, v)
    }
    var value = 0
    var idx = l + r
    if self.long {
        var at = self.array + idx * 4
        if at + 4 > self.end { return 0 }
        var raw = font_sfnt_u32(face.data, self.end, at)
        if raw < 0 { return 0 }
        value = ot_aat_signed32(raw)
    } else {
        if !ot_kerx_i16_at(face, self.array, self.end, idx, &value) { return 0 }
    }
    if self.vector < 0 { return value }
    if value < 0 { return 0 }
    var t = 0
    if !ot_kerx_i16_at(face, self.vector, self.end, value >> 1, &t) { return 0 }
    return t
}

// Whether the machine leaves the start state, or acts, on class c
// (kerx.rs collect_initial_glyphs).
fn ot_kerx_sub_t.starts(self, font_sfnt_t face, int c):bool {
    var m = self.machine
    var count = m.classes
    var cells = (self.end - m.state_off) / 2
    if cells < count { count = cells }
    if count > 65536 { count = 65536 }
    if c < 0 || c >= count { return false }
    var entry = m.entry(face, 0, c)
    if entry < 0 { return false }
    var next = font_sfnt_u16(face.data, self.end, entry)
    var flags = font_sfnt_u16(face.data, self.end, entry + 2)
    var action = font_sfnt_u16(face.data, self.end, entry + 4)
    return next != 0 || (flags & 0x8000) != 0 || action != 0xFFFF
}

// The class of glyph in the machine's class lookup, or -1 when it is not there.
fn ot_kerx_sub_t.listed_class(self, font_sfnt_t face, int glyph):int {
    if glyph == OT_AAT_DELETED { return OT_AAT_DELETED_CLASS }
    return morx_lookup(face, self.machine.class_off, self.end, glyph)
}

// KerxSubtableCache first_set: whether the buffer has a glyph the subtable
// can start on.
fn ot_kerx_sub_t.intersects_first(self, font_sfnt_t face, ptr<ot_buffer_t> buffer):bool {
    var i = 0
    for i < buffer.len {
        var g = buffer.info[i].glyph as int
        if self.format == 0 {
            var lo = 0
            var hi = self.n_pairs
            for lo < hi {
                var mid = (lo + hi) / 2
                if font_sfnt_u16(face.data, self.end, self.pairs + 6 * mid) < g { lo = mid + 1 } else { hi = mid }
            }
            if lo < self.n_pairs && font_sfnt_u16(face.data, self.end, self.pairs + 6 * lo) == g { return true }
        } else if self.format == 2 || self.format == 6 {
            if g != OT_AAT_DELETED && ot_aat_lookup(face, self.left, self.end, g, self.vsize()) >= 0 { return true }
        } else {
            if self.starts(face, self.listed_class(face, g)) { return true }
        }
        i += 1
    }
    return false
}

// common.rs collect_second_glyphs: whether the buffer has a glyph of a class
// some reachable state acts on. Machines it cannot gate pass.
fn ot_kerx_sub_t.intersects_second(self, font_sfnt_t face, ptr<ot_buffer_t> buffer):bool {
    if self.format != 1 && self.format != 4 { return true }
    var m = self.machine
    var n = m.classes
    if n < 4 || n > 512 { return true }
    var acting = vec<bool>.alloc(&ac.heap, false, n)
    var visited = vec<int>.alloc(&ac.heap, 0, 0)
    var queue = vec<int>.alloc(&ac.heap, 0, 0)
    visited.push(0)
    queue.push(0)
    var top = 1
    var gated = true
    for top > 0 && gated {
        top -= 1
        var state = queue[top]
        var c = 0
        for c < n {
            var entry = m.entry(face, state, c)
            if entry < 0 {
                gated = false
                break
            }
            var next = font_sfnt_u16(face.data, self.end, entry)
            var action = font_sfnt_u16(face.data, self.end, entry + 4)
            if action != 0xFFFF {
                if c == OT_AAT_EOT || c == OT_AAT_OOB {
                    gated = false
                    break
                }
                acting[c] = true
            }
            var seen = false
            var v = 0
            for v < visited.len() {
                if visited[v] == next {
                    seen = true
                    break
                }
                v += 1
            }
            if !seen {
                visited.push(next)
                if top < queue.len() { queue[top] = next } else { queue.push(next) }
                top += 1
            }
            c += 1
        }
    }
    var found = !gated
    if gated {
        var i = 0
        for i < buffer.len {
            var class = self.listed_class(face, buffer.info[i].glyph as int)
            if class >= 0 && class < n && acting[class] {
                found = true
                break
            }
            i += 1
        }
    }
    acting.deinit()
    visited.deinit()
    queue.deinit()
    return found
}

fn ot_shape_ctx_t.kerx(*self):void {
    var face = self.font.face
    var plan = self.plan
    var buffer = self.buffer
    var base = face.kerx_off
    var end = base + face.kerx_len
    var count = font_sfnt_u32(face.data, end, base + 4)
    var horizontal = ot_dir_is_horizontal(buffer.direction)
    var at = base + 8
    var reversed = false
    var seen_cross = false
    var s = 0
    for s < count {
        var length = font_sfnt_u32(face.data, end, at)
        if length < 12 || at + length > end { break }
        var sub = at
        at += length
        s += 1
        var coverage = font_sfnt_u32(face.data, end, sub + 4)
        var cross = (coverage & 0x40000000) != 0
        if horizontal != ((coverage & 0x80000000) == 0) { continue }
        var k = ot_kerx_sub(face, sub, sub + length)
        if plan.apply_gpos && (cross || (k.ok && (k.format == 1 || k.format == 4))) { continue }
        // An unreadable subtable starts on no glyph.
        if !k.ok { continue }
        if (k.format == 1 || k.format == 4 || (cross && !seen_cross)) && !k.intersects_first(face, buffer) { continue }
        if cross && !seen_cross && !k.intersects_second(face, buffer) { continue }
        if !seen_cross && cross {
            seen_cross = true
            ot_aat_chain_all(buffer)
        }
        var reverse = ((coverage & 0x10000000) != 0) != ot_dir_is_backward(buffer.direction)
        if reverse != reversed {
            buffer.reverse()
            reversed = !reversed
        }
        if k.format == 1 {
            self.kerx_state_machine(&k, cross, reversed)
        } else if k.format == 4 {
            self.kerx_state_machine(&k, cross, reversed)
        } else if plan.requested_kerning {
            self.kerx_simple(&k, cross)
        }
        if !buffer.successful { break }
    }
    if reversed { buffer.reverse() }
}

// kerx.rs apply_simple_kerning.
fn ot_shape_ctx_t.kerx_simple(*self, ptr<ot_kerx_sub_t> k, bool cross):void {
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
        it.buf_idx = i
        it.buf_len = buffer.len
        if !ctx.next(&it, 0) {
            i += 1
            continue
        }
        var j = it.buf_idx
        var kern = k.kerning(face, buffer.info[i].glyph as int, buffer.info[j].glyph as int)
        if kern != 0 {
            ot_apply_pair_kerning(buffer, i, j, kern, horizontal, cross)
            if cross { buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32) }
        }
        i = j
    }
}

// ot/gpos cross_offset for AAT, whose chains run in the buffer's original order.
fn ot_aat_cross_offset(ptr<ot_buffer_t> buffer, int index, bool reversed):int {
    var len = buffer.len
    var horizontal = ot_dir_is_horizontal(buffer.direction)
    var cur = buffer.pos[index]
    var offset = cur.x_offset as int
    if horizontal { offset = cur.y_offset as int }
    var step = 1
    for step < len {
        if ((cur.attach_type as int) & OT_ATTACH_CURSIVE) == 0 || cur.attach_chain == 0 { break }
        var chain = cur.attach_chain as int
        if reversed { chain = -chain }
        var parent = index + chain
        if parent < 0 || parent >= len { break }
        index = parent
        cur = buffer.pos[index]
        if horizontal { offset = ot_sat32(offset + (cur.y_offset as int)) } else { offset = ot_sat32(offset + (cur.x_offset as int)) }
        step += 1
    }
    return offset
}

// ankr anchor point index of glyph, (0, 0) where there is none.
fn ot_ankr_point(font_sfnt_t face, int glyph, int index):(int, int) {
    var base = face.ankr_off
    var end = base + face.ankr_len
    var lookup = font_sfnt_u32(face.data, end, base + 4)
    var glyphs = font_sfnt_u32(face.data, end, base + 8)
    if lookup <= 0 || glyphs < 0 { return (0, 0) }
    var entry = ot_aat_lookup(face, base + lookup, end, glyph, 2)
    if entry < 0 { return (0, 0) }
    var at = base + glyphs + entry
    var n = font_sfnt_u32(face.data, end, at)
    if n < 0 || at + 4 + n * 4 > end || index >= n { return (0, 0) }
    var x = ot_aat_signed16(font_sfnt_u16(face.data, end, at + 4 + index * 4))
    var y = ot_aat_signed16(font_sfnt_u16(face.data, end, at + 6 + index * 4))
    return (x, y)
}

// kerx.rs Driver4::perform_action; false where it gives up (None).
fn ot_shape_ctx_t.kerx_attach(*self, ptr<ot_kerx_sub_t> k, int action, int mark, bool reversed):bool {
    var face = self.font.face
    var buffer = self.buffer
    var idx = buffer.idx
    var distance = mark - idx
    if reversed { distance = -distance }
    if distance < -32768 || distance > 32767 {
        buffer.pos[idx].attach_chain = 0
        return true
    }
    if k.action_type == 1 && face.ankr_off > 0 && face.ankr_len >= 12 {
        var mark_point = 0
        var cur_point = 0
        if !ot_kerx_i16_at(face, k.values, k.end, action * 2, &mark_point) { return false }
        if !ot_kerx_i16_at(face, k.values, k.end, action * 2 + 1, &cur_point) { return false }
        mark_point = mark_point & 0xFFFF
        cur_point = cur_point & 0xFFFF
        var mx = 0
        var my = 0
        if mark < buffer.len {
            var (ax, ay) = ot_ankr_point(face, buffer.info[mark].glyph as int, mark_point)
            mx = ax
            my = ay
        }
        var (cx, cy) = ot_ankr_point(face, buffer.info[idx].glyph as int, cur_point)
        buffer.pos[idx].x_offset = ot_sat32(mx * 64 - cx * 64) as i32
        buffer.pos[idx].y_offset = ot_sat32(my * 64 - cy * 64) as i32
    } else if k.action_type == 2 {
        var mx = 0
        var my = 0
        var cx = 0
        var cy = 0
        if !ot_kerx_i16_at(face, k.values, k.end, action * 4, &mx) { return false }
        if !ot_kerx_i16_at(face, k.values, k.end, action * 4 + 1, &my) { return false }
        if !ot_kerx_i16_at(face, k.values, k.end, action * 4 + 2, &cx) { return false }
        if !ot_kerx_i16_at(face, k.values, k.end, action * 4 + 3, &cy) { return false }
        buffer.pos[idx].x_offset = ot_sat32(mx * 64 - cx * 64) as i32
        buffer.pos[idx].y_offset = ot_sat32(my * 64 - cy * 64) as i32
    } else if k.action_type == 0 {
        return true
    }
    if mark >= buffer.len { return false }
    var base_offset = ot_aat_cross_offset(buffer, mark, reversed)
    var pos = &buffer.pos[idx]
    if ot_dir_is_horizontal(buffer.direction) {
        pos.y_offset = ot_sat32((pos.y_offset as int) + base_offset) as i32
    } else {
        pos.x_offset = ot_sat32((pos.x_offset as int) + base_offset) as i32
    }
    pos.attach_type = OT_ATTACH_MARK as u8
    pos.attach_chain = distance as i16
    buffer.scratch_flags = buffer.scratch_flags | (OT_SCRATCH_GPOS_ATTACHMENT as u32)
    return true
}

// kerx.rs apply_state_machine_kerning with Driver1 (format 1) or Driver4
// (format 4).
fn ot_shape_ctx_t.kerx_state_machine(*self, ptr<ot_kerx_sub_t> k, bool cross, bool reversed):void {
    var face = self.font.face
    var buffer = self.buffer
    var kern_mask = self.plan.kern_mask
    var m = k.machine
    var tuple_count = k.tuple_count
    if tuple_count < 1 { tuple_count = 1 }
    var value_count = (k.end - k.values) / 2
    // Driver1: an eight-slot circular history of pushed glyphs.
    [int; 8] stack = [0, 0, 0, 0, 0, 0, 0, 0]
    var depth = 0
    var stack_pos = 0
    // Driver4: the marked glyph.
    var mark_set = false
    var mark = 0
    var state = 0
    buffer.idx = 0
    for true {
        var class = OT_AAT_EOT
        if buffer.idx < buffer.len { class = m.class_of(face, buffer.info[buffer.idx].glyph as int) }
        var entry = m.entry(face, state, class)
        if entry < 0 { break }
        var next = font_sfnt_u16(face.data, k.end, entry)
        var flags = font_sfnt_u16(face.data, k.end, entry + 2)
        var action = font_sfnt_u16(face.data, k.end, entry + 4)
        if k.format == 1 {
            if (flags & 0x8000) != 0 {
                stack[stack_pos] = buffer.idx
                stack_pos = (stack_pos + 1) % 8
                depth += 1
                if depth > 8 { depth = 8 }
            }
            if action != 0xFFFF && depth != 0 {
                var ai = action
                var cursor = stack_pos
                for true {
                    if buffer.max_ops <= 0 {
                        buffer.successful = false
                        break
                    }
                    buffer.max_ops -= 1
                    if ai >= value_count { break }
                    var v = ot_aat_signed16(font_sfnt_u16(face.data, k.end, k.values + ai * 2))
                    if v == -1 { break }
                    if ai + tuple_count - 1 >= value_count { break }
                    cursor = (cursor + 7) % 8
                    var idx = stack[cursor]
                    ai += tuple_count
                    if idx >= buffer.len { continue }
                    ot_aat_machine_kern(buffer, idx, v, cross, kern_mask)
                }
            }
        } else {
            var acted = true
            if mark_set && action != 0xFFFF && buffer.idx < buffer.len { acted = self.kerx_attach(k, action, mark, reversed) }
            if acted && (flags & 0x8000) != 0 {
                mark_set = true
                mark = buffer.idx
            }
        }
        state = next
        if buffer.idx >= buffer.len || !buffer.successful { break }
        if (flags & 0x4000) == 0 {
            buffer.next_glyph()
            if !buffer.successful { break }
        } else if !buffer.charge_ops(1) {
            break
        }
    }
}
