mod font

import allocator as ac

// Unicode Bidirectional Algorithm (UAX #9), ported from unicode-bidi 0.3.18,
// the crate cpui's text/line.rs lays lines out with: BidiInfo::new splits the
// text into paragraphs (P1-P3, FSI resolved to LRI/RLI), resolves explicit
// levels (X1-X10, explicit.rs), isolating run sequences (prepare.rs), weak and
// neutral types with bracket pairs (W1-W7, N0-N2, implicit.rs) and implicit
// levels (I1-I2), then assigns removed characters the level before them;
// visual_runs applies L1 to a line and L2 to its level runs. Like the crate it
// works per byte of the UTF-8 text, a character's class and level repeated
// over its bytes, so its rules apply in the same order to the same positions.

pub const BIDI_CLASS_L = 0
pub const BIDI_CLASS_R = 1
pub const BIDI_CLASS_AL = 2
pub const BIDI_CLASS_EN = 3
pub const BIDI_CLASS_AN = 4
pub const BIDI_CLASS_NSM = 5
pub const BIDI_CLASS_ON = 6
pub const BIDI_CLASS_WS = 7
pub const BIDI_CLASS_BN = 8
pub const BIDI_CLASS_ES = 9
pub const BIDI_CLASS_ET = 10
pub const BIDI_CLASS_CS = 11
pub const BIDI_CLASS_B = 12
pub const BIDI_CLASS_S = 13
pub const BIDI_CLASS_LRE = 14
pub const BIDI_CLASS_LRO = 15
pub const BIDI_CLASS_RLE = 16
pub const BIDI_CLASS_RLO = 17
pub const BIDI_CLASS_PDF = 18
pub const BIDI_CLASS_LRI = 19
pub const BIDI_CLASS_RLI = 20
pub const BIDI_CLASS_FSI = 21
pub const BIDI_CLASS_PDI = 22

// level.rs MAX_DEPTH.
const TEXT_BIDI_MAX_DEPTH = 125

// Override status of a directional status stack entry (explicit.rs).
const TEXT_BIDI_NEUTRAL = 0
const TEXT_BIDI_RTL = 1
const TEXT_BIDI_LTR = 2
const TEXT_BIDI_ISOLATE = 3

// The classes of ASCII, as g_text_bidi_class_runs gives them, without the search.
[u8; 128] g_text_bidi_ascii_classes = [
    8, 8, 8, 8, 8, 8, 8, 8, 8, 13, 12, 13, 7, 12, 8, 8,
    8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 12, 12, 12, 13,
    7, 6, 6, 10, 10, 10, 6, 6, 6, 6, 6, 9, 11, 9, 11, 11,
    3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 11, 6, 6, 6, 6, 6,
    6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 6,
    6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 8,
]

// char_data bidi_class: the Bidi_Class of `c`.
pub fn text_bidi_class(int c):int {
    if c >= 0 && c < 128 { return g_text_bidi_ascii_classes[c] as int }
    // Han
    if c >= 0x4e00 && c < 0xa000 { return BIDI_CLASS_L }
    return char_run_kind(&g_text_bidi_class_runs[0], TEXT_BIDI_CLASS_RUNS, c)
}

// bidi_matched_opening_bracket: the opening bracket `c` pairs with (its
// canonical equivalent for U+2329/U+232A), negated for an opening bracket;
// 0 when `c` is no paired bracket.
fn text_bidi_bracket(int c):int {
    var i = 0
    for i < TEXT_BIDI_BRACKET_PAIRS {
        var open = g_text_bidi_bracket_pairs[i * 3] as int
        var close = g_text_bidi_bracket_pairs[i * 3 + 1] as int
        if open == c || close == c {
            var skeleton = g_text_bidi_bracket_pairs[i * 3 + 2] as int
            if skeleton == 0 { skeleton = open }
            if open == c { return -skeleton }
            return skeleton
        }
        i += 1
    }
    return 0
}

fn text_bidi_removed_by_x9(int cls):bool {
    return cls == BIDI_CLASS_RLE || cls == BIDI_CLASS_LRE || cls == BIDI_CLASS_RLO || cls == BIDI_CLASS_LRO || cls == BIDI_CLASS_PDF || cls == BIDI_CLASS_BN
}

fn text_bidi_is_isolate_initiator(int cls):bool {
    return cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_FSI
}

// Neutral or isolate formatting character (B, S, WS, ON, FSI, LRI, RLI, PDI).
fn text_bidi_is_ni(int cls):bool {
    return cls == BIDI_CLASS_B || cls == BIDI_CLASS_S || cls == BIDI_CLASS_WS || cls == BIDI_CLASS_ON || cls == BIDI_CLASS_FSI || cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_PDI
}

fn text_bidi_level_class(int level):int {
    if (level % 2) == 1 { return BIDI_CLASS_R }
    return BIDI_CLASS_L
}

// Bytes of the UTF-8 character starting with byte `b`.
fn text_bidi_char_len(u8 b):int {
    var v = b as int
    if v < 0x80 { return 1 }
    if (v & 0xe0) == 0xc0 { return 2 }
    if (v & 0xf0) == 0xe0 { return 3 }
    if (v & 0xf8) == 0xf0 { return 4 }
    return 1
}

