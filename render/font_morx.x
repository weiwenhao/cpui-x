mod render

import allocator as ac

// Port of harfrust 0.16.2 aat/morx.rs and aat/map.rs, with what they use of read-fonts' morx,
// feat and AAT lookup parsing and of harfrust's Buffer: glyph substitution by the chains of
// state machines of a `morx` table. harfrust applies it in place of GSUB to horizontal text of
// a font that has one (planner.rs apply_morx), as Apple Color Emoji, Menlo and Helvetica need.
//
// Not ported: the legacy `mort` table, `ltag` language features, features on part of the text
// (the shaper's are global, so each chain has one set of flags), unsafe-to-break flags, and the
// acceleration (glyph sets, class caches, the start-state fast path), which changes no result.

const MORX_DELETED = 0xffff
const MORX_MAX_MATCHES = 64
const MORX_MAX_CONTEXT = 64

// The glyphs being substituted: HarfBuzz's output buffer followed by what is left of its input,
// as one list of `n` entries; `pos` is where the output ends and the input resumes (out_len,
// and idx). Each glyph keeps the index of the input it came from and its cluster.
pub type morx_buffer_t = struct {
    vec<u16> glyphs
    vec<int> source
    vec<u32> cluster
    int n
    int pos
    // Buffer::max_ops and successful.
    int ops
    bool ok
    bool reversed
}

// A buffer of `glyphs` from inputs 0.. with `clusters`.
pub fn morx_buffer_new(vec<u16> glyphs, vec<u32> clusters):morx_buffer_t {
    var n = glyphs.len()
    var b = morx_buffer_t{
        glyphs: vec<u16>.alloc(&ac.heap, 0 as u16, n),
        source: vec<int>.alloc(&ac.heap, 0, n),
        cluster: vec<u32>.alloc(&ac.heap, 0 as u32, n),
        n: n,
        ok: true,
    }
    var i = 0
    for i < n {
        b.glyphs[i] = glyphs[i]
        b.source[i] = i
        b.cluster[i] = clusters[i]
        i += 1
    }
    // Buffer::reset_max_ops: MAX_OPS_FACTOR per glyph, within MAX_OPS_MIN..MAX_OPS_DEFAULT.
    var ops = n * 65536
    if ops < 524288 { ops = 524288 }
    if ops > 0x3fffffff { ops = 0x3fffffff }
    b.ops = ops
    return b
}

pub fn morx_buffer_t.deinit(*self):void {
    self.glyphs.deinit()
    self.source.deinit()
    self.cluster.deinit()
}

fn morx_buffer_t.charge(*self, int count):bool {
    self.ops -= count
    if self.ops < 0 {
        self.ok = false
        return false
    }
    return true
}

fn morx_buffer_t.set_glyph(*self, int at, int glyph):void {
    self.glyphs[at] = glyph as u16
}

// Inserts a glyph with the source and cluster of entry `like` at `at`.
fn morx_buffer_t.insert(*self, int at, int glyph, int like):void {
    var source = self.source[like]
    var cluster = self.cluster[like]
    if self.n == self.glyphs.len() {
        self.glyphs.push(0 as u16)
        self.source.push(0)
        self.cluster.push(0 as u32)
    }
    var k = self.n
    for k > at {
        self.glyphs[k] = self.glyphs[k - 1]
        self.source[k] = self.source[k - 1]
        self.cluster[k] = self.cluster[k - 1]
        k -= 1
    }
    self.n += 1
    self.glyphs[at] = glyph as u16
    self.source[at] = source
    self.cluster[at] = cluster
}

fn morx_buffer_t.remove(*self, int at):void {
    var k = at
    for k + 1 < self.n {
        self.glyphs[k] = self.glyphs[k + 1]
        self.source[k] = self.source[k + 1]
        self.cluster[k] = self.cluster[k + 1]
        k += 1
    }
    self.n -= 1
}

fn morx_buffer_t.swap(*self, int a, int b):void {
    var g = self.glyphs[a]
    var s = self.source[a]
    var c = self.cluster[a]
    self.glyphs[a] = self.glyphs[b]
    self.source[a] = self.source[b]
    self.cluster[a] = self.cluster[b]
    self.glyphs[b] = g
    self.source[b] = s
    self.cluster[b] = c
}

