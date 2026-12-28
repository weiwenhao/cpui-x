mod core

import allocator as ac
import reflect.{vec_t}
import allocator.types.{vec_header_t}
import libc

// Port of crates/cpui/src/wrap/breaks.rs: UAX #14 line break opportunities
// using Unicode 18 LineBreak.txt class tables and the rules LB1-LB31 with
// CPUI/ICU defaults (strictness Strict, so CJ resolves to NS; AI/SG/XX resolve
// to AL; SA resolves to CM for Mn/Mc and AL otherwise; CM/ZWJ attach via LB9).

pub type text_wrap_range_t = struct {
    int start
    int end
}

pub const TEXT_WRAP_LB_BK = 0
pub const TEXT_WRAP_LB_CR = 1
pub const TEXT_WRAP_LB_LF = 2
pub const TEXT_WRAP_LB_CM = 3
pub const TEXT_WRAP_LB_NL = 4
pub const TEXT_WRAP_LB_SG = 5
pub const TEXT_WRAP_LB_WJ = 6
pub const TEXT_WRAP_LB_ZW = 7
pub const TEXT_WRAP_LB_GL = 8
pub const TEXT_WRAP_LB_SP = 9
pub const TEXT_WRAP_LB_ZWJ = 10
pub const TEXT_WRAP_LB_B2 = 11
pub const TEXT_WRAP_LB_BA = 12
pub const TEXT_WRAP_LB_BB = 13
pub const TEXT_WRAP_LB_HY = 14
pub const TEXT_WRAP_LB_CB = 15
pub const TEXT_WRAP_LB_CL = 16
pub const TEXT_WRAP_LB_CP = 17
pub const TEXT_WRAP_LB_EX = 18
pub const TEXT_WRAP_LB_IN = 19
pub const TEXT_WRAP_LB_NS = 20
pub const TEXT_WRAP_LB_OP = 21
pub const TEXT_WRAP_LB_QU = 22
pub const TEXT_WRAP_LB_IS = 23
pub const TEXT_WRAP_LB_NU = 24
pub const TEXT_WRAP_LB_PO = 25
pub const TEXT_WRAP_LB_PR = 26
pub const TEXT_WRAP_LB_SY = 27
pub const TEXT_WRAP_LB_AI = 28
pub const TEXT_WRAP_LB_AK = 29
pub const TEXT_WRAP_LB_AL = 30
pub const TEXT_WRAP_LB_AP = 31
pub const TEXT_WRAP_LB_AS = 32
pub const TEXT_WRAP_LB_CJ = 33
pub const TEXT_WRAP_LB_EB = 34
pub const TEXT_WRAP_LB_EM = 35
pub const TEXT_WRAP_LB_H2 = 36
pub const TEXT_WRAP_LB_H3 = 37
pub const TEXT_WRAP_LB_HH = 38
pub const TEXT_WRAP_LB_HL = 39
pub const TEXT_WRAP_LB_ID = 40
pub const TEXT_WRAP_LB_JL = 41
pub const TEXT_WRAP_LB_JT = 42
pub const TEXT_WRAP_LB_JV = 43
pub const TEXT_WRAP_LB_RI = 44
pub const TEXT_WRAP_LB_SA = 45
pub const TEXT_WRAP_LB_VF = 46
pub const TEXT_WRAP_LB_VI = 47
pub const TEXT_WRAP_LB_XX = 48

fn text_wrap_lb_al(int c):bool { return c == TEXT_WRAP_LB_AL || c == TEXT_WRAP_LB_HL }

// A significant unit of a paragraph: a character with the marks attached to it (LB9), and what the rules read of it.
type text_wrap_unit_t = struct {
    i32 end
    i32 cp
    u8 cls
    bool zwj
}

fn text_wrap_unit(ptr<text_wrap_unit_t> units, int i):ptr<text_wrap_unit_t> {
    return (units as anyptr as int + i * @sizeof(text_wrap_unit_t)) as anyptr as ptr<text_wrap_unit_t>
}

fn text_wrap_cls(ptr<text_wrap_unit_t> units, int i):int { return text_wrap_unit(units, i).cls as int }
fn text_wrap_cp(ptr<text_wrap_unit_t> units, int i):int { return text_wrap_unit(units, i).cp as int }

fn text_wrap_lb_prev_non_sp(ptr<text_wrap_unit_t> units, int i):int {
    var j = i
    for j >= 0 && text_wrap_cls(units, j) == TEXT_WRAP_LB_SP {
        j -= 1
    }
    return j
}