// The first byte starts one whatever it is.
fn text_bidi_is_char_start(string text, int i):bool {
    return i == 0 || ((text[i] as int) & 0xc0) != 0x80
}

// get_base_direction: the direction of the first character of type L, R or AL
// outside isolates in the first paragraph; LTR when there is none.
pub fn text_bidi_base_direction(string text):int {
    var isolates = 0
    var i = 0
    for i < text.len() {
        var cp = text_utf8_at(text, i)
        i = cp[1]
        var cls = text_bidi_class(cp[0])
        if cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_FSI {
            isolates += 1
        } else if cls == BIDI_CLASS_PDI {
            if isolates > 0 { isolates -= 1 }
        } else if cls == BIDI_CLASS_L {
            if isolates == 0 { return TEXT_DIRECTION_LTR }
        } else if cls == BIDI_CLASS_R || cls == BIDI_CLASS_AL {
            if isolates == 0 { return TEXT_DIRECTION_RTL }
        } else if cls == BIDI_CLASS_B {
            break
        }
    }
    return TEXT_DIRECTION_LTR
}

// A paragraph (ParagraphInfo) with the flags of compute_initial_info.
pub type text_bidi_para_t = struct {
    int start
    int end
    int level
    bool pure_ltr
    bool isolates
}

// BidiInfo: per byte the original classes (FSI resolved) and the resolved
// levels, and the paragraphs.
pub type text_bidi_info_t = struct {
    vec<u8> classes
    vec<u8> levels
    vec<text_bidi_para_t> paras
}

// BidiInfo::new(text, default_para_level): `default_level` is 0 or 1, or -1
// to take each paragraph's level from its first strong character.
pub fn text_bidi_info_new(string text, int default_level):text_bidi_info_t {
    var n = text.len()
    var classes = vec<u8>.alloc(&ac.heap, 0 as u8, n)
    var paras = vec<text_bidi_para_t>.alloc(&ac.heap, text_bidi_para_t{}, 0)
    // compute_initial_info: the starts of the isolates we are inside.
    var isolate_stack = vec<int>.alloc(&ac.heap, 0, 0)
    var isolate_depth = 0
    var para_start = 0
    var para_level = default_level
    var pure_ltr = true
    var has_isolates = false
    var i = 0
    for i < n {
        var cp = text_utf8_at(text, i)
        var next = cp[1]
        var cls = text_bidi_class(cp[0])
        var k = i
        for k < next {
            classes[k] = cls as u8
            k += 1
        }
        if cls == BIDI_CLASS_B {
            // P1: the separator stays with the paragraph before it.
            var level = para_level
            if level < 0 { level = 0 }
            paras.push(text_bidi_para_t{start: para_start, end: next, level: level, pure_ltr: pure_ltr, isolates: has_isolates})
            para_start = next
            para_level = default_level
            pure_ltr = true
            has_isolates = false
            isolate_depth = 0
        } else if cls == BIDI_CLASS_L || cls == BIDI_CLASS_R || cls == BIDI_CLASS_AL {
            if cls != BIDI_CLASS_L { pure_ltr = false }
            if isolate_depth > 0 {
                var start = isolate_stack[isolate_depth - 1]
                if (classes[start] as int) == BIDI_CLASS_FSI {
                    // X5c: the first strong character before the matching PDI.
                    var resolved = BIDI_CLASS_RLI
                    if cls == BIDI_CLASS_L { resolved = BIDI_CLASS_LRI }
                    var j = 0
                    for j < 3 {
                        classes[start + j] = resolved as u8
                        j += 1
                    }
                }
            } else if para_level < 0 {
                // P2: the first strong character outside isolates.
                para_level = 0
                if cls != BIDI_CLASS_L { para_level = 1 }
            }
        } else if cls == BIDI_CLASS_AN || cls == BIDI_CLASS_LRE || cls == BIDI_CLASS_RLE || cls == BIDI_CLASS_LRO || cls == BIDI_CLASS_RLO {
            pure_ltr = false
        } else if cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_FSI {
            pure_ltr = false
            has_isolates = true
            if isolate_depth < isolate_stack.len() {
                isolate_stack[isolate_depth] = i
            } else {
                isolate_stack.push(i)
            }
            isolate_depth += 1
        } else if cls == BIDI_CLASS_PDI {
            if isolate_depth > 0 { isolate_depth -= 1 }
        }
        i = next
    }
    if para_start < n {
        var last_level = para_level
        if last_level < 0 { last_level = 0 }
        paras.push(text_bidi_para_t{start: para_start, end: n, level: last_level, pure_ltr: pure_ltr, isolates: has_isolates})
    }
    isolate_stack.deinit()
    var levels = vec<u8>.alloc(&ac.heap, 0 as u8, n)
    var processing = vec<u8>.alloc(&ac.heap, 0 as u8, n)
    i = 0
    for i < n {
        processing[i] = classes[i]
        i += 1
    }
    var pi = 0
    for pi < paras.len() {
        text_bidi_resolve_para(text, paras[pi], classes, processing, levels)
        pi += 1
    }
    processing.deinit()
    return text_bidi_info_t{classes: classes, levels: levels, paras: paras}
}

