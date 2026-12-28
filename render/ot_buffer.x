mod render

import allocator as ac
import libc
import reflect.{vec_t}

// The shaping buffer, ported from harfrust 0.16.2 src/buffer.rs and the glyph info
// accessors of src/ot/layout.rs. Glyph flags (unsafe to break / concat) are not kept:
// cpui reads none of them and they never steer shaping.

const OT_UPROPS_GC = 0x1F
const OT_UPROPS_IGNORABLE = 0x20
const OT_UPROPS_HIDDEN = 0x40
const OT_UPROPS_CONTINUATION = 0x80
const OT_UPROPS_ZWJ = 0x100
const OT_UPROPS_ZWNJ = 0x200
const OT_UPROPS_VS = 0x400
const OT_UPROPS_AAT_DELETED = 0x800

const OT_GPROPS_BASE = 0x02
const OT_GPROPS_LIGATURE = 0x04
const OT_GPROPS_MARK = 0x08
const OT_GPROPS_SUBSTITUTED = 0x10
const OT_GPROPS_LIGATED = 0x20
const OT_GPROPS_MULTIPLIED = 0x40
const OT_GPROPS_PRESERVE = 0x70

const OT_SCRATCH_FRACTION_SLASH = 0x1
const OT_SCRATCH_DEFAULT_IGNORABLES = 0x2
const OT_SCRATCH_SPACE_FALLBACK = 0x4
const OT_SCRATCH_GPOS_ATTACHMENT = 0x8
const OT_SCRATCH_CGJ = 0x10
const OT_SCRATCH_BROKEN_SYLLABLE = 0x20
const OT_SCRATCH_VS_FALLBACK = 0x40
const OT_SCRATCH_CONTINUATIONS = 0x80
// aat/common.rs: HB_BUFFER_SCRATCH_FLAG_AAT_HAS_DELETED is the first shaper flag.
const OT_SCRATCH_AAT_HAS_DELETED = 0x1000000

const OT_MAX_SYLLABLE_LENGTH = 64
const OT_MAX_NESTING_LEVEL = 64
const OT_MAX_CONTEXT_LENGTH = 64

const OT_ATTACH_MARK = 1
const OT_ATTACH_CURSIVE = 2

// group kinds for reverse_groups / group_end
const OT_GROUP_CLUSTER = 0
const OT_GROUP_GRAPHEME = 1

type ot_info_t = struct {
    u32 glyph
    u32 mask
    u32 cluster
    u16 glyph_props
    u8 lig_props
    u8 syllable
    u16 unicode_props
    u8 cat
    u8 aux
    u32 glyph_index
}

type ot_pos_t = struct {
    i32 x_advance
    i32 y_advance
    i32 x_offset
    i32 y_offset
    i16 attach_chain
    u8 attach_type
    u32 stch_width
}

fn ot_info_t.gc(*self):int { return (self.unicode_props as int) & OT_UPROPS_GC }
fn ot_info_t.init_unicode_props(*self, ptr<u32> scratch):void {
    var u = self.glyph as int
    var props = 0
    if u < 128 {
        props = ot_gc_ascii(u)
    } else {
        var gc = ot_gc(u)
        props = gc
        if ot_is_default_ignorable(u) {
            props |= OT_UPROPS_IGNORABLE
            *scratch = *scratch | (OT_SCRATCH_DEFAULT_IGNORABLES as u32)
            if u == 0x200C {
                props |= OT_UPROPS_ZWNJ
            } else if u == 0x200D {
                props |= OT_UPROPS_ZWJ
            } else if (u >= 0x180B && u <= 0x180D) || u == 0x180F {
                props |= OT_UPROPS_HIDDEN
            } else if u >= 0xE0020 && u <= 0xE007F {
                props |= OT_UPROPS_HIDDEN
            } else if u == 0x034F {
                props |= OT_UPROPS_HIDDEN
                *scratch = *scratch | (OT_SCRATCH_CGJ as u32)
            }
        }
        if ot_gc_is_mark(gc) {
            *scratch = *scratch | (OT_SCRATCH_CONTINUATIONS as u32)
            props |= OT_UPROPS_CONTINUATION
            props |= ot_mcc(u) << 8
        }
    }
    self.unicode_props = props as u16
}