// LB1 resolution and LB9/LB10 combining attachment. Returns true if a break is
// allowed between significant unit i and i+1 of the `n` there are.
fn text_wrap_lb_break_between(ptr<text_wrap_unit_t> units, int n, int i):bool {
    var a = text_wrap_cls(units, i)
    var b = text_wrap_cls(units, i + 1)
    var cpa = text_wrap_cp(units, i)
    var cpb = text_wrap_cp(units, i + 1)
    // LB4 / LB5 / LB6
    if a == TEXT_WRAP_LB_BK { return true }
    if a == TEXT_WRAP_LB_CR && b == TEXT_WRAP_LB_LF { return false }
    if a == TEXT_WRAP_LB_CR || a == TEXT_WRAP_LB_LF || a == TEXT_WRAP_LB_NL { return true }
    if b == TEXT_WRAP_LB_BK || b == TEXT_WRAP_LB_CR || b == TEXT_WRAP_LB_LF || b == TEXT_WRAP_LB_NL { return false }
    // LB7
    if b == TEXT_WRAP_LB_SP || b == TEXT_WRAP_LB_ZW { return false }
    // LB8
    var j8 = i
    for j8 >= 0 && text_wrap_cls(units, j8) == TEXT_WRAP_LB_SP {
        j8 -= 1
    }
    if j8 >= 0 && text_wrap_cls(units, j8) == TEXT_WRAP_LB_ZW { return true }
    // LB8a
    if text_wrap_unit(units, i).zwj { return false }
    // LB11 / LB12 / LB12a
    if a == TEXT_WRAP_LB_WJ || b == TEXT_WRAP_LB_WJ { return false }
    if a == TEXT_WRAP_LB_GL { return false }
    if b == TEXT_WRAP_LB_GL && a != TEXT_WRAP_LB_SP && a != TEXT_WRAP_LB_HY && a != TEXT_WRAP_LB_HH { return false }
    // LB13
    if b == TEXT_WRAP_LB_CL || b == TEXT_WRAP_LB_CP || b == TEXT_WRAP_LB_EX || b == TEXT_WRAP_LB_SY { return false }
    // LB14
    var j14 = text_wrap_lb_prev_non_sp(units, i)
    if j14 >= 0 && text_wrap_cls(units, j14) == TEXT_WRAP_LB_OP { return false }
    // LB15a
    if j14 >= 0 && text_wrap_cls(units, j14) == TEXT_WRAP_LB_QU && text_edit_is_pi_cp(text_wrap_cp(units, j14)) {
        var k15 = j14 - 1
        if k15 < 0 { return false }
        var c15 = text_wrap_cls(units, k15)
        if c15 == TEXT_WRAP_LB_BK || c15 == TEXT_WRAP_LB_CR || c15 == TEXT_WRAP_LB_LF || c15 == TEXT_WRAP_LB_NL || c15 == TEXT_WRAP_LB_OP || c15 == TEXT_WRAP_LB_QU || c15 == TEXT_WRAP_LB_GL || c15 == TEXT_WRAP_LB_SP || c15 == TEXT_WRAP_LB_ZW { return false }
    }
    // LB15b
    if b == TEXT_WRAP_LB_QU && text_edit_is_pf_cp(cpb) {
        var k15b = i + 2
        if k15b >= n { return false }
        var c15b = text_wrap_cls(units, k15b)
        if c15b == TEXT_WRAP_LB_SP || c15b == TEXT_WRAP_LB_GL || c15b == TEXT_WRAP_LB_WJ || c15b == TEXT_WRAP_LB_CL || c15b == TEXT_WRAP_LB_QU || c15b == TEXT_WRAP_LB_CP || c15b == TEXT_WRAP_LB_EX || c15b == TEXT_WRAP_LB_IS || c15b == TEXT_WRAP_LB_SY || c15b == TEXT_WRAP_LB_BK || c15b == TEXT_WRAP_LB_CR || c15b == TEXT_WRAP_LB_LF || c15b == TEXT_WRAP_LB_NL || c15b == TEXT_WRAP_LB_ZW { return false }
    }
    // LB15c / LB15d
    if a == TEXT_WRAP_LB_SP && b == TEXT_WRAP_LB_IS && i + 2 < n && text_wrap_cls(units, i + 2) == TEXT_WRAP_LB_NU { return true }
    if b == TEXT_WRAP_LB_IS { return false }
    // LB16
    if b == TEXT_WRAP_LB_NS && j14 >= 0 && (text_wrap_cls(units, j14) == TEXT_WRAP_LB_CL || text_wrap_cls(units, j14) == TEXT_WRAP_LB_CP) { return false }
    // LB17
    if b == TEXT_WRAP_LB_B2 && j14 >= 0 && text_wrap_cls(units, j14) == TEXT_WRAP_LB_B2 { return false }
    // LB18
    if a == TEXT_WRAP_LB_SP { return true }
    // LB19
    if b == TEXT_WRAP_LB_QU && !text_edit_is_pi_cp(cpb) { return false }
    if a == TEXT_WRAP_LB_QU && !text_edit_is_pf_cp(cpa) { return false }
    // LB19a East Asian unresolved quotes
    if b == TEXT_WRAP_LB_QU && !text_edit_is_east_asian_cp(cpa) { return false }
    if b == TEXT_WRAP_LB_QU && (i + 2 >= n || !text_edit_is_east_asian_cp(text_wrap_cp(units, i + 2))) { return false }
    if a == TEXT_WRAP_LB_QU && !text_edit_is_east_asian_cp(cpb) { return false }
    if a == TEXT_WRAP_LB_QU && (i == 0 || !text_edit_is_east_asian_cp(text_wrap_cp(units, i - 1))) { return false }
    // LB20
    if a == TEXT_WRAP_LB_CB || b == TEXT_WRAP_LB_CB { return true }
    // LB20a
    if (a == TEXT_WRAP_LB_HY || a == TEXT_WRAP_LB_HH) && (b == TEXT_WRAP_LB_AL || b == TEXT_WRAP_LB_HL) {
        if i == 0 { return false }
        var p20 = text_wrap_cls(units, i - 1)
        if p20 == TEXT_WRAP_LB_BK || p20 == TEXT_WRAP_LB_CR || p20 == TEXT_WRAP_LB_LF || p20 == TEXT_WRAP_LB_NL || p20 == TEXT_WRAP_LB_SP || p20 == TEXT_WRAP_LB_ZW || p20 == TEXT_WRAP_LB_CB || p20 == TEXT_WRAP_LB_GL { return false }
    }
    // LB21 / LB21a / LB21b
    if b == TEXT_WRAP_LB_BA || b == TEXT_WRAP_LB_HH || b == TEXT_WRAP_LB_HY || b == TEXT_WRAP_LB_NS { return false }
    if a == TEXT_WRAP_LB_BB { return false }
    if (a == TEXT_WRAP_LB_HY || a == TEXT_WRAP_LB_HH) && i >= 1 && text_wrap_cls(units, i - 1) == TEXT_WRAP_LB_HL && b != TEXT_WRAP_LB_HL { return false }
    if a == TEXT_WRAP_LB_SY && b == TEXT_WRAP_LB_HL { return false }
    // LB22
    if b == TEXT_WRAP_LB_IN { return false }
    // LB23 / LB23a / LB24
    if (text_wrap_lb_al(a) && b == TEXT_WRAP_LB_NU) || (a == TEXT_WRAP_LB_NU && text_wrap_lb_al(b)) { return false }
    if a == TEXT_WRAP_LB_PR && (b == TEXT_WRAP_LB_ID || b == TEXT_WRAP_LB_EB || b == TEXT_WRAP_LB_EM) { return false }
    if (a == TEXT_WRAP_LB_ID || a == TEXT_WRAP_LB_EB || a == TEXT_WRAP_LB_EM) && b == TEXT_WRAP_LB_PO { return false }
    if ((a == TEXT_WRAP_LB_PR || a == TEXT_WRAP_LB_PO) && text_wrap_lb_al(b)) || (text_wrap_lb_al(a) && (b == TEXT_WRAP_LB_PR || b == TEXT_WRAP_LB_PO)) { return false }
    // LB25 numeric context
    if b == TEXT_WRAP_LB_PO || b == TEXT_WRAP_LB_PR {
        if a == TEXT_WRAP_LB_CL || a == TEXT_WRAP_LB_CP {
            var j25 = i - 1
            for j25 >= 0 && (text_wrap_cls(units, j25) == TEXT_WRAP_LB_SY || text_wrap_cls(units, j25) == TEXT_WRAP_LB_IS) {
                j25 -= 1
            }
            if j25 >= 0 && text_wrap_cls(units, j25) == TEXT_WRAP_LB_NU { return false }
        }
        var j25b = i
        for j25b >= 0 && (text_wrap_cls(units, j25b) == TEXT_WRAP_LB_SY || text_wrap_cls(units, j25b) == TEXT_WRAP_LB_IS) {
            j25b -= 1
        }
        if j25b >= 0 && text_wrap_cls(units, j25b) == TEXT_WRAP_LB_NU { return false }
    }
    if a == TEXT_WRAP_LB_PO || a == TEXT_WRAP_LB_PR {
        if b == TEXT_WRAP_LB_NU { return false }
        if b == TEXT_WRAP_LB_OP {
            if i + 2 < n && text_wrap_cls(units, i + 2) == TEXT_WRAP_LB_NU { return false }
            if i + 3 < n && text_wrap_cls(units, i + 2) == TEXT_WRAP_LB_IS && text_wrap_cls(units, i + 3) == TEXT_WRAP_LB_NU { return false }
        }
    }
    if (a == TEXT_WRAP_LB_HY || a == TEXT_WRAP_LB_IS) && b == TEXT_WRAP_LB_NU { return false }
    if b == TEXT_WRAP_LB_NU {
        var j25c = i
        for j25c >= 0 && (text_wrap_cls(units, j25c) == TEXT_WRAP_LB_SY || text_wrap_cls(units, j25c) == TEXT_WRAP_LB_IS) {
            j25c -= 1
        }
        if j25c >= 0 && text_wrap_cls(units, j25c) == TEXT_WRAP_LB_NU { return false }
    }
    // LB26 / LB27 Hangul
    if a == TEXT_WRAP_LB_JL && (b == TEXT_WRAP_LB_JL || b == TEXT_WRAP_LB_JV || b == TEXT_WRAP_LB_H2 || b == TEXT_WRAP_LB_H3) { return false }
    if (a == TEXT_WRAP_LB_JV || a == TEXT_WRAP_LB_H2) && (b == TEXT_WRAP_LB_JV || b == TEXT_WRAP_LB_JT) { return false }
    if (a == TEXT_WRAP_LB_JT || a == TEXT_WRAP_LB_H3) && b == TEXT_WRAP_LB_JT { return false }
    if (a == TEXT_WRAP_LB_JL || a == TEXT_WRAP_LB_JV || a == TEXT_WRAP_LB_JT || a == TEXT_WRAP_LB_H2 || a == TEXT_WRAP_LB_H3) && b == TEXT_WRAP_LB_PO { return false }
    if a == TEXT_WRAP_LB_PR && (b == TEXT_WRAP_LB_JL || b == TEXT_WRAP_LB_JV || b == TEXT_WRAP_LB_JT || b == TEXT_WRAP_LB_H2 || b == TEXT_WRAP_LB_H3) { return false }
    // LB28 / LB28a
    if text_wrap_lb_al(a) && text_wrap_lb_al(b) { return false }
    if a == TEXT_WRAP_LB_AP && (b == TEXT_WRAP_LB_AK || b == TEXT_WRAP_LB_AS || cpb == 0x25CC) { return false }
    if (a == TEXT_WRAP_LB_AK || a == TEXT_WRAP_LB_AS || cpa == 0x25CC) && (b == TEXT_WRAP_LB_VF || b == TEXT_WRAP_LB_VI) { return false }
    if a == TEXT_WRAP_LB_VI && i >= 1 && (text_wrap_cls(units, i - 1) == TEXT_WRAP_LB_AK || text_wrap_cls(units, i - 1) == TEXT_WRAP_LB_AS || text_wrap_cp(units, i - 1) == 0x25CC) && (b == TEXT_WRAP_LB_AK || cpb == 0x25CC) { return false }
    if (a == TEXT_WRAP_LB_AK || a == TEXT_WRAP_LB_AS || cpa == 0x25CC) && (b == TEXT_WRAP_LB_AK || b == TEXT_WRAP_LB_AS || cpb == 0x25CC) && i + 2 < n && text_wrap_cls(units, i + 2) == TEXT_WRAP_LB_VF { return false }
    // LB29 / LB30
    if a == TEXT_WRAP_LB_IS && text_wrap_lb_al(b) { return false }
    if (text_wrap_lb_al(a) || a == TEXT_WRAP_LB_NU) && b == TEXT_WRAP_LB_OP && !text_edit_is_east_asian_cp(cpb) { return false }
    if a == TEXT_WRAP_LB_CP && !text_edit_is_east_asian_cp(cpa) && (text_wrap_lb_al(b) || b == TEXT_WRAP_LB_NU) { return false }
    // LB30a
    if a == TEXT_WRAP_LB_RI && b == TEXT_WRAP_LB_RI {
        var cnt = 0
        var j30 = i
        for j30 >= 0 && text_wrap_cls(units, j30) == TEXT_WRAP_LB_RI {
            cnt += 1
            j30 -= 1
        }
        if (cnt % 2) == 1 { return false }
    }
    // LB30b
    if (a == TEXT_WRAP_LB_EB || text_edit_is_extended_pictographic_cp(cpa)) && b == TEXT_WRAP_LB_EM { return false }
    return true
}