pub fn text_bidi_info_t.free(*self):void {
    self.classes.deinit()
    self.levels.deinit()
    self.paras.deinit()
}

// compute_bidi_info_for_para.
fn text_bidi_resolve_para(string text, text_bidi_para_t para, vec<u8> classes, vec<u8> processing, vec<u8> levels):void {
    var i = para.start
    for i < para.end {
        levels[i] = para.level as u8
        i += 1
    }
    if para.level == 0 && para.pure_ltr { return }
    // Level runs as start/end pairs.
    var runs = vec<int>.alloc(&ac.heap, 0, 0)
    text_bidi_explicit(text, para, classes, processing, levels, &runs)
    var nruns = runs.len() / 2
    // Isolating run sequences: each a chain of level runs through `next`.
    var next = vec<int>.alloc(&ac.heap, -1, nruns)
    var heads = vec<int>.alloc(&ac.heap, 0, 0)
    if !para.isolates {
        var r = 0
        for r < nruns {
            heads.push(r)
            r += 1
        }
    } else {
        // Open sequences (head, tail), the bottom one empty.
        var open_head = vec<int>.alloc(&ac.heap, -1, 1)
        var open_tail = vec<int>.alloc(&ac.heap, -1, 1)
        var open_len = 1
        var r = 0
        for r < nruns {
            var rs = runs[r * 2]
            var re = runs[r * 2 + 1]
            var start_class = classes[rs] as int
            var end_class = start_class
            var k = re - 1
            for k >= rs {
                if !text_bidi_removed_by_x9(classes[k] as int) {
                    end_class = classes[k] as int
                    break
                }
                k -= 1
            }
            var head = r
            var tail = r
            if start_class == BIDI_CLASS_PDI && open_len > 1 {
                open_len -= 1
                head = open_head[open_len]
                tail = open_tail[open_len]
                if head < 0 {
                    head = r
                } else {
                    next[tail] = r
                }
                tail = r
            }
            if text_bidi_is_isolate_initiator(end_class) {
                if open_len < open_head.len() {
                    open_head[open_len] = head
                    open_tail[open_len] = tail
                } else {
                    open_head.push(head)
                    open_tail.push(tail)
                }
                open_len += 1
            } else {
                heads.push(head)
            }
            r += 1
        }
        var s = open_len - 1
        for s >= 0 {
            if open_head[s] >= 0 { heads.push(open_head[s]) }
            s -= 1
        }
        open_head.deinit()
        open_tail.deinit()
    }
    // Each sequence's bytes in order, and every byte's place in its sequence.
    var flat = vec<int>.alloc(&ac.heap, 0, para.end - para.start)
    var place = vec<int>.alloc(&ac.heap, 0, text.len())
    var hi = 0
    for hi < heads.len() {
        var m = 0
        var r = heads[hi]
        for r >= 0 {
            var b = runs[r * 2]
            for b < runs[r * 2 + 1] {
                flat[m] = b
                place[b] = m
                m += 1
                b += 1
            }
            r = next[r]
        }
        var bounds = text_bidi_sequence_bounds(para, classes, levels, runs, next, heads[hi], flat, m)
        text_bidi_resolve_weak(text, flat, m, bounds[0], bounds[1], processing)
        text_bidi_resolve_neutral(text, flat, place, m, bounds[0], bounds[1], runs, next, heads[hi], levels, classes, processing)
        hi += 1
    }
    flat.deinit()
    place.deinit()
    heads.deinit()
    next.deinit()
    runs.deinit()
    // I1-I2.
    i = para.start
    for i < para.end {
        var level = levels[i] as int
        var cls = processing[i] as int
        if (level % 2) == 0 {
            if cls == BIDI_CLASS_AN || cls == BIDI_CLASS_EN {
                level += 2
            } else if cls == BIDI_CLASS_R {
                level += 1
            }
        } else if cls == BIDI_CLASS_L || cls == BIDI_CLASS_EN || cls == BIDI_CLASS_AN {
            level += 1
        }
        levels[i] = level as u8
        i += 1
    }
    // assign_levels_to_removed_chars.
    i = para.start
    for i < para.end {
        if text_bidi_removed_by_x9(classes[i] as int) {
            if i > para.start {
                levels[i] = levels[i - 1]
            } else {
                levels[i] = para.level as u8
            }
        }
        i += 1
    }
}