fn ot_info_t.unhide(*self):void {
    self.unicode_props = ((self.unicode_props as int) & ~OT_UPROPS_HIDDEN) as u16
}

fn ot_info_t.set_gc(*self, int gc):void {
    self.unicode_props = (gc | ((self.unicode_props as int) & 0xE0)) as u16
}

fn ot_info_t.is_unicode_mark(*self):bool { return ot_gc_is_mark(self.gc()) }

fn ot_info_t.set_mcc(*self, int cls):void {
    if !self.is_unicode_mark() { return }
    self.unicode_props = ((cls << 8) | ((self.unicode_props as int) & 0xFF)) as u16
}

fn ot_info_t.mcc(*self):int {
    if self.is_unicode_mark() { return (self.unicode_props as int) >> 8 }
    return 0
}

fn ot_info_t.is_unicode_space(*self):bool { return self.gc() == OT_GC_ZS }

fn ot_info_t.set_space_fallback(*self, int s):void {
    if !self.is_unicode_space() { return }
    self.unicode_props = ((s << 8) | ((self.unicode_props as int) & 0xFF)) as u16
}

fn ot_info_t.space_fallback(*self):int {
    if self.is_unicode_space() { return (self.unicode_props as int) >> 8 }
    return OT_SPACE_NOT
}

fn ot_info_t.set_variation_selector(*self, bool customize):void {
    if customize {
        self.set_gc(OT_GC_CF)
        self.unicode_props = ((self.unicode_props as int) | OT_UPROPS_VS) as u16
    } else {
        self.set_gc(OT_GC_MN)
    }
}

fn ot_info_t.is_default_ignorable(*self):bool {
    return ((self.unicode_props as int) & OT_UPROPS_IGNORABLE) != 0 && !self.substituted()
}

fn ot_info_t.is_hidden(*self):bool { return ((self.unicode_props as int) & OT_UPROPS_HIDDEN) != 0 }

fn ot_info_t.set_continuation(*self, ptr<u32> scratch):void {
    *scratch = *scratch | (OT_SCRATCH_CONTINUATIONS as u32)
    self.unicode_props = ((self.unicode_props as int) | OT_UPROPS_CONTINUATION) as u16
}

fn ot_info_t.clear_continuation(*self):void {
    self.unicode_props = ((self.unicode_props as int) & ~OT_UPROPS_CONTINUATION) as u16
}

fn ot_info_t.is_continuation(*self):bool { return ((self.unicode_props as int) & OT_UPROPS_CONTINUATION) != 0 }

fn ot_info_t.is_unicode_format(*self):bool { return self.gc() == OT_GC_CF }

fn ot_info_t.is_zwnj(*self):bool { return self.is_unicode_format() && ((self.unicode_props as int) & OT_UPROPS_ZWNJ) != 0 }

fn ot_info_t.is_zwj(*self):bool { return self.is_unicode_format() && ((self.unicode_props as int) & OT_UPROPS_ZWJ) != 0 }

fn ot_info_t.is_aat_deleted(*self):bool { return self.is_unicode_format() && ((self.unicode_props as int) & OT_UPROPS_AAT_DELETED) != 0 }

fn ot_info_t.set_aat_deleted(*self):void {
    self.set_gc(OT_GC_CF)
    self.unicode_props = ((self.unicode_props as int) | OT_UPROPS_AAT_DELETED | OT_UPROPS_HIDDEN) as u16
}

fn ot_info_t.set_lig_props_for_ligature(*self, int lig_id, int num_comps):void {
    self.lig_props = (((lig_id << 5) | 0x10 | (num_comps & 0x0F)) & 0xFF) as u8
}

fn ot_info_t.set_lig_props_for_mark(*self, int lig_id, int comp):void {
    self.lig_props = (((lig_id << 5) | (comp & 0x0F)) & 0xFF) as u8
}

fn ot_info_t.set_lig_props_for_component(*self, int comp):void { self.set_lig_props_for_mark(0, comp) }

fn ot_info_t.lig_id(*self):int { return (self.lig_props as int) >> 5 }

fn ot_info_t.ligated_internal(*self):bool { return ((self.lig_props as int) & 0x10) != 0 }

fn ot_info_t.lig_comp(*self):int {
    if self.ligated_internal() { return 0 }
    return (self.lig_props as int) & 0x0F
}