// ICU's line breaker reads most pairs of classes from a table. The rules above decide a pair
// from its two classes alone unless one of them looks further: a space or quote before, the
// numbers of LB25, hyphens after a letter, the scripts of LB28a, regional indicators, emoji
// modifiers, and the East Asian width LB30 asks of an opening or closing parenthesis. `pairs`
// holds the rules' own answer for every other pair (1 break, 2 none), 0 for those; `ascii` the
// class of each ASCII character.
//
// Spaces look back to what is before them. After most classes that changes nothing: they have a row of their own,
// and the last column of a class's row tells whether it is one of those.
type text_wrap_tables_t = struct {
    bool ready
    vec<u8> pairs
    vec<u8> ascii
}

text_wrap_tables_t g_text_wrap_tables = text_wrap_tables_t{}

const TEXT_WRAP_LB_CLASSES = 49
const TEXT_WRAP_LB_ROW_SPACE = 49
const TEXT_WRAP_LB_COLUMNS = 50

fn text_wrap_lb_pair_a(int a):bool {
    return a != TEXT_WRAP_LB_SP && a != TEXT_WRAP_LB_QU && a != TEXT_WRAP_LB_HY && a != TEXT_WRAP_LB_HH && a != TEXT_WRAP_LB_PO && a != TEXT_WRAP_LB_PR && a != TEXT_WRAP_LB_CP && a != TEXT_WRAP_LB_RI && a != TEXT_WRAP_LB_AP && a != TEXT_WRAP_LB_AK && a != TEXT_WRAP_LB_AS && a != TEXT_WRAP_LB_VI
}

