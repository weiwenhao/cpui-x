mod render

fn font_digest_t.include(*self, int glyph):void {
    var one = 1 as u64
    self.groups = self.groups | (one << (((glyph >> 4) & 63) as u64))
    self.glyphs = self.glyphs | (one << ((glyph & 63) as u64))
    self.blocks = self.blocks | (one << (((glyph >> 6) & 63) as u64))
}

fn font_digest_t.fill(*self):void {
    var all = (0 as u64) - (1 as u64)
    self.groups = all
    self.glyphs = all
    self.blocks = all
}

fn font_digest_t.merge(*self, font_digest_t other):void {
    self.groups = self.groups | other.groups
    self.glyphs = self.glyphs | other.glyphs
    self.blocks = self.blocks | other.blocks
}

fn font_digest_t.intersects(*self, font_digest_t other):bool {
    return (self.groups & other.groups) != 0 && (self.glyphs & other.glyphs) != 0 && (self.blocks & other.blocks) != 0
}

fn font_digest_t.add_coverage(*self, anyptr data, int limit, int base, int field, ptr<font_layout_t> layout):bool {
    var rel = font_sfnt_u16(data, limit, field)
    if rel <= 0 { self.fill(); return true }
    var coverage = font_coverage_read(data, limit, base + rel)
    if coverage.count == 0 { self.fill(); return true }
    if !layout.charge(coverage.count, 0) { return false }
    coverage.add_digest(data, limit, self)
    return true
}

fn font_class_t.add_to(*self, anyptr data, int wanted, ptr<font_digest_t> digest, ptr<font_layout_t> layout):bool {
    if wanted <= 0 || self.width == 0 { digest.fill(); return true }
    if !layout.charge(self.count, 0) { return false }
    var index = 0
    for index < self.count {
        if self.start >= 0 {
            if font_layout_uint(data, self.limit, self.records + index * self.width, self.width) == wanted {
                digest.include(self.start + index)
            }
        } else {
            var record = self.records + index * (2 * self.width + 2)
            if font_sfnt_u16(data, self.limit, record + 2 * self.width) == wanted {
                var first = font_layout_uint(data, self.limit, record, self.width)
                var last = font_layout_uint(data, self.limit, record + self.width, self.width)
                if last < first { digest.fill(); return true }
                if !layout.charge(last - first + 1, 0) { return false }
                for first <= last {
                    digest.include(first)
                    first += 1
                }
            }
        }
        index += 1
    }
    return true
}

// Where a coverage-based context, or a reverse chain, names the coverage of the glyph after the first: 0 when it asks for none.
type font_context_t = struct {
    bool ok
    int input
    int ahead
}

fn font_context_read(anyptr data, int limit, int sub, int kind):font_context_t {
    var context = font_context_t{}
    var cursor = sub + 2
    if kind == 8 { cursor += 2 }
    if kind != 5 {
        var back = font_sfnt_u16(data, limit, cursor)
        if back < 0 { return context }
        cursor += 2 + back * 2
    }
    var count = 0
    if kind != 8 {
        var inputs = font_sfnt_u16(data, limit, cursor)
        if inputs <= 0 { return context }
        cursor += 2
        if kind == 5 {
            count = font_sfnt_u16(data, limit, cursor)
            cursor += 2
        }
        if inputs > 1 { context.input = cursor + 2 }
        cursor += inputs * 2
    }
    var stride = 4
    if kind != 5 {
        var ahead = font_sfnt_u16(data, limit, cursor)
        if ahead < 0 { return context }
        if ahead > 0 { context.ahead = cursor + 2 }
        cursor += 2 + ahead * 2
        count = font_sfnt_u16(data, limit, cursor)
        cursor += 2
        if kind == 8 { stride = 2 }
    }
    context.ok = count >= 0 && cursor + stride * count <= limit
    return context
}

// `input` and `ahead` are the classes of a class-based context.
fn font_subtable_t.rule_second(*self, anyptr data, int limit, int rule, ptr<font_class_t> input, ptr<font_class_t> ahead, ptr<font_digest_t> digest, ptr<font_layout_t> layout):bool {
    var cursor = rule
    if self.kind == 6 {
        var back = font_sfnt_u16(data, limit, cursor)
        if back < 0 { digest.fill(); return true }
        cursor += 2 + 2 * back
    }
    var inputs = font_sfnt_u16(data, limit, cursor)
    if inputs <= 0 { digest.fill(); return true }
    cursor += 2
    if self.kind == 5 { cursor += 2 }
    if inputs == 1 {
        if self.kind != 6 || font_sfnt_u16(data, limit, cursor) <= 0 { digest.fill(); return true }
        cursor += 2
    }
    var second = font_sfnt_u16(data, limit, cursor)
    if second < 0 { digest.fill(); return true }
    if self.format == 1 { digest.include(second); return true }
    if inputs == 1 { return ahead.add_to(data, second, digest, layout) }
    return input.add_to(data, second, digest, layout)
}