fn morx_buffer_t.reverse_range(*self, int start, int end):void {
    var i = start
    var j = end - 1
    for i < j {
        self.swap(i, j)
        i += 1
        j -= 1
    }
}

// AatApplyContext::reverse_buffer.
fn morx_buffer_t.reverse(*self):void {
    self.reverse_range(0, self.n)
    self.reversed = !self.reversed
}

// Buffer::move_to of a buffer with output: only where output ends moves here, charged.
fn morx_buffer_t.move_to(*self, int i):bool {
    if !self.ok { return false }
    var count = i - self.pos
    if count < 0 { count = -count }
    if count > 0 && !self.charge(count) { return false }
    self.pos = i
    return true
}

// Buffer::copy_glyph: the current glyph output again, the input left at it.
fn morx_buffer_t.copy_glyph(*self):void {
    self.insert(self.pos, self.glyphs[self.pos] as int, self.pos)
    self.pos += 1
}

// Buffer::output_glyph: `glyph` output like the current glyph, or like the last output one at
// the end of the input.
fn morx_buffer_t.output_glyph(*self, int glyph):void {
    if self.pos == self.n && self.pos == 0 { return }
    var like = self.pos
    if self.pos == self.n { like = self.pos - 1 }
    self.insert(self.pos, glyph, like)
    self.pos += 1
}

// Buffer::skip_glyph: the current input glyph dropped.
fn morx_buffer_t.skip_glyph(*self):void {
    self.remove(self.pos)
}

// Buffer::replace_glyph: the current glyph output as `glyph`.
fn morx_buffer_t.replace_glyph(*self, int glyph):void {
    self.set_glyph(self.pos, glyph)
    self.pos += 1
}

fn morx_buffer_t.min_cluster(*self, int start, int end):u32 {
    var cluster = self.cluster[start]
    var i = start + 1
    for i < end {
        if self.cluster[i] < cluster { cluster = self.cluster[i] }
        i += 1
    }
    return cluster
}

// Buffer::merge_clusters of the input (in-place drivers, and deleted glyphs).
fn morx_buffer_t.merge_clusters(*self, int first, int last):void {
    var start = first
    var end = last
    if end - start < 2 { return }
    if !self.charge(end - start) { return }
    var cluster = self.min_cluster(start, end)
    if cluster != self.cluster[end - 1] {
        for end < self.n && self.cluster[end - 1] == self.cluster[end] {
            end += 1
        }
    }
    if cluster != self.cluster[start] {
        for self.pos < start && self.cluster[start - 1] == self.cluster[start] {
            start -= 1
        }
    }
    var i = start
    for i < end {
        self.cluster[i] = cluster
        i += 1
    }
}

// Buffer::merge_out_clusters: of the output, running on into the input.
fn morx_buffer_t.merge_out_clusters(*self, int first, int last):void {
    var start = first
    var end = last
    if end - start < 2 { return }
    if !self.charge(end - start) { return }
    var cluster = self.min_cluster(start, end)
    if cluster != self.cluster[start] {
        for start != 0 && self.cluster[start - 1] == self.cluster[start] {
            start -= 1
        }
    }
    if cluster != self.cluster[end - 1] {
        for end < self.pos && self.cluster[end - 1] == self.cluster[end] {
            end += 1
        }
    }
    var end_cluster = self.cluster[end - 1]
    if end == self.pos && end_cluster != cluster {
        var i = self.pos
        for i < self.n && self.cluster[i] == end_cluster {
            self.cluster[i] = cluster
            i += 1
        }
    }
    var k = start
    for k < end {
        self.cluster[k] = cluster
        k += 1
    }
}