fn text_wrap_lb_pair_b(int b):bool {
    return b != TEXT_WRAP_LB_QU && b != TEXT_WRAP_LB_PO && b != TEXT_WRAP_LB_PR && b != TEXT_WRAP_LB_NU && b != TEXT_WRAP_LB_OP && b != TEXT_WRAP_LB_EM && b != TEXT_WRAP_LB_VF && b != TEXT_WRAP_LB_VI && b != TEXT_WRAP_LB_AK && b != TEXT_WRAP_LB_AS
}

// Whether a and b decide by themselves: also a digit after a letter or a digit, which LB23 and LB25 keep together.
fn text_wrap_lb_pair_known(int a, int b):bool {
    if b == TEXT_WRAP_LB_NU && (a == TEXT_WRAP_LB_NU || text_wrap_lb_al(a)) { return true }
    return text_wrap_lb_pair_a(a) && text_wrap_lb_pair_b(b)
}

// Whether a space after `a` is like one at the start of the paragraph.
fn text_wrap_lb_plain(int a):bool {
    return a != TEXT_WRAP_LB_SP && a != TEXT_WRAP_LB_ZW && a != TEXT_WRAP_LB_OP && a != TEXT_WRAP_LB_QU && a != TEXT_WRAP_LB_CL && a != TEXT_WRAP_LB_CP && a != TEXT_WRAP_LB_B2
}