fn ot_info_t.lig_num_comps(*self):int {
    if ((self.glyph_props as int) & OT_GPROPS_LIGATURE) != 0 && self.ligated_internal() { return (self.lig_props as int) & 0x0F }
    return 1
}

fn ot_info_t.is_base_glyph(*self):bool { return ((self.glyph_props as int) & OT_GPROPS_BASE) != 0 }
fn ot_info_t.is_ligature(*self):bool { return ((self.glyph_props as int) & OT_GPROPS_LIGATURE) != 0 }
fn ot_info_t.is_mark(*self):bool { return ((self.glyph_props as int) & OT_GPROPS_MARK) != 0 }
fn ot_info_t.substituted(*self):bool { return ((self.glyph_props as int) & OT_GPROPS_SUBSTITUTED) != 0 }
fn ot_info_t.ligated(*self):bool { return ((self.glyph_props as int) & OT_GPROPS_LIGATED) != 0 }
fn ot_info_t.multiplied(*self):bool { return ((self.glyph_props as int) & OT_GPROPS_MULTIPLIED) != 0 }

fn ot_info_t.lig_num_comps_in_ligation(*self):int {
    if self.multiplied() && self.lig_comp() != 0 { return 0 }
    return self.lig_num_comps()
}

fn ot_info_t.ligated_and_didnt_multiply(*self):bool { return self.ligated() && !self.multiplied() }

fn ot_info_t.clear_ligated_and_multiplied(*self):void {
    self.glyph_props = ((self.glyph_props as int) & ~(OT_GPROPS_LIGATED | OT_GPROPS_MULTIPLIED)) as u16
}

fn ot_info_t.clear_substituted(*self):void {
    self.glyph_props = ((self.glyph_props as int) & ~OT_GPROPS_SUBSTITUTED) as u16
}

fn ot_set_cluster(ptr<ot_info_t> info, u32 cluster, u32 mask):void {
    if info.cluster != cluster {
        info.mask = (info.mask & ~(7 as u32)) | (mask & (7 as u32))
    }
    info.cluster = cluster
}

fn ot_vec_resize<T>(ptr<vec<T>> v, int n):void {
    var header = v as anyptr as ptr<vec_t>
    var old = header.length
    for header.capacity < n {
        (*v).grow()
    }
    if n > old {
        libc.memset((header.data as int + old * @sizeof(T)) as anyptr, 0, ((n - old) * @sizeof(T)) as u64)
    }
    header.length = n
}

fn ot_vec_data<T>(ptr<vec<T>> v):int {
    var header = v as anyptr as ptr<vec_t>
    return header.data as int
}

type ot_buffer_t = struct {
    vec<ot_info_t> info
    vec<ot_pos_t> pos
    vec<ot_info_t> out_buf
    int allocated
    int idx
    int len
    int out_len
    bool have_output
    bool have_separate_output
    bool have_positions
    bool successful
    u32 scratch_flags
    int serial
    int max_ops
    int max_len
    int direction
    u32 script
    font_digest_t digest
    vec<i64> sums
    vec<int> links
}

fn ot_buffer_new():ot_buffer_t {
    var b = ot_buffer_t{
        info: vec<ot_info_t>.alloc(&ac.heap, ot_info_t{}, 0),
        pos: vec<ot_pos_t>.alloc(&ac.heap, ot_pos_t{}, 0),
        out_buf: vec<ot_info_t>.alloc(&ac.heap, ot_info_t{}, 0),
        sums: vec<i64>.alloc(&ac.heap, 0 as i64, 0),
        links: vec<int>.alloc(&ac.heap, 0, 4 * (OT_MAX_NESTING_LEVEL + 2)),
        successful: true,
        max_len: 0x3FFFFFFF,
        max_ops: 0x3FFFFFFF,
        direction: OT_DIR_LTR,
    }
    return b
}

fn ot_buffer_t.clear(*self):void {
    self.idx = 0
    self.len = 0
    self.out_len = 0
    self.have_output = false
    self.have_separate_output = false
    self.have_positions = false
    self.successful = true
    self.scratch_flags = 0
    self.serial = 0
    self.digest = font_digest_t{}
    self.direction = OT_DIR_INVALID
    self.script = 0
}

