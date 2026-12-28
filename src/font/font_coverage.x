mod font

import allocator as ac

type font_coverage_t = struct {
    int records
    int count
    int width
    int stride
}

fn font_sfnt_u24(anyptr data, int limit, int offset):int {
    if offset < 0 || offset > limit - 3 { return -1 }
    return (font_sfnt_u16(data, limit, offset) << 8) | font_sfnt_u8(data, limit, offset + 2)
}

fn font_coverage_read(anyptr data, int limit, int offset):font_coverage_t {
    var format = font_sfnt_u16(data, limit, offset)
    if format < 1 || format > 4 { return font_coverage_t{} }
    var width = 2
    var count = font_sfnt_u16(data, limit, offset + 2)
    if format >= 3 {
        width = 3
        count = font_sfnt_u24(data, limit, offset + 2)
    }
    var stride = width
    if (format & 1) == 0 { stride = 3 * width }
    var records = offset + 2 + width
    if count <= 0 || records + count * stride > limit { return font_coverage_t{} }
    return font_coverage_t{records: records, count: count, width: width, stride: stride}
}

fn font_coverage_t.get(*self, anyptr data, int limit, int glyph):int {
    if glyph < 0 || glyph > 0xffffff || (self.width == 2 && glyph > 65535) { return -1 }
    var low = 0
    var high = self.count
    for low < high {
        var middle = (low + high) / 2
        var record = self.records + middle * self.stride
        if self.width == 2 {
            var first = font_sfnt_u16(data, limit, record)
            if glyph < first {
                high = middle
            } else if self.stride == 2 {
                if glyph == first { return middle }
                low = middle + 1
            } else if glyph > font_sfnt_u16(data, limit, record + 2) {
                low = middle + 1
            } else {
                var index = font_sfnt_u16(data, limit, record + 4) + (glyph - first)
                if index > 65535 { return -1 }
                return index
            }
        } else {
            var first = font_sfnt_u24(data, limit, record)
            if glyph < first {
                high = middle
            } else if self.stride == 3 {
                if glyph == first { return middle }
                low = middle + 1
            } else if glyph > font_sfnt_u24(data, limit, record + 3) {
                low = middle + 1
            } else {
                var index = font_sfnt_u24(data, limit, record + 6) + (glyph - first)
                if index > 0xffffff { return -1 }
                return index
            }
        }
    }
    return -1
}

pub fn font_sfnt_coverage_index(anyptr data, int limit, int offset, int glyph):int {
    if data == null || limit <= 0 { return -1 }
    var coverage = font_coverage_read(data, limit, offset)
    return coverage.get(data, limit, glyph)
}

type font_digest_t = struct {
    u64 groups
    u64 glyphs
    u64 blocks
}

fn font_digest_range(int first, int last):u64 {
    var one = 1 as u64
    if last < first || last - first >= 63 { return (0 as u64) - one }
    var start = one << ((first & 63) as u64)
    if first == last { return start }
    var end = one << ((last & 63) as u64)
    var mask = end + (end - start)
    if (last & 63) < (first & 63) { mask -= 1 }
    return mask
}

fn font_coverage_t.add_digest(*self, anyptr data, int limit, ptr<font_digest_t> digest):void {
    var record = self.records
    var end = record + self.count * self.stride
    for record < end {
        var first = 0
        var last = 0
        if self.width == 2 {
            first = font_sfnt_u16(data, limit, record)
            last = first
            if self.stride == 6 { last = font_sfnt_u16(data, limit, record + 2) }
        } else {
            first = font_sfnt_u24(data, limit, record)
            last = first
            if self.stride == 9 { last = font_sfnt_u24(data, limit, record + 3) }
        }
        digest.groups = digest.groups | font_digest_range(first >> 4, last >> 4)
        digest.glyphs = digest.glyphs | font_digest_range(first, last)
        digest.blocks = digest.blocks | font_digest_range(first >> 6, last >> 6)
        record += self.stride
    }
}

fn font_digest_t.may_have(*self, int glyph):bool {
    var one = 1 as u64
    return (self.groups & (one << (((glyph >> 4) & 63) as u64))) != 0 &&
        (self.glyphs & (one << ((glyph & 63) as u64))) != 0 &&
        (self.blocks & (one << (((glyph >> 6) & 63) as u64))) != 0
}

type font_subtable_t = struct {
    int target
    int kind
    int format
    font_coverage_t coverage
    font_digest_t digest
    vec<u16> indices
    vec<u8> membership
}