fn text_wrap_tables():ptr<text_wrap_tables_t> {
    var t = &g_text_wrap_tables
    if t.ready { return t }
    t.pairs = vec<u8>.alloc(&ac.heap, 0 as u8, (TEXT_WRAP_LB_CLASSES + 1) * TEXT_WRAP_LB_COLUMNS)
    [text_wrap_unit_t; 2] pair = [text_wrap_unit_t{cp: 0x4E00}, text_wrap_unit_t{cp: 0x4E00}]
    var units = &pair[0] as anyptr as ptr<text_wrap_unit_t>
    var a = 0
    for a <= TEXT_WRAP_LB_ROW_SPACE {
        var cls = a
        if a == TEXT_WRAP_LB_ROW_SPACE { cls = TEXT_WRAP_LB_SP }
        var b = 0
        for b < TEXT_WRAP_LB_CLASSES {
            var known = false
            if a == TEXT_WRAP_LB_ROW_SPACE {
                // LB15b and LB15d look at what follows.
                known = b != TEXT_WRAP_LB_QU && b != TEXT_WRAP_LB_IS
            } else {
                known = text_wrap_lb_pair_known(a, b)
            }
            if known {
                pair[0].cls = cls as u8
                pair[1].cls = b as u8
                var v = 2 as u8
                if text_wrap_lb_break_between(units, 2, 0) { v = 1 as u8 }
                t.pairs[a * TEXT_WRAP_LB_COLUMNS + b] = v
            }
            b += 1
        }
        if a < TEXT_WRAP_LB_CLASSES && text_wrap_lb_plain(a) { t.pairs[a * TEXT_WRAP_LB_COLUMNS + TEXT_WRAP_LB_CLASSES] = 1 as u8 }
        a += 1
    }
    t.ascii = vec<u8>.alloc(&ac.heap, 0 as u8, 128)
    var c = 0
    for c < 128 {
        t.ascii[c] = text_edit_lb_class(c) as u8
        c += 1
    }
    t.ready = true
    return t
}

// What line breaking found in a paragraph, kept: a paragraph that comes again is not broken again, and one that was
// edited only from a few characters before the edit on. Line breaking runs on the thread that lays out and edits
// text only.
type text_wrap_memo_t = struct {
    bool ready
    // When it was asked for last.
    u64 used
    // The paragraph.
    vec<u8> text
    // Byte offsets where a line may break, ascending, including start and end.
    vec<int> breaks
    vec<text_wrap_unit_t> units
    // The widths of the first of the units between two breaks, as the measure `key` gives them (text_wrap_measure_t.key).
    u64 key
    vec<text_wrap_unit_width_t> widths
    // The lines the paragraph was broken into last, for a line of `width`: in an edited paragraph those before the edit.
    f32 width
    vec<text_wrap_row_t> rows
}

// A line of a paragraph: the byte it starts at and the unit, or -1 when it starts within one.
type text_wrap_row_t = struct {
    i32 start
    i32 unit
}

// The place of the empty paragraph.
const TEXT_WRAP_MEMO_EMPTY = 17
// Longer paragraphs all go to the first place.
const TEXT_WRAP_MEMO_SMALL = 65536
// Up to this many bytes a paragraph goes to one of the last twelve places, and to one of four when it is longer: a
// screen has more of the short ones, and they take little memory.
const TEXT_WRAP_MEMO_SHORT = 1024