fn ot_buffer_t.ensure(*self, int size):bool {
    if size <= self.allocated { return true }
    if size > self.max_len {
        self.successful = false
        return false
    }
    var n = self.allocated * 2
    if n < size { n = size }
    if n < 32 { n = 32 }
    ot_vec_resize(&self.info, n)
    ot_vec_resize(&self.pos, n)
    ot_vec_resize(&self.out_buf, n)
    self.allocated = n
    return true
}

fn ot_buffer_t.push(*self, int codepoint, int cluster):void {
    if !self.ensure(self.len + 1) { return }
    self.info[self.len] = ot_info_t{glyph: codepoint as u32, cluster: cluster as u32}
    self.len += 1
}

fn ot_buffer_t.out(*self, int i):ptr<ot_info_t> {
    if self.have_separate_output { return &self.out_buf[i] }
    return &self.info[i]
}

fn ot_buffer_t.prev(*self):ptr<ot_info_t> { return self.out(self.out_len - 1) }

fn ot_buffer_t.backtrack_len(*self):int {
    if self.have_output { return self.out_len }
    return self.idx
}

fn ot_buffer_t.lookahead_len(*self):int { return self.len - self.idx }

fn ot_buffer_t.next_serial(*self):int {
    self.serial = (self.serial + 1) & 0xFF
    if self.serial == 0 { self.serial = 1 }
    return self.serial
}

fn ot_buffer_t.allocate_lig_id(*self):int {
    var lig_id = self.next_serial() & 7
    if lig_id == 0 { lig_id = self.allocate_lig_id() }
    return lig_id
}

fn ot_buffer_t.copy_infos_to_out(*self, int src, int dst, int count):void {
    if count <= 0 { return }
    var size = @sizeof(ot_info_t)
    var from = ot_vec_data(&self.info) + src * size
    if self.have_separate_output {
        var to = ot_vec_data(&self.out_buf) + dst * size
        libc.memmove(to as anyptr, from as anyptr, (count * size) as u64)
    } else {
        var to = ot_vec_data(&self.info) + dst * size
        libc.memmove(to as anyptr, from as anyptr, (count * size) as u64)
    }
}

fn ot_buffer_t.copy_out_to_infos(*self, int src, int dst, int count):void {
    if count <= 0 { return }
    var size = @sizeof(ot_info_t)
    var to = ot_vec_data(&self.info) + dst * size
    if self.have_separate_output {
        var from = ot_vec_data(&self.out_buf) + src * size
        libc.memmove(to as anyptr, from as anyptr, (count * size) as u64)
    } else {
        var from = ot_vec_data(&self.info) + src * size
        libc.memmove(to as anyptr, from as anyptr, (count * size) as u64)
    }
}

fn ot_buffer_t.reverse_range(*self, int start, int end):void {
    if end - start < 2 { return }
    var i = start
    var j = end - 1
    for i < j {
        var t = self.info[i]
        self.info[i] = self.info[j]
        self.info[j] = t
        i += 1
        j -= 1
    }
    if self.have_positions {
        i = start
        j = end - 1
        for i < j {
            var p = self.pos[i]
            self.pos[i] = self.pos[j]
            self.pos[j] = p
            i += 1
            j -= 1
        }
    }
}

fn ot_buffer_t.reverse(*self):void {
    if self.len == 0 { return }
    self.reverse_range(0, self.len)
}

fn ot_buffer_t.grouped(*self, int kind, int a, int b):bool {
    if kind == OT_GROUP_CLUSTER { return self.info[a].cluster == self.info[b].cluster }
    return self.info[b].is_continuation()
}

fn ot_buffer_t.reverse_groups(*self, int kind, bool merge_clusters):void {
    if self.len == 0 { return }
    var start = 0
    var i = 1
    for i < self.len {
        if !self.grouped(kind, i - 1, i) {
            if merge_clusters { self.merge_clusters(start, i) }
            self.reverse_range(start, i)
            start = i
        }
        i += 1
    }
    if merge_clusters { self.merge_clusters(start, i) }
    self.reverse_range(start, i)
    self.reverse()
}

fn ot_buffer_t.group_end(*self, int start, int kind):int {
    start += 1
    for start < self.len {
        if !self.grouped(kind, start - 1, start) { break }
        start += 1
    }
    return start
}