// explicit::compute: explicit levels and the level runs of the paragraph.
fn text_bidi_explicit(string text, text_bidi_para_t para, vec<u8> classes, vec<u8> processing, vec<u8> levels, ptr<vec<int>> runs):void {
    var stack_level = vec<int>.alloc(&ac.heap, para.level, 1)
    var stack_status = vec<int>.alloc(&ac.heap, TEXT_BIDI_NEUTRAL, 1)
    var depth = 1
    var overflow_isolates = 0
    var overflow_embeddings = 0
    var valid_isolates = 0
    var run_level = 0
    var run_start = para.start
    var i = para.start
    for i < para.end {
        var len = text_bidi_char_len(text[i])
        if i + len > para.end { len = para.end - i }
        var last_level = stack_level[depth - 1]
        var last_status = stack_status[depth - 1]
        var cls = classes[i] as int
        if cls == BIDI_CLASS_RLE || cls == BIDI_CLASS_LRE || cls == BIDI_CLASS_RLO || cls == BIDI_CLASS_LRO || cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_FSI {
            levels[i] = last_level as u8
            var isolate = text_bidi_is_isolate_initiator(cls)
            if isolate {
                if last_status == TEXT_BIDI_RTL {
                    processing[i] = BIDI_CLASS_R as u8
                } else if last_status == TEXT_BIDI_LTR {
                    processing[i] = BIDI_CLASS_L as u8
                }
            }
            // new_explicit_next_ltr / new_explicit_next_rtl.
            var new_level = last_level + 2
            if (last_level % 2) == 1 { new_level = last_level + 1 }
            if cls == BIDI_CLASS_RLE || cls == BIDI_CLASS_RLO || cls == BIDI_CLASS_RLI {
                new_level = last_level + 1
                if (last_level % 2) == 1 { new_level = last_level + 2 }
            }
            if new_level <= TEXT_BIDI_MAX_DEPTH && overflow_isolates == 0 && overflow_embeddings == 0 {
                var status = TEXT_BIDI_NEUTRAL
                if cls == BIDI_CLASS_RLO {
                    status = TEXT_BIDI_RTL
                } else if cls == BIDI_CLASS_LRO {
                    status = TEXT_BIDI_LTR
                } else if isolate {
                    status = TEXT_BIDI_ISOLATE
                }
                if depth < stack_level.len() {
                    stack_level[depth] = new_level
                    stack_status[depth] = status
                } else {
                    stack_level.push(new_level)
                    stack_status.push(status)
                }
                depth += 1
                if isolate {
                    valid_isolates += 1
                } else {
                    levels[i] = new_level as u8
                }
            } else if isolate {
                overflow_isolates += 1
            } else if overflow_isolates == 0 {
                overflow_embeddings += 1
            }
            if !isolate { processing[i] = BIDI_CLASS_BN as u8 }
        } else if cls == BIDI_CLASS_PDI {
            if overflow_isolates > 0 {
                overflow_isolates -= 1
            } else if valid_isolates > 0 {
                overflow_embeddings = 0
                for depth > 0 {
                    depth -= 1
                    if stack_status[depth] == TEXT_BIDI_ISOLATE { break }
                }
                valid_isolates -= 1
            }
            levels[i] = stack_level[depth - 1] as u8
            var top = stack_status[depth - 1]
            if top == TEXT_BIDI_RTL {
                processing[i] = BIDI_CLASS_R as u8
            } else if top == TEXT_BIDI_LTR {
                processing[i] = BIDI_CLASS_L as u8
            }
        } else if cls == BIDI_CLASS_PDF {
            if overflow_isolates == 0 {
                if overflow_embeddings > 0 {
                    overflow_embeddings -= 1
                } else if last_status != TEXT_BIDI_ISOLATE && depth >= 2 {
                    depth -= 1
                }
            }
            levels[i] = stack_level[depth - 1] as u8
            processing[i] = BIDI_CLASS_BN as u8
        } else if cls != BIDI_CLASS_B {
            levels[i] = last_level as u8
            if cls != BIDI_CLASS_BN {
                if last_status == TEXT_BIDI_RTL {
                    processing[i] = BIDI_CLASS_R as u8
                } else if last_status == TEXT_BIDI_LTR {
                    processing[i] = BIDI_CLASS_L as u8
                }
            }
        }
        var j = 1
        for j < len {
            levels[i + j] = levels[i]
            processing[i + j] = processing[i]
            j += 1
        }
        if i == para.start {
            run_level = levels[i] as int
        } else if !text_bidi_removed_by_x9(cls) && (levels[i] as int) != run_level {
            runs.push(run_start)
            runs.push(i)
            run_level = levels[i] as int
            run_start = i
        }
        i += len
    }
    if para.end > run_start {
        runs.push(run_start)
        runs.push(para.end)
    }
    stack_level.deinit()
    stack_status.deinit()
}