type text_wrap_memos_t = struct {
    [text_wrap_memo_t; 18] all
    u64 clock
}

// Made for the first paragraph: as zeros they would be 5.6 KB of every program.
ptr<text_wrap_memos_t> g_text_wrap_memos = null

fn text_wrap_memos():ptr<text_wrap_memos_t> {
    if g_text_wrap_memos == null { g_text_wrap_memos = libc.calloc(1, @sizeof(text_wrap_memos_t) as u64) as ptr<text_wrap_memos_t> }
    return g_text_wrap_memos
}

// How many bytes at `a` and at `b` are the same, of `n`.
fn text_wrap_same_bytes(anyptr a, anyptr b, int n):int {
    var i = 0
    for i + 8 <= n {
        if *((a as int + i) as anyptr as ptr<u64>) != *((b as int + i) as anyptr as ptr<u64>) { break }
        i += 8
    }
    for i < n {
        if *((a as int + i) as anyptr as ptr<u8>) != *((b as int + i) as anyptr as ptr<u8>) { break }
        i += 1
    }
    return i
}

// The first `n` elements stay.
fn text_wrap_keep<T>(ptr<vec<T>> values, int n):void {
    var header = values as anyptr as ptr<vec_header_t>
    if header.length > n { header.length = n }
}

// The lines stay that the first `units` units decide on, up to one that starts with a unit: a line starts where the
// unit there is too wide for the line before it.
fn text_wrap_rows_keep(ptr<vec<text_wrap_row_t>> rows, int units):void {
    var n = rows.len()
    for n > 0 {
        var unit = (*rows)[n - 1].unit as int
        if unit >= 0 && unit < units { break }
        n -= 1
    }
    text_wrap_keep(rows, n)
}

// `len` bytes at `data` become the values: a vec of the heap.
fn text_wrap_set_bytes(ptr<vec<u8>> values, anyptr data, int len):void {
    var h = values as anyptr as ptr<vec_header_t>
    if len > h.capacity {
        var capacity = len + len / 2
        h.data = libc.realloc(h.data, capacity as u64)
        h.capacity = capacity
    }
    libc.memcpy(h.data, data, len as u64)
    h.length = len
}

fn text_wrap_memo_start(ptr<text_wrap_memo_t> memo):void {
    if memo.ready { return }
    memo.text = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    memo.breaks = vec<int>.alloc(&ac.heap, 0, 0)
    memo.units = vec<text_wrap_unit_t>.alloc(&ac.heap, text_wrap_unit_t{}, 0)
    memo.widths = vec<text_wrap_unit_width_t>.alloc(&ac.heap, text_wrap_unit_width_t{}, 0)
    memo.rows = vec<text_wrap_row_t>.alloc(&ac.heap, text_wrap_row_t{}, 0)
    memo.ready = true
}

// Forgets all paragraphs and widths.
pub fn text_wrap_forget():void {
    text_wrap_known_forget()
    var memos = text_wrap_memos()
    var i = 0
    for i <= TEXT_WRAP_MEMO_EMPTY {
        var memo = &memos.all[i]
        text_wrap_memo_start(memo)
        text_wrap_keep(&memo.text, 0)
        text_wrap_keep(&memo.breaks, 0)
        text_wrap_keep(&memo.rows, 0)
        i += 1
    }
}