// read-fonts LookupU16::value: the value for `glyph` in the AAT lookup table at byte `off` of
// the font, whose data ends at `end`; -1 when it has none. Formats 0, 2, 4, 6, 8 and 10.
fn morx_lookup(font_sfnt_t f, int off, int end, int glyph):int {
    if off < 0 || off + 2 > end || glyph < 0 { return -1 }
    var d = f.data
    var format = font_sfnt_u16(d, end, off)
    if format == 0 { return font_sfnt_u16(d, end, off + 2 + glyph * 2) }
    if format == 2 || format == 4 {
        // Segments of 6 bytes (last, first, value), searched by their first glyph.
        var count = font_sfnt_u16(d, end, off + 4)
        if count <= 0 { return -1 }
        var lo = 0
        var hi = count
        for lo < hi {
            var mid = (lo + hi) / 2
            var start = font_sfnt_u16(d, end, off + 12 + mid * 6 + 2)
            if start < 0 { return -1 }
            if start <= glyph { lo = mid + 1 } else { hi = mid }
        }
        var ix = lo - 1
        if ix < 0 { ix = 0 }
        var seg = off + 12 + ix * 6
        var last = font_sfnt_u16(d, end, seg)
        var first = font_sfnt_u16(d, end, seg + 2)
        var value = font_sfnt_u16(d, end, seg + 4)
        if last < 0 || first < 0 || value < 0 || glyph < first || glyph > last { return -1 }
        if format == 2 { return value }
        // Format 4: the value is the offset, from the table, of the segment's values.
        return font_sfnt_u16(d, end, off + value + (glyph - first) * 2)
    }
    if format == 6 {
        var count = font_sfnt_u16(d, end, off + 4)
        if count <= 0 { return -1 }
        var lo = 0
        var hi = count
        for lo < hi {
            var mid = (lo + hi) / 2
            var at = off + 12 + mid * 4
            var g = font_sfnt_u16(d, end, at)
            if g < 0 { return -1 }
            if g == glyph { return font_sfnt_u16(d, end, at + 2) }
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
        if first < 0 || count < 0 || ix < 0 || ix >= count { return -1 }
        var at = off + 8 + ix * unit
        if unit == 1 { return font_sfnt_u8(d, end, at) }
        if unit == 2 { return font_sfnt_u16(d, end, at) }
        if unit == 4 {
            var v = font_sfnt_u32(d, end, at)
            if v < 0 { return -1 }
            return v & 0xffff
        }
        return -1
    }
    return -1
}

// read-fonts ExtendedStateTable: a subtable's state machine, by absolute byte offsets.
type morx_machine_t = struct {
    bool ok
    int end
    int classes
    int class_off
    int state_off
    int entry_off
    // StateEntry: new state, flags and the subtable's payload.
    int entry_size
}

fn morx_machine(font_sfnt_t f, int data, int end, int payload):morx_machine_t {
    var classes = font_sfnt_u32(f.data, end, data)
    var class_off = font_sfnt_u32(f.data, end, data + 4)
    var state_off = font_sfnt_u32(f.data, end, data + 8)
    var entry_off = font_sfnt_u32(f.data, end, data + 12)
    var m = morx_machine_t{end: end, entry_size: 4 + payload}
    if classes < 0 || class_off < 0 || state_off < 0 || entry_off < 0 { return m }
    if data + state_off > end || data + entry_off > end || data + class_off + 2 > end { return m }
    m.ok = true
    m.classes = classes
    m.class_off = data + class_off
    m.state_off = data + state_off
    m.entry_off = data + entry_off
    return m
}

// get_morph_class: the class of `glyph`, out of bounds when the table has none for it.
fn morx_machine_t.class_of(self, font_sfnt_t f, int glyph):int {
    if glyph == MORX_DELETED { return 2 }
    var class = morx_lookup(f, self.class_off, self.end, glyph)
    if class < 0 { return 1 }
    return class
}

// ExtendedStateTable::entry: the byte offset of the entry for `state` and `class`, -1 out of
// the table.
fn morx_machine_t.entry(self, font_sfnt_t f, int state, int class):int {
    var c = class
    if c >= self.classes { c = 1 }
    if state < 0 { return -1 }
    var index = font_sfnt_u16(f.data, self.end, self.state_off + (state * self.classes + c) * 2)
    if index < 0 { return -1 }
    var entry = self.entry_off + index * self.entry_size
    if entry + self.entry_size > self.end { return -1 }
    return entry
}

// ContextualSubtable::lookup(index).value(glyph): -1 without a replacement.
fn morx_context_lookup(font_sfnt_t f, int table, int end, int index, int glyph):int {
    var at = table + index * 4
    if at + 4 > end { return -1 }
    var off = font_sfnt_u32(f.data, end, at)
    if off < 0 { return -1 }
    return morx_lookup(f, table + off, end, glyph)
}

// [Rearrangement](0)'s verbs: how many glyphs move from each end (3: two, reversed).
fn morx_rearrange_map(int verb):int {
    [int; 16] map = [0x00, 0x10, 0x01, 0x11, 0x20, 0x30, 0x02, 0x03, 0x12, 0x13, 0x21, 0x31, 0x22, 0x32, 0x23, 0x33]
    return map[verb & 15]
}

// RearrangementCtx::perform_action: the run start..end becomes its last `r` glyphs, its middle
// and its first `l`.
fn morx_rearrange(ptr<morx_buffer_t> b, int start, int end, int verb):void {
    var m = morx_rearrange_map(verb)
    var l = m >> 4
    var r = m & 15
    var reverse_l = l == 3
    var reverse_r = r == 3
    if l > 2 { l = 2 }
    if r > 2 { r = 2 }
    var len = end - start
    if len < l + r || len > MORX_MAX_CONTEXT { return }
    var through = b.pos + 1
    if through > b.n { through = b.n }
    b.merge_clusters(start, through)
    b.merge_clusters(start, end)
    var glyphs = vec<u16>.alloc(&ac.heap, 0 as u16, 0)
    var sources = vec<int>.alloc(&ac.heap, 0, 0)
    var clusters = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var order = vec<int>.alloc(&ac.heap, 0, 0)
    var k = len - r
    for k < len {
        order.push(start + k)
        k += 1
    }
    k = l
    for k < len - r {
        order.push(start + k)
        k += 1
    }
    k = 0
    for k < l {
        order.push(start + k)
        k += 1
    }
    k = 0
    for k < len {
        glyphs.push(b.glyphs[order[k]])
        sources.push(b.source[order[k]])
        clusters.push(b.cluster[order[k]])
        k += 1
    }
    k = 0
    for k < len {
        b.glyphs[start + k] = glyphs[k]
        b.source[start + k] = sources[k]
        b.cluster[start + k] = clusters[k]
        k += 1
    }
    if reverse_l { b.reverse_range(end - 2, end) }
    if reverse_r { b.reverse_range(start, start + 2) }
    glyphs.deinit()
    sources.deinit()
    clusters.deinit()
    order.deinit()
}

// InsertionCtx::perform_action's insertion of `count` glyphs from index `first` of the list at
// `list`, before the current glyph or after it.
fn morx_insert_here(font_sfnt_t f, ptr<morx_buffer_t> b, int list, int end, int first, int count, bool before):bool {
    if b.pos < b.n && !before { b.copy_glyph() }
    var i = 0
    for i < count {
        var glyph = font_sfnt_u16(f.data, end, list + (first + i) * 2)
        if glyph < 0 { return false }
        b.output_glyph(glyph)
        i += 1
    }
    if b.pos < b.n && !before { b.skip_glyph() }
    return true
}

// morx::drive with the subtable's DriverContext: runs the state machine of subtable `kind`
// (0 rearrangement, 1 contextual, 2 ligature, 5 insertion) at `data`..`end`.
fn morx_drive(font_sfnt_t f, ptr<morx_buffer_t> b, int kind, int data, int end):void {
    var payload = 0
    if kind == 1 || kind == 5 { payload = 4 }
    if kind == 2 { payload = 2 }
    var m = morx_machine(f, data, end, payload)
    if !m.ok { return }
    var extra = data + 16
    // Contextual: its lookups; ligature: actions, components and ligatures; insertion: glyphs.
    var table0 = data + font_sfnt_u32(f.data, end, extra)
    var table1 = data + font_sfnt_u32(f.data, end, extra + 4)
    var table2 = data + font_sfnt_u32(f.data, end, extra + 8)
    var in_place = kind == 0 || kind == 1
    // RearrangementCtx, ContextualCtx, InsertionCtx and LigatureCtx.
    var r_start = 0
    var r_end = 0
    var mark_set = false
    var mark = 0
    var matches = 0
    var positions = vec<int>.alloc(&ac.heap, 0, MORX_MAX_MATCHES)
    var state = 0
    b.pos = 0
    for true {
        var class = 0
        if b.pos < b.n { class = m.class_of(f, b.glyphs[b.pos] as int) }
        var entry = m.entry(f, state, class)
        if entry < 0 { break }
        var next_state = font_sfnt_u16(f.data, end, entry)
        var flags = font_sfnt_u16(f.data, end, entry + 2)
        if kind == 0 {
            if (flags & 0x8000) != 0 { r_start = b.pos }
            if (flags & 0x2000) != 0 {
                r_end = b.pos + 1
                if r_end > b.n { r_end = b.n }
            }
            if (flags & 15) != 0 && r_start < r_end { morx_rearrange(b, r_start, r_end, flags) }
        } else if kind == 1 {
            // CoreText applies neither substitution at the end of the text without a mark.
            if !(b.pos == b.n && !mark_set) {
                var mark_index = font_sfnt_u16(f.data, end, entry + 4)
                var current_index = font_sfnt_u16(f.data, end, entry + 6)
                if mark_index != 0xffff && mark < b.n {
                    var replaced = morx_context_lookup(f, table0, end, mark_index, b.glyphs[mark] as int)
                    if replaced >= 0 {
                        var through = b.pos + 1
                        if through > b.n { through = b.n }
                        var walk = through - mark
                        if walk >= 0 && walk <= 255 { b.ops -= walk }
                        b.set_glyph(mark, replaced)
                    }
                }
                var at = b.pos
                if at > b.n - 1 { at = b.n - 1 }
                if current_index != 0xffff && at >= 0 {
                    var current = morx_context_lookup(f, table0, end, current_index, b.glyphs[at] as int)
                    if current >= 0 { b.set_glyph(at, current) }
                }
                if (flags & 0x8000) != 0 {
                    mark_set = true
                    mark = b.pos
                }
            }
        } else if kind == 2 {
            if (flags & 0x8000) != 0 {
                // Never mark the same glyph twice, as DONT_ADVANCE may make it.
                if matches != 0 && positions[(matches - 1) % MORX_MAX_MATCHES] == b.pos { matches -= 1 }
                positions[matches % MORX_MAX_MATCHES] = b.pos
                matches += 1
            }
            if (flags & 0x2000) != 0 { matches = morx_ligate(f, b, positions, matches, font_sfnt_u16(f.data, end, entry + 4), table0, table1, table2, end) }
        } else if kind == 5 {
            var current_index = font_sfnt_u16(f.data, end, entry + 4)
            var marked_index = font_sfnt_u16(f.data, end, entry + 6)
            if marked_index != 0xffff || current_index != 0xffff {
                var mark_loc = b.pos
                var done = false
                if marked_index != 0xffff {
                    var count = flags & 0x1f
                    b.ops -= count
                    if b.ops <= 0 { done = true }
                    var out_end = b.pos
                    if !done && !b.move_to(mark) { done = true }
                    if !done && !morx_insert_here(f, b, table0, end, marked_index, count, (flags & 0x400) != 0) { done = true }
                    if !done && !b.move_to(out_end + count) { done = true }
                }
                if !done && (flags & 0x8000) != 0 { mark = mark_loc }
                if !done && current_index != 0xffff {
                    var count = (flags & 0x3e0) >> 5
                    b.ops -= count
                    if b.ops < 0 { done = true }
                    var out_end = b.pos
                    if !done && !morx_insert_here(f, b, table0, end, current_index, count, (flags & 0x800) != 0) { done = true }
                    // Without DONT_ADVANCE past what was inserted, else to it.
                    var to = out_end + count
                    if (flags & 0x4000) != 0 { to = out_end }
                    if !done { b.move_to(to) }
                }
            } else if (flags & 0x8000) != 0 {
                mark = b.pos
            }
        }
        state = next_state
        if b.pos >= b.n || !b.ok { break }
        // advance_state_machine.
        if (flags & 0x4000) == 0 {
            b.pos += 1
            if !b.ok { break }
        } else if !b.charge(1) {
            break
        }
    }
    positions.deinit()
    // Buffer::sync leaves the input at its start.
    if !in_place { b.pos = 0 }
}

// LigatureCtx::perform_action: the actions from index `action` on the components marked, each
// stored ligature replacing the first and deleting the others; returns the components left.
fn morx_ligate(font_sfnt_t f, ptr<morx_buffer_t> b, vec<int> positions, int matched, int first_action, int actions, int components, int ligatures, int end):int {
    var matches = matched
    var out_end = b.pos
    if matches == 0 || b.pos >= b.n { return matches }
    var action_index = first_action
    var cursor = matches
    var ligature = 0
    for true {
        if cursor == 0 {
            // Stack underflow: clear the stack.
            matches = 0
            break
        }
        cursor -= 1
        if !b.move_to(positions[cursor % MORX_MAX_MATCHES]) { return matches }
        var action = font_sfnt_u32(f.data, end, actions + action_index * 4)
        if action < 0 || b.pos >= b.n { break }
        // A 30-bit signed offset into the components, from the glyph.
        var offset = action & 0x3fffffff
        if (offset & 0x20000000) != 0 { offset -= 0x40000000 }
        var index = (b.glyphs[b.pos] as int) + offset
        if index < 0 { break }
        var component = font_sfnt_u16(f.data, end, components + index * 2)
        if component < 0 { break }
        ligature += component
        if (action & 0xc0000000) != 0 {
            var lig = font_sfnt_u16(f.data, end, ligatures + ligature * 2)
            if lig < 0 { break }
            b.replace_glyph(lig)
            var lig_end = positions[(matches - 1) % MORX_MAX_MATCHES] + 1
            // Now delete all the components after it.
            for matches - 1 > cursor {
                matches -= 1
                if !b.move_to(positions[matches % MORX_MAX_MATCHES]) { return matches }
                b.replace_glyph(MORX_DELETED)
            }
            if !b.move_to(lig_end) { return matches }
            b.merge_out_clusters(positions[cursor % MORX_MAX_MATCHES], b.pos)
        }
        action_index += 1
        if (action & 0x80000000) != 0 { break }
    }
    b.move_to(out_end)
    return matches
}

// apply_noncontextual: each glyph the lookup at `data` has a value for becomes it.
fn morx_noncontextual(font_sfnt_t f, ptr<morx_buffer_t> b, int data, int end):void {
    var i = 0
    for i < b.n {
        var glyph = morx_lookup(f, data, end, b.glyphs[i] as int)
        if glyph >= 0 { b.set_glyph(i, glyph) }
        i += 1
    }
}

// map.rs FeatureInfo: a requested (type, setting) of the font's `feat` table.
type morx_feature_t = struct {
    int kind
    int setting
    bool exclusive
    int seq
}

// layout.rs feature_mappings: an OpenType feature tag's AAT type and its settings that turn it
// on and off, as "tag,type,on,off".
fn morx_mapping(u32 tag):(int, int, int) {
    [string; 78] table = ['afrc,11,1,0', 'c2pc,38,2,0', 'c2sc,38,1,0', 'calt,36,0,1', 'case,33,0,1', 'clig,1,18,19', 'cpsp,33,2,3', 'cswh,36,4,5', 'dlig,1,4,5', 'expt,20,10,16', 'frac,11,2,0', 'fwid,22,1,7', 'halt,22,6,7', 'hist,40,0,1', 'hkna,34,0,1', 'hlig,1,20,21', 'hngl,23,1,0', 'hojo,20,12,16', 'hwid,22,2,7', 'ital,32,2,3', 'jp04,20,11,16', 'jp78,20,2,16', 'jp83,20,3,16', 'jp90,20,4,16', 'liga,1,2,3', 'lnum,21,1,2', 'mgrk,15,10,11', 'nlck,20,13,16', 'onum,21,0,2', 'ordn,10,3,0', 'palt,22,5,7', 'pcap,37,2,0', 'pkna,22,0,7', 'pnum,6,1,4', 'pwid,22,0,7', 'qwid,22,4,7', 'rlig,1,0,1', 'ruby,28,2,3', 'sinf,10,4,0', 'smcp,37,1,0', 'smpl,20,1,16', 'ss01,35,2,3', 'ss02,35,4,5', 'ss03,35,6,7', 'ss04,35,8,9', 'ss05,35,10,11', 'ss06,35,12,13', 'ss07,35,14,15', 'ss08,35,16,17', 'ss09,35,18,19', 'ss10,35,20,21', 'ss11,35,22,23', 'ss12,35,24,25', 'ss13,35,26,27', 'ss14,35,28,29', 'ss15,35,30,31', 'ss16,35,32,33', 'ss17,35,34,35', 'ss18,35,36,37', 'ss19,35,38,39', 'ss20,35,40,41', 'subs,10,2,0', 'sups,10,1,0', 'swsh,36,2,3', 'titl,19,4,0', 'tnam,20,14,16', 'tnum,6,0,4', 'trad,20,0,16', 'twid,22,3,7', 'unic,3,14,15', 'valt,22,5,7', 'vert,4,0,1', 'vhal,22,6,7', 'vkna,34,2,3', 'vpal,22,5,7', 'vrt2,4,0,1', 'vrtr,4,2,3', 'zero,14,4,5']
    var i = 0
    for i < 78 {
        var entry = table[i]
        var t = ((entry[0] as u32) << 24) | ((entry[1] as u32) << 16) | ((entry[2] as u32) << 8) | (entry[3] as u32)
        if t == tag {
            [int; 3] values = [0, 0, 0]
            var k = 0
            var at = 5
            for at < entry.len() {
                var ch = entry[at] as int
                if ch == 44 {
                    k += 1
                } else {
                    values[k] = values[k] * 10 + (ch - 48)
                }
                at += 1
            }
            return (values[0], values[1], values[2])
        }
        i += 1
    }
    return (-1, 0, 0)
}

// feat FeatureName for `kind`: (its number of settings, whether exclusive); -1 settings when
// the table has no such feature.
fn morx_feat_find(font_sfnt_t f, int kind):(int, bool) {
    if f.feat_off <= 0 || f.feat_len < 12 { return (-1, false) }
    var end = f.feat_off + f.feat_len
    if end > f.len { end = f.len }
    var count = font_sfnt_u16(f.data, end, f.feat_off + 4)
    var i = 0
    for i < count {
        var at = f.feat_off + 12 + i * 12
        var k = font_sfnt_u16(f.data, end, at)
        if k < 0 { break }
        if k == kind {
            var settings = font_sfnt_u16(f.data, end, at + 2)
            var flags = font_sfnt_u16(f.data, end, at + 8)
            return (settings, flags >= 0 && (flags & 0x8000) != 0)
        }
        i += 1
    }
    return (-1, false)
}

// morx_feature_t's Ord: by type, then setting pair (non-exclusive), then the latest first.
fn morx_feature_before(morx_feature_t a, morx_feature_t b):bool {
    if a.kind != b.kind { return a.kind < b.kind }
    if !a.exclusive && (a.setting & ~1) != (b.setting & ~1) { return a.setting < b.setting }
    return a.seq > b.seq
}

// AatMapBuilder::add_feature and compile: the (type, setting) pairs features (`tags` with
// `values`) ask of the font's `feat` table, sorted and one per type (or setting pair).
fn morx_requested(font_sfnt_t f, vec<u32> tags, vec<u32> values):vec<morx_feature_t> {
    var out = vec<morx_feature_t>.alloc(&ac.heap, morx_feature_t{}, 0)
    if f.feat_off <= 0 { return out }
    var aalt = font_sfnt_make_tag('aalt')
    var i = 0
    for i < tags.len() {
        var tag = tags[i]
        var value = values[i]
        if tag == aalt {
            var alternatives = morx_feat_find(f, 17)
            if alternatives[0] > 0 && value <= (0xffff as u32) { out.push(morx_feature_t{kind: 17, setting: value as int, exclusive: true, seq: out.len()}) }
        }
        var mapping = morx_mapping(tag)
        if mapping[0] >= 0 {
            var found = morx_feat_find(f, mapping[0])
            if found[0] <= 0 && mapping[0] == 37 && mapping[1] == 1 { found = morx_feat_find(f, 3) }
            if found[0] > 0 {
                var setting = mapping[2]
                if value != (0 as u32) { setting = mapping[1] }
                out.push(morx_feature_t{kind: mapping[0], setting: setting, exclusive: found[1], seq: out.len()})
            }
        }
        i += 1
    }
    // Insertion sort, then the first of each type or non-exclusive setting pair.
    var s = 1
    for s < out.len() {
        var item = out[s]
        var k = s
        for k > 0 && morx_feature_before(item, out[k - 1]) {
            out[k] = out[k - 1]
            k -= 1
        }
        out[k] = item
        s += 1
    }
    if out.len() < 2 { return out }
    var kept = vec<morx_feature_t>.alloc(&ac.heap, morx_feature_t{}, 0)
    kept.push(out[0])
    var j = 1
    for j < out.len() {
        var last = kept[kept.len() - 1]
        var non_exclusive = !out[j].exclusive && (out[j].setting & ~1) != (last.setting & ~1)
        if out[j].kind != last.kind || non_exclusive { kept.push(out[j]) }
        j += 1
    }
    out.deinit()
    return kept
}

fn morx_has(vec<morx_feature_t> wanted, int kind, int setting):bool {
    var i = 0
    for i < wanted.len() {
        if wanted[i].kind == kind && wanted[i].setting == setting { return true }
        i += 1
    }
    return false
}

// compile_chain: the chain's default flags, changed by the features asked for.
fn morx_chain_flags(font_sfnt_t f, int chain, int end, vec<morx_feature_t> wanted):int {
    var flags = font_sfnt_u32(f.data, end, chain)
    var count = font_sfnt_u32(f.data, end, chain + 8)
    var k = 0
    for k < count {
        var at = chain + 16 + k * 12
        if at + 12 > end { break }
        var kind = font_sfnt_u16(f.data, end, at)
        var setting = font_sfnt_u16(f.data, end, at + 2)
        var enable = font_sfnt_u32(f.data, end, at + 4)
        var disable = font_sfnt_u32(f.data, end, at + 8)
        var applies = morx_has(wanted, kind, setting)
        // Small caps of the letter case type, deprecated for the lower case one.
        if !applies && kind == 3 && setting == 3 { applies = morx_has(wanted, 37, 1) }
        if applies {
            flags = flags & disable
            flags = flags | enable
        }
        k += 1
    }
    return flags
}

// morx::apply: the font's chains on the buffer in logical order (`rtl` its direction). Deleted
// glyphs stay in the buffer: the caller takes them out when harfrust does, which is after positioning when the font has no GPOS. `tags` with `values` are the shaper's
// features, as Shaper::shape gives them.
pub fn font_sfnt_morx_apply(font_sfnt_t f, ptr<morx_buffer_t> b, vec<u32> tags, vec<u32> values, bool rtl):void {
    if f.morx_off <= 0 || f.morx_len < 8 || b.n == 0 { return }
    var base = f.morx_off
    var tend = base + f.morx_len
    if tend > f.len { tend = f.len }
    if font_sfnt_u16(f.data, tend, base) < 2 { return }
    var chains = font_sfnt_u32(f.data, tend, base + 4)
    var wanted = morx_requested(f, tags, values)
    var at = base + 8
    var c = 0
    for c < chains && at + 16 <= tend && b.ok {
        var length = font_sfnt_u32(f.data, tend, at + 4)
        if length < 16 { break }
        var chain_end = at + length
        if chain_end > tend { chain_end = tend }
        var flags = morx_chain_flags(f, at, chain_end, wanted)
        var features = font_sfnt_u32(f.data, chain_end, at + 8)
        var subtables = font_sfnt_u32(f.data, chain_end, at + 12)
        // A chain starts in logical order.
        if b.reversed { b.reverse() }
        var sub = at + 16 + features * 12
        var s = 0
        for s < subtables && sub + 12 <= chain_end {
            var slen = font_sfnt_u32(f.data, chain_end, sub)
            if slen < 12 { break }
            var send = sub + slen
            if send > chain_end { send = chain_end }
            var coverage = font_sfnt_u32(f.data, chain_end, sub + 4)
            var sub_flags = font_sfnt_u32(f.data, chain_end, sub + 8)
            var horizontal = (coverage & 0x20000000) != 0 || (coverage & 0x80000000) == 0
            if (flags & sub_flags) != 0 && horizontal {
                // Logical subtables reverse when backwards; others against the text's direction.
                var backwards = (coverage & 0x40000000) != 0
                var reverse = backwards
                if (coverage & 0x10000000) == 0 && rtl { reverse = !backwards }
                if reverse != b.reversed { b.reverse() }
                var kind = coverage & 0xff
                var data = sub + 12
                if kind == 4 {
                    morx_noncontextual(f, b, data, send)
                } else if kind == 0 || kind == 1 || kind == 2 || kind == 5 {
                    morx_drive(f, b, kind, data, send)
                }
                if !b.ok { break }
            }
            sub += slen
            s += 1
        }
        at += length
        c += 1
    }
    if b.reversed { b.reverse() }
    wanted.deinit()
}