// prepare::isolating_run_sequences: sos and eos of the sequence whose `m`
// bytes are `flat`, as (sos, eos) classes.
fn text_bidi_sequence_bounds(text_bidi_para_t para, vec<u8> classes, vec<u8> levels, vec<int> runs, vec<int> next, int head, vec<int> flat, int m):(int, int) {
    var start = flat[0]
    var tail = head
    for next[tail] >= 0 {
        tail = next[tail]
    }
    var end = runs[tail * 2 + 1]
    var seq_level = levels[start] as int
    var k = 0
    for k < m {
        if !text_bidi_removed_by_x9(classes[flat[k]] as int) {
            seq_level = levels[flat[k]] as int
            break
        }
        k += 1
    }
    var end_level = levels[end - 1] as int
    k = m - 1
    for k >= 0 {
        if !text_bidi_removed_by_x9(classes[flat[k]] as int) {
            end_level = levels[flat[k]] as int
            break
        }
        k -= 1
    }
    var pred_level = para.level
    var b = start - 1
    for b >= para.start {
        if !text_bidi_removed_by_x9(classes[b] as int) {
            pred_level = levels[b] as int
            break
        }
        b -= 1
    }
    // The last character kept before the end: an isolate initiator there is
    // unmatched, and the sequence ends at the paragraph's level.
    var last_kept = BIDI_CLASS_BN
    b = end - 1
    for b >= para.start {
        if !text_bidi_removed_by_x9(classes[b] as int) {
            last_kept = classes[b] as int
            break
        }
        b -= 1
    }
    var succ_level = para.level
    if !text_bidi_is_isolate_initiator(last_kept) {
        b = end
        for b < para.end {
            if !text_bidi_removed_by_x9(classes[b] as int) {
                succ_level = levels[b] as int
                break
            }
            b += 1
        }
    }
    var sos_level = seq_level
    if pred_level > sos_level { sos_level = pred_level }
    var eos_level = end_level
    if succ_level > eos_level { eos_level = succ_level }
    return (text_bidi_level_class(sos_level), text_bidi_level_class(eos_level))
}

// implicit::resolve_weak (W1-W7) over the `m` bytes `flat` of one sequence.
fn text_bidi_resolve_weak(string text, vec<int> flat, int m, int sos, int eos, vec<u8> processing):void {
    var prev_w4 = sos
    var prev_w5 = sos
    var prev_w1 = sos
    var last_strong_al = false
    var et = vec<int>.alloc(&ac.heap, 0, 0)
    var et_len = 0
    var bn = vec<int>.alloc(&ac.heap, 0, 0)
    var bn_len = 0
    var p = 0
    for p < m {
        var i = flat[p]
        if (processing[i] as int) == BIDI_CLASS_BN {
            if bn_len < bn.len() { bn[bn_len] = i } else { bn.push(i) }
            bn_len += 1
            p += 1
            continue
        }
        var w2_class = processing[i] as int
        // W1.
        if (processing[i] as int) == BIDI_CLASS_NSM {
            var resolved = prev_w1
            if prev_w1 == BIDI_CLASS_RLI || prev_w1 == BIDI_CLASS_LRI || prev_w1 == BIDI_CLASS_FSI || prev_w1 == BIDI_CLASS_PDI { resolved = BIDI_CLASS_ON }
            processing[i] = resolved as u8
            w2_class = resolved
        }
        prev_w1 = processing[i] as int
        // W2, W3.
        if (processing[i] as int) == BIDI_CLASS_EN {
            if last_strong_al { processing[i] = BIDI_CLASS_AN as u8 }
        } else if (processing[i] as int) == BIDI_CLASS_AL {
            processing[i] = BIDI_CLASS_R as u8
        }
        if w2_class == BIDI_CLASS_L || w2_class == BIDI_CLASS_R {
            last_strong_al = false
        } else if w2_class == BIDI_CLASS_AL {
            last_strong_al = true
        }
        var before_w456 = processing[i] as int
        var cls = processing[i] as int
        if cls == BIDI_CLASS_EN {
            // W5: terminators next to a European number.
            var e = 0
            for e < et_len {
                processing[et[e]] = BIDI_CLASS_EN as u8
                e += 1
            }
            et_len = 0
        } else if cls == BIDI_CLASS_ES || cls == BIDI_CLASS_CS {
            if text_bidi_is_char_start(text, i) {
                var len = text_bidi_char_len(text[i])
                var next_class = eos
                var q = p + len
                for q < m {
                    var nc = processing[flat[q]] as int
                    if !text_bidi_removed_by_x9(nc) {
                        next_class = nc
                        break
                    }
                    q += 1
                }
                if next_class == BIDI_CLASS_EN && last_strong_al { next_class = BIDI_CLASS_AN }
                var result = BIDI_CLASS_ON
                if prev_w4 == BIDI_CLASS_EN && next_class == BIDI_CLASS_EN {
                    result = BIDI_CLASS_EN
                } else if prev_w4 == BIDI_CLASS_AN && cls == BIDI_CLASS_CS && next_class == BIDI_CLASS_AN {
                    result = BIDI_CLASS_AN
                }
                processing[i] = result as u8
                if result == BIDI_CLASS_ON {
                    // W6 for the explicit formatting characters around it.
                    q = p - 1
                    for q >= 0 {
                        if (processing[flat[q]] as int) != BIDI_CLASS_BN { break }
                        processing[flat[q]] = BIDI_CLASS_ON as u8
                        q -= 1
                    }
                    q = p + len
                    for q < m {
                        if (processing[flat[q]] as int) != BIDI_CLASS_BN { break }
                        processing[flat[q]] = BIDI_CLASS_ON as u8
                        q += 1
                    }
                }
            } else {
                processing[i] = processing[i - 1]
            }
        } else if cls == BIDI_CLASS_ET {
            if prev_w5 == BIDI_CLASS_EN {
                processing[i] = BIDI_CLASS_EN as u8
            } else {
                var b = 0
                for b < bn_len {
                    if et_len < et.len() { et[et_len] = bn[b] } else { et.push(bn[b]) }
                    et_len += 1
                    b += 1
                }
                if et_len < et.len() { et[et_len] = i } else { et.push(i) }
                et_len += 1
            }
        }
        bn_len = 0
        prev_w5 = processing[i] as int
        if prev_w5 != BIDI_CLASS_ET {
            // W6: terminators not next to a European number.
            var e2 = 0
            for e2 < et_len {
                processing[et[e2]] = BIDI_CLASS_ON as u8
                e2 += 1
            }
            et_len = 0
        }
        prev_w4 = before_w456
        p += 1
    }
    var e3 = 0
    for e3 < et_len {
        processing[et[e3]] = BIDI_CLASS_ON as u8
        e3 += 1
    }
    et.deinit()
    bn.deinit()
    // W7.
    var last_strong_l = sos == BIDI_CLASS_L
    p = 0
    for p < m {
        var i2 = flat[p]
        var c = processing[i2] as int
        if c == BIDI_CLASS_EN {
            if last_strong_l { processing[i2] = BIDI_CLASS_L as u8 }
        } else if c == BIDI_CLASS_L {
            last_strong_l = true
        } else if c == BIDI_CLASS_R || c == BIDI_CLASS_AL {
            last_strong_l = false
        }
        p += 1
    }
}