fn font_subtable_t.collect_sets(*self, anyptr data, int limit, ptr<font_digest_t> digest, ptr<font_layout_t> layout):bool {
    var field = self.target + 4
    var input = font_class_t{}
    var ahead = font_class_t{}
    if self.format == 2 && self.kind == 5 {
        input = font_relative_class(data, limit, self.target, 4)
        field += 2
    } else if self.format == 2 {
        input = font_relative_class(data, limit, self.target, 6)
        ahead = font_relative_class(data, limit, self.target, 8)
        field += 6
    }
    var sets = font_sfnt_u16(data, limit, field)
    if sets < 0 || field + 2 + sets * 2 > limit { digest.fill(); return true }
    if !layout.charge(sets, 0) { return false }
    var position = 0
    for position < sets {
        var rel = font_sfnt_u16(data, limit, field + 2 + position * 2)
        position += 1
        if rel <= 0 { continue }
        var base = self.target + rel
        var count = font_sfnt_u16(data, limit, base)
        if count < 0 || base + 2 + 2 * count > limit { digest.fill(); continue }
        if !layout.charge(count, 0) { return false }
        var index = 0
        for index < count {
            var value = font_sfnt_u16(data, limit, base + 2 + 2 * index)
            index += 1
            if value > 0 {
                var rule = base + value
                if self.kind == 4 {
                    var components = font_sfnt_u16(data, limit, rule + 2)
                    if components < 2 || rule + 2 + components * 2 > limit { digest.fill(); continue }
                    if !layout.charge(2 + components * 2, 0) { return false }
                    digest.include(font_sfnt_u16(data, limit, rule + 4))
                } else if !self.rule_second(data, limit, rule, &input, &ahead, digest, layout) { return false }
            }
        }
    }
    return true
}

fn font_subtable_t.collect_pairs(*self, anyptr data, int limit, ptr<font_digest_t> digest, ptr<font_layout_t> layout):bool {
    var first = font_sfnt_u16(data, limit, self.target + 4)
    var second = font_sfnt_u16(data, limit, self.target + 6)
    var count = font_sfnt_u16(data, limit, self.target + 8)
    var sets = self.target + 10
    if first < 0 || second < 0 || count <= 0 || sets + count * 2 > limit { digest.fill(); return true }
    if !layout.charge(2 * count, 0) { return false }
    var stride = 2 + font_sfnt_value_size(first) + font_sfnt_value_size(second)
    for index in 0..count {
        var rel = font_sfnt_u16(data, limit, sets + index * 2)
        var base = self.target + rel
        var size = font_sfnt_u16(data, limit, base)
        if rel <= 0 || size < 0 || base + 2 + size * stride > limit { digest.fill(); return true }
        if !layout.charge(size, 0) { return false }
        for item in 0..size { digest.include(font_sfnt_u16(data, limit, base + 2 + item * stride)) }
    }
    return true
}

// Adds to `digest` the glyphs that may come second where the subtable applies. False when that is more work than the layout has
// left; a context that does not fit its font is taken out (kind 0).
fn font_subtable_t.collect_seconds(*self, anyptr data, int limit, bool subst, ptr<font_digest_t> digest, ptr<font_layout_t> layout):bool {
    if subst {
        if self.kind == 4 && self.format == 1 { return self.collect_sets(data, limit, digest, layout) }
        if (self.kind == 5 || self.kind == 6) && (self.format == 1 || self.format == 2) { return self.collect_sets(data, limit, digest, layout) }
        if ((self.kind == 5 || self.kind == 6) && self.format == 3) || (self.kind == 8 && self.format == 1) {
            var context = font_context_read(data, limit, self.target, self.kind)
            if !context.ok {
                self.kind = 0
            } else if context.input > 0 {
                return digest.add_coverage(data, limit, self.target, context.input, layout)
            } else if self.kind == 6 && context.ahead > 0 {
                return digest.add_coverage(data, limit, self.target, context.ahead, layout)
            }
        }
    } else {
        if self.kind == 2 && self.format == 1 { return self.collect_pairs(data, limit, digest, layout) }
        if self.kind == 3 { digest.merge(self.digest); return true }
        if self.kind >= 4 && self.kind <= 6 { return digest.add_coverage(data, limit, self.target, self.target + 4, layout) }
    }
    digest.fill()
    return true
}