// The breaks of `paragraph`, and the widths of its units measured with `key` so far (0: none are kept). It holds until
// the next call.
fn text_wrap_memo(string paragraph, u64 key):ptr<text_wrap_memo_t> {
    var memos = text_wrap_memos()
    var len = paragraph.len()
    var data = paragraph.ref()
    var place = 0
    var same = 0
    if len == 0 {
        place = TEXT_WRAP_MEMO_EMPTY
        text_wrap_memo_start(&memos.all[place])
    } else if len > TEXT_WRAP_MEMO_SMALL {
        var big = &memos.all[0]
        text_wrap_memo_start(big)
        same = big.text.len()
        if len < same { same = len }
        if same > 0 { same = text_wrap_same_bytes(&big.text[0] as anyptr, data, same) }
    } else {
        // the paragraph that begins like it the longest, when it is half of either; else the one not asked for the longest
        var i = 1
        var end = 5
        if len <= TEXT_WRAP_MEMO_SHORT {
            i = 5
            end = TEXT_WRAP_MEMO_EMPTY
        }
        var oldest = i
        for i < end {
            var m = &memos.all[i]
            text_wrap_memo_start(m)
            if m.used < memos.all[oldest].used { oldest = i }
            var n = m.text.len()
            if len < n { n = len }
            if n > same && m.key == key {
                var s = text_wrap_same_bytes(&m.text[0] as anyptr, data, n)
                if s > same && s * 2 >= n {
                    same = s
                    place = i
                }
            }
            i += 1
        }
        if place == 0 { place = oldest }
    }
    var memo = &memos.all[place]
    memos.clock += 1
    memo.used = memos.clock
    if memo.key != key {
        memo.key = key
        text_wrap_keep(&memo.widths, 0)
        text_wrap_keep(&memo.rows, 0)
    }
    if same == len && memo.text.len() == len && memo.breaks.len() > 0 { return memo }
    // The units the bytes that are the same decide on: a unit is known once the one after it is too, since marks
    // attach to it. No character reads farther than four bytes.
    var kept = 0
    if memo.text.len() > 0 {
        var lo = 0
        var hi = memo.units.len()
        for lo < hi {
            var mid = lo + (hi - lo) / 2
            if (memo.units[mid].end as int) + 4 <= same { lo = mid + 1 } else { hi = mid }
        }
        kept = lo - 1
    }
    // A decision reads up to three units ahead.
    var decided = kept - 3
    var at = 0
    if decided > 0 {
        at = memo.units[kept - 1].end as int
        var last = memo.units[decided - 1].end as int
        var b = memo.breaks.len()
        for b > 1 && memo.breaks[b - 1] > last {
            b -= 1
        }
        text_wrap_keep(&memo.breaks, b)
    } else {
        kept = 0
        decided = 0
        text_wrap_keep(&memo.breaks, 0)
        memo.breaks.push(0)
    }
    text_wrap_keep(&memo.units, kept)
    text_wrap_keep(&memo.widths, memo.breaks.len() - 1)
    text_wrap_rows_keep(&memo.rows, memo.breaks.len() - 1)
    text_wrap_keep(&memo.text, 0)
    if len > 0 {
        text_wrap_find_units(memo, paragraph, at)
        text_wrap_find_breaks(memo, len, decided, true)
        text_wrap_set_bytes(&memo.text, data, len)
    }
    return memo
}

// The significant units of the paragraph from byte `from` on.
fn text_wrap_find_units(ptr<text_wrap_memo_t> memo, string paragraph, int from):void {
    var units = &memo.units as anyptr as ptr<vec_header_t>
    var n = units.length
    var len = paragraph.len()
    var data = paragraph.ref()
    var ascii = &text_wrap_tables().ascii[0] as anyptr
    // The range of the last class looked up: runs of one script share it.
    var range_lo = 1
    var range_hi = 0
    var range_cls = 0
    var at = from
    for at < len {
        if n == units.capacity {
            units.length = n
            memo.units.grow()
        }
        var unit = (units.data as int + n * @sizeof(text_wrap_unit_t)) as anyptr as ptr<text_wrap_unit_t>
        var b = text_wrap_byte(data, at)
        if b < 128 {
            var own = text_wrap_byte(ascii, b)
            if own != TEXT_WRAP_LB_CM {
                at += 1
                *unit = text_wrap_unit_t{end: at as i32, cp: b as i32, cls: own as u8}
                n += 1
                continue
            }
        } else if b >= 0xe4 && b <= 0xe9 && at + 2 < len {
            var han = text_wrap_cp3(data, at)
            if han >= 0x4e00 {
                at += 3
                *unit = text_wrap_unit_t{end: at as i32, cp: han as i32, cls: TEXT_WRAP_LB_ID as u8}
                n += 1
                continue
            }
        }
        var info = text_edit_decode_at(paragraph, at)
        if info.len <= 0 { break }
        var cp = info.cp
        var raw = 0
        if cp >= 0 && cp < 128 {
            raw = text_wrap_byte(ascii, cp)
        } else if cp >= range_lo && cp <= range_hi {
            raw = range_cls
        } else {
            var (found, lo, hi) = text_edit_lb_class_range(cp)
            raw = found
            range_lo = lo
            range_hi = hi
            range_cls = found
        }
        at += info.len
        var c = raw
        if c == TEXT_WRAP_LB_AI || c == TEXT_WRAP_LB_SG || c == TEXT_WRAP_LB_XX {
            c = TEXT_WRAP_LB_AL
        } else if c == TEXT_WRAP_LB_SA {
            if text_edit_is_lb_mark_cp(cp) { c = TEXT_WRAP_LB_CM } else { c = TEXT_WRAP_LB_AL }
        } else if c == TEXT_WRAP_LB_CJ {
            c = TEXT_WRAP_LB_NS
        }
        if c == TEXT_WRAP_LB_CM || c == TEXT_WRAP_LB_ZWJ {
            if n > 0 {
                var before = (unit as anyptr as int - @sizeof(text_wrap_unit_t)) as anyptr as ptr<text_wrap_unit_t>
                var prevc = before.cls as int
                if !(prevc == TEXT_WRAP_LB_BK || prevc == TEXT_WRAP_LB_CR || prevc == TEXT_WRAP_LB_LF || prevc == TEXT_WRAP_LB_NL || prevc == TEXT_WRAP_LB_SP || prevc == TEXT_WRAP_LB_ZW) {
                    before.end = at as i32
                    before.zwj = raw == TEXT_WRAP_LB_ZWJ
                    continue
                }
            }
            c = TEXT_WRAP_LB_AL
        }
        *unit = text_wrap_unit_t{end: at as i32, cp: cp as i32, cls: c as u8, zwj: raw == TEXT_WRAP_LB_ZWJ}
        n += 1
    }
    units.length = n
}