fn ot_buffer_t.sync(*self):bool {
    if !self.successful {
        self.have_output = false
        self.out_len = 0
        self.idx = 0
        return false
    }
    self.next_glyphs(self.len - self.idx)
    if self.have_separate_output {
        var t = self.info
        self.info = self.out_buf
        self.out_buf = t
        self.have_separate_output = false
    }
    self.len = self.out_len
    self.have_output = false
    self.out_len = 0
    self.idx = 0
    return true
}

fn ot_buffer_t.clear_output(*self):void {
    self.have_output = true
    self.have_positions = false
    self.idx = 0
    self.out_len = 0
    self.have_separate_output = false
}

fn ot_buffer_t.clear_positions(*self):void {
    self.have_output = false
    self.have_positions = true
    self.out_len = 0
    self.have_separate_output = false
    if self.len > 0 {
        libc.memset(ot_vec_data(&self.pos) as anyptr, 0, (self.len * @sizeof(ot_pos_t)) as u64)
    }
}

fn ot_buffer_t.make_room_for(*self, int num_in, int num_out):bool {
    if !self.ensure(self.out_len + num_out) { return false }
    if !self.have_separate_output && self.out_len + num_out > self.idx + num_in {
        self.have_separate_output = true
        self.copy_infos_to_out(0, 0, self.out_len)
    }
    return true
}

fn ot_buffer_t.shift_forward(*self, int count):bool {
    if !self.ensure(self.len + count) { return false }
    self.max_ops -= self.len - self.idx
    if self.max_ops < 0 {
        self.successful = false
        return false
    }
    var moved = self.len - self.idx
    var size = @sizeof(ot_info_t)
    var base = ot_vec_data(&self.info)
    if moved > 0 {
        libc.memmove((base + (self.idx + count) * size) as anyptr, (base + self.idx * size) as anyptr, (moved * size) as u64)
    }
    if count > moved {
        libc.memset((base + (self.idx + moved) * size) as anyptr, 0, ((count - moved) * size) as u64)
    }
    self.len += count
    self.idx += count
    return true
}

fn ot_buffer_t.replace_glyphs(*self, int num_in, int num_out, ptr<u32> glyph_data):void {
    if !self.make_room_for(num_in, num_out) { return }
    self.merge_clusters(self.idx, self.idx + num_in)
    var orig = self.info[self.idx]
    var i = 0
    for i < num_out {
        var o = self.out(self.out_len + i)
        *o = orig
        o.glyph = *(((glyph_data as anyptr as int) + i * 4) as anyptr as ptr<u32>)
        i += 1
    }
    self.idx += num_in
    self.out_len += num_out
}

fn ot_buffer_t.replace_glyph(*self, int glyph):void {
    if self.have_separate_output || self.out_len != self.idx {
        if !self.make_room_for(1, 1) { return }
        *self.out(self.out_len) = self.info[self.idx]
    }
    self.out(self.out_len).glyph = glyph as u32
    self.idx += 1
    self.out_len += 1
}

fn ot_buffer_t.output_glyph(*self, int glyph):void {
    if !self.make_room_for(0, 1) { return }
    if self.idx == self.len && self.out_len == 0 { return }
    var out_len = self.out_len
    if self.idx < self.len {
        *self.out(out_len) = self.info[self.idx]
    } else {
        *self.out(out_len) = *self.out(out_len - 1)
    }
    self.out(out_len).glyph = glyph as u32
    self.out_len += 1
}

fn ot_buffer_t.output_info(*self, ot_info_t info):void {
    if !self.make_room_for(0, 1) { return }
    *self.out(self.out_len) = info
    self.out_len += 1
}

fn ot_buffer_t.copy_glyph(*self):void {
    if !self.make_room_for(0, 1) { return }
    *self.out(self.out_len) = self.info[self.idx]
    self.out_len += 1
}

fn ot_buffer_t.next_glyph(*self):void {
    if self.have_output {
        if self.have_separate_output || self.out_len != self.idx {
            if !self.ensure(self.out_len + 1) { return }
            *self.out(self.out_len) = self.info[self.idx]
        }
        self.out_len += 1
    }
    self.idx += 1
}