// implicit::resolve_neutral (N0-N2) over one sequence; `place` gives each
// byte's position in `flat`.
fn text_bidi_resolve_neutral(string text, vec<int> flat, vec<int> place, int m, int sos, int eos, vec<int> runs, vec<int> next, int head, vec<u8> levels, vec<u8> classes, vec<u8> processing):void {
    var e = text_bidi_level_class(levels[flat[0]] as int)
    var not_e = BIDI_CLASS_L
    if e == BIDI_CLASS_L { not_e = BIDI_CLASS_R }
    // BD16: bracket pairs among the ON characters, as opening/closing bytes.
    var pair_open = vec<int>.alloc(&ac.heap, 0, 0)
    var pair_close = vec<int>.alloc(&ac.heap, 0, 0)
    var stack_bracket = vec<int>.alloc(&ac.heap, 0, 0)
    var stack_at = vec<int>.alloc(&ac.heap, 0, 0)
    var stack_len = 0
    var r = head
    for r >= 0 {
        var b = runs[r * 2]
        for b < runs[r * 2 + 1] {
            var cp = text_utf8_at(text, b)
            var at = b
            b = cp[1]
            if (processing[at] as int) != BIDI_CLASS_ON { continue }
            var matched = text_bidi_bracket(cp[0])
            if matched == 0 { continue }
            if matched < 0 {
                // No room on the stack: stop for the rest of this run.
                if stack_len >= 63 { break }
                if stack_len < stack_bracket.len() {
                    stack_bracket[stack_len] = -matched
                    stack_at[stack_len] = at
                } else {
                    stack_bracket.push(-matched)
                    stack_at.push(at)
                }
                stack_len += 1
            } else {
                var s = stack_len - 1
                for s >= 0 {
                    if stack_bracket[s] == matched {
                        pair_open.push(stack_at[s])
                        pair_close.push(at)
                        stack_len = s
                        break
                    }
                    s -= 1
                }
            }
        }
        r = next[r]
    }
    stack_bracket.deinit()
    stack_at.deinit()
    // Sorted by the opening bracket (stable, as sort_by_key).
    var pn = pair_open.len()
    var x = 1
    for x < pn {
        var o = pair_open[x]
        var c = pair_close[x]
        var y = x - 1
        for y >= 0 && pair_open[y] > o {
            pair_open[y + 1] = pair_open[y]
            pair_close[y + 1] = pair_close[y]
            y -= 1
        }
        pair_open[y + 1] = o
        pair_close[y + 1] = c
        x += 1
    }
    // N0.
    var pi = 0
    for pi < pn {
        var open = pair_open[pi]
        var close = pair_close[pi]
        pi += 1
        var found_e = false
        var found_not_e = false
        var open_len = text_bidi_char_len(text[open])
        var q = place[open] + open_len
        for q < m {
            var inside = flat[q]
            if inside >= close { break }
            var cls = processing[inside] as int
            if cls == e {
                found_e = true
            } else if cls == not_e {
                found_not_e = true
            } else if cls == BIDI_CLASS_EN || cls == BIDI_CLASS_AN {
                if e == BIDI_CLASS_L { found_not_e = true } else { found_e = true }
            }
            if found_e { break }
            q += 1
        }
        var chosen = -1
        if found_e {
            chosen = e
        } else if found_not_e {
            var previous = sos
            q = place[open] - 1
            for q >= 0 {
                var pc = processing[flat[q]] as int
                if pc == BIDI_CLASS_L || pc == BIDI_CLASS_R || pc == BIDI_CLASS_EN || pc == BIDI_CLASS_AN {
                    previous = pc
                    break
                }
                q -= 1
            }
            if previous == BIDI_CLASS_EN || previous == BIDI_CLASS_AN { previous = BIDI_CLASS_R }
            chosen = previous
        }
        if chosen < 0 { continue }
        var close_len = text_bidi_char_len(text[close])
        var k = 0
        for k < open_len {
            processing[open + k] = chosen as u8
            k += 1
        }
        k = 0
        for k < close_len {
            processing[close + k] = chosen as u8
            k += 1
        }
        q = place[open] - 1
        for q >= 0 {
            if (processing[flat[q]] as int) != BIDI_CLASS_BN { break }
            processing[flat[q]] = chosen as u8
            q -= 1
        }
        // Marks right after a bracket take its new type.
        q = place[open] + open_len
        for q < m {
            var idx = flat[q]
            if (classes[idx] as int) == BIDI_CLASS_NSM || (processing[idx] as int) == BIDI_CLASS_BN {
                processing[idx] = chosen as u8
            } else {
                break
            }
            q += 1
        }
        q = place[close] + close_len
        for q < m {
            var idx2 = flat[q]
            if (classes[idx2] as int) == BIDI_CLASS_NSM || (processing[idx2] as int) == BIDI_CLASS_BN {
                processing[idx2] = chosen as u8
            } else {
                break
            }
            q += 1
        }
    }
    pair_open.deinit()
    pair_close.deinit()
    // N1, N2.
    var prev_class = sos
    var p = 0
    for p < m {
        var i = flat[p]
        p += 1
        var cls0 = processing[i] as int
        if text_bidi_is_ni(cls0) || cls0 == BIDI_CLASS_BN {
            var first = p - 1
            var last = m
            var next_class = eos
            for p < m {
                var j = flat[p]
                p += 1
                i = j
                var nc = processing[j] as int
                if text_bidi_is_ni(nc) || nc == BIDI_CLASS_BN { continue }
                next_class = nc
                last = p - 1
                break
            }
            var strong_prev = prev_class == BIDI_CLASS_R || prev_class == BIDI_CLASS_AN || prev_class == BIDI_CLASS_EN
            var strong_next = next_class == BIDI_CLASS_R || next_class == BIDI_CLASS_AN || next_class == BIDI_CLASS_EN
            var new_class = e
            if prev_class == BIDI_CLASS_L && next_class == BIDI_CLASS_L {
                new_class = BIDI_CLASS_L
            } else if strong_prev && strong_next {
                new_class = BIDI_CLASS_R
            }
            var q2 = first
            for q2 < last {
                processing[flat[q2]] = new_class as u8
                q2 += 1
            }
        }
        prev_class = processing[i] as int
    }
}