// The breaks after unit `from` and the ones behind it, and the end of the paragraph, which always breaks.
// Without `use_pairs` the rules alone decide.
fn text_wrap_find_breaks(ptr<text_wrap_memo_t> memo, int len, int from, bool use_pairs):void {
    var out = memo.breaks
    var n = memo.units.len()
    if n > 0 {
        var units = &memo.units[0]
        var pairs = &text_wrap_tables().pairs[0] as anyptr
        // Whether the last unit that is no space is a plain one, or there is none.
        var before = text_wrap_lb_prev_non_sp(units, from)
        var plain = before < 0 || text_wrap_lb_plain(text_wrap_cls(units, before))
        var i = from
        var a = text_wrap_cls(units, i)
        for i < n - 1 {
            var row = a
            if a == TEXT_WRAP_LB_SP {
                if plain { row = TEXT_WRAP_LB_ROW_SPACE }
            } else {
                plain = text_wrap_byte(pairs, a * TEXT_WRAP_LB_COLUMNS + TEXT_WRAP_LB_CLASSES) != 0
            }
            var unit = text_wrap_unit(units, i)
            var b = text_wrap_cls(units, i + 1)
            var known = 0
            if use_pairs && !unit.zwj { known = text_wrap_byte(pairs, row * TEXT_WRAP_LB_COLUMNS + b) }
            if known == 1 || (known == 0 && text_wrap_lb_break_between(units, n, i)) { out.push(unit.end as int) }
            a = b
            i += 1
        }
    }
    if out[out.len() - 1] != len { out.push(len) }
    memo.breaks = out
}

// Byte offsets where a line may break, ascending, including start and end.
pub fn text_wrap_breaks(string paragraph):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var memo = text_wrap_memo(paragraph, 0)
    var i = 0
    for i < memo.breaks.len() {
        out.push(memo.breaks[i])
        i += 1
    }
    return out
}

// The breaks found by the rules alone, without the table of pairs: what the table must agree with.
pub fn text_wrap_breaks_by_rules(string paragraph):vec<int> {
    var memo = text_wrap_memo_t{}
    text_wrap_memo_start(&memo)
    memo.breaks.push(0)
    if paragraph.len() > 0 {
        text_wrap_find_units(&memo, paragraph, 0)
        text_wrap_find_breaks(&memo, paragraph.len(), 0, false)
    }
    return memo.breaks
}

// Byte ranges of the unbreakable units of `paragraph`, offset by base.
pub fn text_wrap_break_ranges(string paragraph, int base):vec<text_wrap_range_t> {
    var memo = text_wrap_memo(paragraph, 0)
    var out = vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{}, 0)
    var i = 1
    for i < memo.breaks.len() {
        out.push(text_wrap_range_t{start: base + memo.breaks[i - 1], end: base + memo.breaks[i]})
        i += 1
    }
    return out
}

// Vecs of units lent to the wrapping that is running, kept for the next: wrapping in a settled
// frame allocates nothing. A wrap inside another's measure takes a vec of its own.
type text_wrap_units_pool_t = struct {
    bool ready
    vec<vec<text_wrap_range_t>> free
}

text_wrap_units_pool_t g_text_wrap_units = text_wrap_units_pool_t{}

// The default of the pool's vec: an empty header, never used as a vec.
fn text_wrap_units_none():vec<text_wrap_range_t> {
    var header = vec_t{}
    return *(&header as anyptr as ptr<vec<text_wrap_range_t>>)
}

pub fn text_wrap_units_take():vec<text_wrap_range_t> {
    var pool = &g_text_wrap_units
    if !pool.ready {
        pool.free = vec<vec<text_wrap_range_t>>.alloc(&ac.heap, text_wrap_units_none(), 0)
        pool.ready = true
    }
    if pool.free.len() > 0 {
        var last = pool.free[pool.free.len() - 1]
        var header = &pool.free as anyptr as ptr<vec_t>
        header.length -= 1
        frame_vec_clear(&last)
        return last
    }
    return vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{}, 0)
}

pub fn text_wrap_units_give(vec<text_wrap_range_t> units):void {
    var pool = &g_text_wrap_units
    if !pool.ready {
        pool.free = vec<vec<text_wrap_range_t>>.alloc(&ac.heap, text_wrap_units_none(), 0)
        pool.ready = true
    }
    pool.free.push(units)
}

pub fn text_wrap_units(string text, int base):vec<text_wrap_range_t> {
    return text_wrap_break_ranges(text, base)
}