fn ot_buffer_t.next_glyphs(*self, int n):void {
    if self.have_output {
        if self.have_separate_output || self.out_len != self.idx {
            if !self.ensure(self.out_len + n) { return }
            self.copy_infos_to_out(self.idx, self.out_len, n)
        }
        self.out_len += n
    }
    self.idx += n
}

fn ot_buffer_t.skip_glyph(*self):void { self.idx += 1 }

fn ot_buffer_t.merge_clusters(*self, int start, int end):void {
    if end - start < 2 { return }
    self.max_ops -= end - start
    if self.max_ops < 0 {
        self.successful = false
        return
    }
    var cluster = self.info[start].cluster
    var k = start + 1
    for k < end {
        if self.info[k].cluster < cluster { cluster = self.info[k].cluster }
        k += 1
    }
    var charged_start = start
    var charged_end = end
    if cluster != self.info[end - 1].cluster {
        for end < self.len && self.info[end - 1].cluster == self.info[end].cluster {
            end += 1
        }
    }
    if cluster != self.info[start].cluster {
        for self.idx < start && self.info[start - 1].cluster == self.info[start].cluster {
            start -= 1
        }
    }
    var start_cluster = self.info[start].cluster
    var i = self.out_len
    if self.idx == start && start_cluster != cluster {
        for i != 0 {
            var o = self.out(i - 1)
            if o.cluster != start_cluster { break }
            ot_set_cluster(o, cluster, 0)
            i -= 1
        }
    }
    self.max_ops -= charged_start - start + end - charged_end + self.out_len - i
    if self.max_ops < 0 { self.successful = false }
    k = start
    for k < end {
        ot_set_cluster(&self.info[k], cluster, 0)
        k += 1
    }
}

fn ot_buffer_t.merge_out_clusters(*self, int start, int end):void {
    if end - start < 2 { return }
    self.max_ops -= end - start
    if self.max_ops < 0 {
        self.successful = false
        return
    }
    var cluster = self.out(start).cluster
    var k = start + 1
    for k < end {
        if self.out(k).cluster < cluster { cluster = self.out(k).cluster }
        k += 1
    }
    var extended = 0
    if cluster != self.out(start).cluster {
        for start != 0 && self.out(start - 1).cluster == self.out(start).cluster {
            start -= 1
            extended += 1
        }
    }
    if cluster != self.out(end - 1).cluster {
        for end < self.out_len && self.out(end - 1).cluster == self.out(end).cluster {
            end += 1
            extended += 1
        }
    }
    var end_cluster = self.out(end - 1).cluster
    if end == self.out_len && end_cluster != cluster {
        var i = self.idx
        for i < self.len {
            var info = &self.info[i]
            if info.cluster != end_cluster { break }
            ot_set_cluster(info, cluster, 0)
            i += 1
        }
        extended += i - self.idx
    }
    self.max_ops -= extended
    if self.max_ops < 0 { self.successful = false }
    k = start
    for k < end {
        ot_set_cluster(self.out(k), cluster, 0)
        k += 1
    }
}

fn ot_buffer_t.delete_glyph(*self):void {
    self.merge_deleted_cluster()
    self.skip_glyph()
}

fn ot_buffer_t.merge_deleted_cluster(*self):void {
    var cluster = self.info[self.idx].cluster
    var mask = self.info[self.idx].mask
    if self.idx + 1 < self.len && self.info[self.idx + 1].cluster == cluster { return }
    if self.out_len != 0 {
        var old_cluster = self.out(self.out_len - 1).cluster
        if old_cluster == cluster { return }
        if cluster < old_cluster && self.max_ops >= 0 {
            var i = self.out_len
            for i != 0 {
                var o = self.out(i - 1)
                if o.cluster != old_cluster { break }
                ot_set_cluster(o, cluster, mask)
                i -= 1
            }
            self.max_ops -= self.out_len - i
            if self.max_ops < 0 { self.successful = false }
        }
        return
    }
    if self.idx + 1 < self.len { self.merge_clusters(self.idx, self.idx + 2) }
}

// kinds for delete_glyphs_inplace
const OT_DELETE_DEFAULT_IGNORABLE = 0
const OT_DELETE_AAT_DELETED = 1

fn ot_buffer_t.delete_filter(*self, int kind, ptr<ot_info_t> info):bool {
    if kind == OT_DELETE_DEFAULT_IGNORABLE { return info.is_default_ignorable() }
    return info.is_aat_deleted()
}