// The levels of line `start..end` of paragraph `para` after L1, per byte.
fn text_bidi_line_levels(string text, text_bidi_info_t info, text_bidi_para_t para, int start, int end):vec<u8> {
    var levels = vec<u8>.alloc(&ac.heap, 0 as u8, end - start)
    var i = start
    for i < end {
        levels[i - start] = info.levels[i]
        i += 1
    }
    var reset_from = start
    var has_from = true
    var reset_to = -1
    var prev_level = para.level
    i = start
    for i < end {
        var len = text_bidi_char_len(text[i])
        if i + len > end { len = end - i }
        var cls = info.classes[i] as int
        if cls == BIDI_CLASS_B || cls == BIDI_CLASS_S {
            reset_to = i + len
            if !has_from {
                reset_from = i
                has_from = true
            }
        } else if cls == BIDI_CLASS_WS || cls == BIDI_CLASS_FSI || cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_PDI {
            if !has_from {
                reset_from = i
                has_from = true
            }
        } else if text_bidi_removed_by_x9(cls) {
            if !has_from {
                reset_from = i
                has_from = true
            }
            var k = 0
            for k < len {
                levels[i - start + k] = prev_level as u8
                k += 1
            }
        } else {
            has_from = false
        }
        if has_from && reset_to >= 0 {
            var z = reset_from
            for z < reset_to {
                levels[z - start] = para.level as u8
                z += 1
            }
            has_from = false
            reset_to = -1
        }
        prev_level = levels[i - start] as int
        i += len
    }
    if has_from {
        var z2 = reset_from
        for z2 < end {
            levels[z2 - start] = para.level as u8
            z2 += 1
        }
    }
    return levels
}

// The runs of a line in visual order (visual_runs): byte ranges and levels.
pub type text_bidi_runs_t = struct {
    int dir
    vec<int> starts
    vec<int> ends
    vec<u8> levels
}

pub fn text_bidi_runs_t.free(*self):void {
    self.starts.deinit()
    self.ends.deinit()
    self.levels.deinit()
}

// Whether a run of `self` is right to left.
pub fn text_bidi_runs_t.rtl(self, int run):bool {
    return ((self.levels[run] as int) % 2) == 1
}