fn font_subtable_t.index(*self, anyptr data, int limit, int glyph):int {
    var slot = glyph & 255
    if self.indices.len() != 0 && glyph <= 65535 {
        var entry = self.indices[slot] as int
        if entry != 65535 && (entry >> 8) == (glyph >> 8) {
            if (entry & 255) == 255 { return -1 }
            return entry & 255
        }
        var result = self.coverage.get(data, limit, glyph)
        if result < 255 { self.indices[slot] = ((glyph & 0xff00) | (result & 255)) as u16 }
        return result
    }
    if self.membership.len() != 0 && glyph < 16384 {
        var entry = self.membership[slot] as int
        var tag = (glyph >> 8) << 1
        if entry == tag { return 0 }
        if entry == tag + 1 { return -1 }
        if self.coverage.get(data, limit, glyph) < 0 {
            self.membership[slot] = (tag + 1) as u8
            return -1
        }
        self.membership[slot] = tag as u8
        return 0
    }
    return self.coverage.get(data, limit, glyph)
}

type font_lookup_t = struct {
    int offset
    int limit
    int kind
    int count
    int props
    bool subst
    bool reverse
    font_digest_t digest
    // Read from the font when first asked for (seconds_of) where they are pairs, thousands of them.
    font_digest_t seconds
    bool pairs
    vec<font_subtable_t> subtables
}

pub type font_layout_t = struct {
    vec<font_lookup_t> gsub
    vec<font_lookup_t> gpos
    int work
    int bytes
    bool initialized
    anyptr data
    int face_offset
    int gsub_limit
    int gpos_limit
    int gdef_limit
    int data_len
    vec<u16> properties
    // tth_is_hint_reliant of the font: 0 before it was asked, 1 no, 2 yes.
    u8 reliant
    // fv_regions_at, null until the font is drawn at coordinates.
    ptr<font_regions_t> regions
}

fn font_layout_t.charge(*self, int visits, int bytes):bool {
    if visits > self.work || bytes > self.bytes { return false }
    self.work -= visits
    self.bytes -= bytes
    return true
}

fn font_lookup_t.read_subtable(*self, anyptr data, int position):font_subtable_t {
    var rel = font_sfnt_u16(data, self.limit, self.offset + 6 + 2 * position)
    if rel <= 0 { return font_subtable_t{} }
    var target = self.offset + rel
    var kind = self.kind
    if (self.subst && kind == 7) || (!self.subst && kind == 9) {
        if font_sfnt_u16(data, self.limit, target) != 1 { return font_subtable_t{} }
        kind = font_sfnt_u16(data, self.limit, target + 2)
        var ext = font_sfnt_u32(data, self.limit, target + 4)
        if ext <= 0 { return font_subtable_t{} }
        target += ext
    }
    var format = font_sfnt_u16(data, self.limit, target)
    var field = target + 2
    var context_kind = 0
    if self.subst && (kind == 5 || kind == 6) { context_kind = kind }
    if !self.subst && (kind == 7 || kind == 8) { context_kind = kind - 2 }
    if format == 3 && context_kind != 0 {
        var inputs = field
        if context_kind == 6 {
            var back = font_sfnt_u16(data, self.limit, field)
            if back < 0 { return font_subtable_t{} }
            inputs += 2 + 2 * back
        }
        if font_sfnt_u16(data, self.limit, inputs) <= 0 { return font_subtable_t{} }
        field = inputs + 2
        if context_kind == 5 { field += 2 }
    }
    var coverage_rel = font_sfnt_u16(data, self.limit, field)
    if coverage_rel <= 0 { return font_subtable_t{} }
    var coverage = font_coverage_read(data, self.limit, target + coverage_rel)
    return font_subtable_t{target: target, kind: kind, format: format, coverage: coverage}
}

fn font_lookup_t.clear(*self):void {
    var position = 0
    for position < self.subtables.len() {
        var sub = &self.subtables[position]
        if sub.indices.len() > 0 { sub.indices.deinit() }
        if sub.membership.len() > 0 { sub.membership.deinit() }
        position += 1
    }
    if self.subtables.len() > 0 { self.subtables.deinit() }
    *self = font_lookup_t{offset: self.offset}
}

pub fn font_layout_t.deinit(*self):void {
    var index = 0
    for index < self.gsub.len() {
        self.gsub[index].clear()
        index += 1
    }
    index = 0
    for index < self.gpos.len() {
        self.gpos[index].clear()
        index += 1
    }
    if self.gsub.len() > 0 { self.gsub.deinit() }
    if self.gpos.len() > 0 { self.gpos.deinit() }
    if self.properties.len() > 0 { self.properties.deinit() }
    if self.regions != null { self.regions.release() }
    *self = font_layout_t{}
}