fn ot_buffer_t.delete_glyphs_inplace(*self, int kind):void {
    var j = 0
    var i = 0
    for i < self.len {
        var info = self.info[i]
        if self.delete_filter(kind, &info) {
            var cluster = info.cluster
            var mask = info.mask
            if i + 1 < self.len && self.info[i + 1].cluster == cluster {
                i += 1
                continue
            }
            if j != 0 {
                var old_cluster = self.info[j - 1].cluster
                if cluster < old_cluster && self.max_ops >= 0 {
                    var k = j
                    for k > 0 {
                        var o = &self.info[k - 1]
                        if o.cluster != old_cluster { break }
                        ot_set_cluster(o, cluster, mask)
                        self.max_ops -= 1
                        k -= 1
                    }
                    if self.max_ops < 0 { self.successful = false }
                }
                i += 1
                continue
            }
            if i + 1 < self.len { self.merge_clusters(i, i + 2) }
            i += 1
            continue
        }
        if j != i {
            self.info[j] = info
            self.pos[j] = self.pos[i]
        }
        j += 1
        i += 1
    }
    self.len = j
}

fn ot_buffer_t.move_to(*self, int i):bool {
    if !self.have_output {
        self.idx = i
        return true
    }
    if !self.successful { return false }
    if self.out_len < i {
        var count = i - self.out_len
        if !self.make_room_for(count, count) { return false }
        self.max_ops -= count
        if self.max_ops < 0 {
            self.successful = false
            return false
        }
        self.copy_infos_to_out(self.idx, self.out_len, count)
        self.idx += count
        self.out_len += count
    } else if self.out_len > i {
        var count = self.out_len - i
        if self.idx < count && !self.shift_forward(count - self.idx) { return false }
        self.max_ops -= count
        if self.max_ops < 0 {
            self.successful = false
            return false
        }
        self.idx -= count
        self.out_len -= count
        self.copy_out_to_infos(self.out_len, self.idx, count)
    }
    return true
}

fn ot_buffer_t.next_syllable(*self, int start):int {
    if start >= self.len { return start }
    var end = start + OT_MAX_SYLLABLE_LENGTH
    if end > self.len { end = self.len }
    var syllable = self.info[start].syllable
    var i = start + 1
    for i < end && self.info[i].syllable == syllable {
        i += 1
    }
    return i
}

fn ot_buffer_t.update_digest(*self):void {
    self.digest = font_digest_t{}
    var i = 0
    for i < self.len {
        self.digest.include(self.info[i].glyph as int)
        i += 1
    }
}

fn ot_buffer_t.charge_ops(*self, int count):bool {
    self.max_ops -= count
    if self.max_ops < 0 {
        self.successful = false
        return false
    }
    return true
}

fn ot_buffer_t.enter(*self):void {
    self.serial = 0
    self.scratch_flags = 0
    var max_len = self.len * 512
    if max_len < 65536 { max_len = 65536 }
    self.max_len = max_len
    var ops = self.len * 65536
    if ops < 524288 { ops = 524288 }
    if ops > 0x3FFFFFFF { ops = 0x3FFFFFFF }
    self.max_ops = ops
}

fn ot_buffer_t.leave(*self):void {
    self.max_len = 0x3FFFFFFF
    self.max_ops = 0x3FFFFFFF
    self.serial = 0
}

const OT_SORT_MCC = 0
const OT_SORT_AUX = 1

fn ot_buffer_t.sort_greater(*self, int kind, ptr<ot_info_t> a, ptr<ot_info_t> b):bool {
    if kind == OT_SORT_MCC { return a.mcc() > b.mcc() }
    return a.aux > b.aux
}

// Insertion sort of start..end that merges the clusters of every moved run.
fn ot_buffer_t.sort(*self, int start, int end, int kind):void {
    var i = start + 1
    for i < end {
        var item = self.info[i]
        var j = i
        for j > start && self.sort_greater(kind, &self.info[j - 1], &item) {
            j -= 1
        }
        if i != j {
            self.merge_clusters(j, i + 1)
            item = self.info[i]
            var k = i
            for k > j {
                self.info[k] = self.info[k - 1]
                k -= 1
            }
            self.info[j] = item
        }
        i += 1
    }
}