// visual_runs for the line `start..end` of `para`, appended to `out`.
fn text_bidi_visual_runs(string text, text_bidi_info_t info, text_bidi_para_t para, ptr<text_bidi_runs_t> out):void {
    var start = para.start
    var end = para.end
    if end <= start { return }
    var levels = text_bidi_line_levels(text, info, para, start, end)
    var run_start = vec<int>.alloc(&ac.heap, 0, 0)
    var run_end = vec<int>.alloc(&ac.heap, 0, 0)
    var run_level = vec<int>.alloc(&ac.heap, 0, 0)
    var at = start
    var level = levels[0] as int
    var min_level = level
    var max_level = level
    var i = start + 1
    for i < end {
        var l = levels[i - start] as int
        if l != level {
            run_start.push(at)
            run_end.push(i)
            run_level.push(level)
            at = i
            level = l
            if level < min_level { min_level = level }
            if level > max_level { max_level = level }
        }
        i += 1
    }
    run_start.push(at)
    run_end.push(end)
    run_level.push(level)
    var count = run_start.len()
    // L2: reverse every sequence of runs at max_level or higher, down to the
    // lowest odd level.
    min_level = min_level | 1
    for max_level >= min_level {
        var seq_start = 0
        for seq_start < count {
            if run_level[seq_start] < max_level {
                seq_start += 1
                continue
            }
            var seq_end = seq_start + 1
            for seq_end < count && run_level[seq_end] >= max_level {
                seq_end += 1
            }
            var a = seq_start
            var b = seq_end - 1
            for a < b {
                var ts = run_start[a]
                var te = run_end[a]
                var tl = run_level[a]
                run_start[a] = run_start[b]
                run_end[a] = run_end[b]
                run_level[a] = run_level[b]
                run_start[b] = ts
                run_end[b] = te
                run_level[b] = tl
                a += 1
                b -= 1
            }
            seq_start = seq_end
        }
        max_level -= 1
    }
    var r = 0
    for r < count {
        out.starts.push(run_start[r])
        out.ends.push(run_end[r])
        out.levels.push(run_level[r] as u8)
        r += 1
    }
    run_start.deinit()
    run_end.deinit()
    run_level.deinit()
    levels.deinit()
}

// The bidi runs of `text` laid out as one line, as line.rs shape_line takes
// them: every paragraph's visual runs in turn, and the direction of the first
// paragraph. `dir_override` forces the paragraph level (TEXT_DIRECTION_*), -1
// takes it from the content. Printable ASCII in an LTR paragraph is one LTR
// run, and so is each paragraph without right-to-left characters or explicit
// formatting in an LTR paragraph.
pub fn text_bidi_line_runs(string text, int dir_override):text_bidi_runs_t {
    var out = text_bidi_runs_t{
        dir: TEXT_DIRECTION_LTR,
        starts: vec<int>.alloc(&ac.heap, 0, 0),
        ends: vec<int>.alloc(&ac.heap, 0, 0),
        levels: vec<u8>.alloc(&ac.heap, 0 as u8, 0),
    }
    var n = text.len()
    if dir_override != TEXT_DIRECTION_RTL {
        // Without R, AL, AN or explicit formatting the paragraphs are LTR and
        // every level 0: one run per paragraph.
        var simple = true
        var i = 0
        for i < n {
            var b = text[i] as int
            if b >= 0x20 && b <= 0x7e {
                i += 1
                continue
            }
            var cp = text_utf8_at(text, i)
            i = cp[1]
            var cls = text_bidi_class(cp[0])
            if cls == BIDI_CLASS_R || cls == BIDI_CLASS_AL || cls == BIDI_CLASS_AN || cls == BIDI_CLASS_LRE || cls == BIDI_CLASS_RLE || cls == BIDI_CLASS_LRO || cls == BIDI_CLASS_RLO || cls == BIDI_CLASS_LRI || cls == BIDI_CLASS_RLI || cls == BIDI_CLASS_FSI {
                simple = false
                break
            }
        }
        if simple {
            var at = 0
            i = 0
            for i < n {
                var b2 = text[i] as int
                if b2 >= 0x20 && b2 <= 0x7e {
                    i += 1
                    continue
                }
                var cp2 = text_utf8_at(text, i)
                i = cp2[1]
                if text_bidi_class(cp2[0]) == BIDI_CLASS_B {
                    out.starts.push(at)
                    out.ends.push(i)
                    out.levels.push(0 as u8)
                    at = i
                }
            }
            if at < n {
                out.starts.push(at)
                out.ends.push(n)
                out.levels.push(0 as u8)
            }
            return out
        }
    }
    // line.rs callers pass Some(Direction::of(text)): a missing direction is
    // that of the first strong character, for every paragraph.
    var dir = dir_override
    if dir < 0 { dir = text_bidi_base_direction(text) }
    var level = 0
    if dir == TEXT_DIRECTION_RTL { level = 1 }
    var info = text_bidi_info_new(text, level)
    if info.paras.len() > 0 {
        if (info.paras[0].level % 2) == 1 { out.dir = TEXT_DIRECTION_RTL }
    } else if dir == TEXT_DIRECTION_RTL {
        out.dir = TEXT_DIRECTION_RTL
    }
    var p = 0
    for p < info.paras.len() {
        text_bidi_visual_runs(text, info, info.paras[p], &out)
        p += 1
    }
    info.free()
    return out
}