fn font_lookup_t.prepare(*self, anyptr data, ptr<font_layout_t> layout):void {
    if !layout.charge(1 + self.count, self.count * @sizeof(font_subtable_t)) {
        self.count = 0
        return
    }
    self.subtables = vec<font_subtable_t>.alloc(&ac.heap, font_subtable_t{}, self.count)
    var position = 0
    for position < self.count {
        var sub = self.read_subtable(data, position)
        if self.subst && ((sub.kind == 8) != self.reverse) {
            position += 1
            continue
        }
        var records = sub.coverage.count
        var map = (self.subst && (sub.kind == 4 || ((sub.kind == 5 || sub.kind == 6) && sub.format == 2))) || (!self.subst && sub.kind == 2)
        var binary = self.subst && sub.kind == 6 && sub.format == 3
        var bytes = 0
        if position < 8 && map && records >= 8 { bytes = 512 }
        if position < 8 && binary && records >= 4 { bytes = 256 }
        if !layout.charge(records, bytes) {
            self.clear()
            return
        }
        if bytes == 512 { sub.indices = vec<u16>.alloc(&ac.heap, 65535 as u16, 256) }
        if bytes == 256 { sub.membership = vec<u8>.alloc(&ac.heap, 255 as u8, 256) }
        sub.coverage.add_digest(data, self.limit, &sub.digest)
        self.digest.merge(sub.digest)
        self.subtables[position] = sub
        if !self.subst && sub.kind == 2 && sub.format == 1 {
            self.pairs = true
        } else if !self.subtables[position].collect_seconds(data, self.limit, self.subst, &self.seconds, layout) {
            self.clear()
            return
        }
        position += 1
    }
}

// The glyphs that may come second where the lookup applies.
fn font_lookup_t.seconds_of(*self, font_sfnt_t face):ptr<font_digest_t> {
    if self.pairs {
        self.pairs = false
        for i in 0..self.count {
            var sub = &self.subtables[i]
            if sub.kind != 2 || sub.format != 1 { continue }
            if face.layout == null || !sub.collect_pairs(face.data, self.limit, &self.seconds, face.layout) { self.seconds.fill() }
        }
    }
    return &self.seconds
}

fn font_lookup_get(font_sfnt_t face, bool subst, int index, ptr<font_lookup_t> scratch):ptr<font_lookup_t> {
    var base = face.gpos_off
    var length = face.gpos_len
    if subst { base = face.gsub_off; length = face.gsub_len }
    if !face.ok || base <= 0 || length < 10 || index < 0 { return null }
    var layout = face.layout
    var lookup = scratch
    if layout != null {
        if layout.initialized && (layout.data != face.data || layout.data_len != face.len || layout.face_offset != face.face_offset || layout.gsub_limit != face.gsub_off + face.gsub_len || layout.gpos_limit != face.gpos_off + face.gpos_len || layout.gdef_limit != face.gdef_off + face.gdef_len) {
            layout.deinit()
        }
        if subst && index < layout.gsub.len() { lookup = &layout.gsub[index] }
        if !subst && index < layout.gpos.len() { lookup = &layout.gpos[index] }
        if lookup.offset != 0 { return lookup }
    }
    var limit = base + length
    if limit > face.len { limit = face.len }
    var relative = font_sfnt_u16(face.data, limit, base + 8)
    if relative <= 0 { return null }
    var list = base + relative
    var count = font_sfnt_u16(face.data, limit, list)
    if index >= count || list + 2 + count * 2 > limit { return null }
    var rel = font_sfnt_u16(face.data, limit, list + 2 + index * 2)
    if rel <= 0 { return null }
    var offset = list + rel
    var size = font_sfnt_u16(face.data, limit, offset + 4)
    if size <= 0 || offset + 6 + 2 * size > limit { return null }
    if layout != null && lookup == scratch {
        if !layout.initialized {
            var budget = (face.gsub_len + face.gpos_len + face.gdef_len) * 256
            if budget < 4194304 { budget = 4194304 }
            if budget > 134217728 { budget = 134217728 }
            layout.bytes = budget
            layout.work = budget
            layout.initialized = true
            layout.data = face.data
            layout.data_len = face.len
            layout.gdef_limit = face.gdef_off + face.gdef_len
            layout.properties = vec<u16>.alloc(&ac.heap, 65535 as u16, 256)
            layout.face_offset = face.face_offset
            layout.gsub_limit = face.gsub_off + face.gsub_len
            layout.gpos_limit = face.gpos_off + face.gpos_len
        }
        if !layout.charge(count, count * @sizeof(font_lookup_t)) { return null }
        if subst {
            layout.gsub = vec<font_lookup_t>.alloc(&ac.heap, font_lookup_t{}, count)
            lookup = &layout.gsub[index]
        } else {
            layout.gpos = vec<font_lookup_t>.alloc(&ac.heap, font_lookup_t{}, count)
            lookup = &layout.gpos[index]
        }
    }
    *lookup = font_lookup_t{offset: offset, limit: limit, kind: font_sfnt_u16(face.data, limit, offset), count: size, props: font_sfnt_lookup_props(face, offset), subst: subst}
    if subst {
        lookup.reverse = lookup.kind == 8
        if lookup.kind == 7 {
            var first = font_sfnt_u16(face.data, limit, offset + 6)
            lookup.reverse = first > 0 && font_sfnt_u16(face.data, limit, offset + first + 2) == 8
        }
    }
    if layout != null { lookup.prepare(face.data, layout) }
    return lookup
}
