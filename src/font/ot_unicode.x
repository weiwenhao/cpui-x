mod font

// The Unicode properties the OpenType shaper reads, ported from harfrust 0.16.2
// src/unicode/mod.rs (builtin backend) over the packed tables in ot_ucd.x.

// General categories, in harfrust's numbering.
const OT_GC_CC = 0
pub const OT_GC_CF = 1
const OT_GC_CN = 2
const OT_GC_CO = 3
const OT_GC_CS = 4
const OT_GC_LL = 5
const OT_GC_LM = 6
const OT_GC_LO = 7
const OT_GC_LT = 8
const OT_GC_LU = 9
pub const OT_GC_MC = 10
pub const OT_GC_ME = 11
pub const OT_GC_MN = 12
pub const OT_GC_ND = 13
const OT_GC_NL = 14
pub const OT_GC_NO = 15
const OT_GC_PC = 16
const OT_GC_PD = 17
const OT_GC_PE = 18
const OT_GC_PF = 19
const OT_GC_PI = 20
const OT_GC_PO = 21
const OT_GC_PS = 22
const OT_GC_SC = 23
const OT_GC_SK = 24
const OT_GC_SM = 25
const OT_GC_SO = 26
const OT_GC_ZL = 27
const OT_GC_ZP = 28
const OT_GC_ZS = 29

// Script tags: ISO 15924 codes as big endian u32, as harfrust's Script.
pub const OT_SCRIPT_COMMON = 0x5A797979
const OT_SCRIPT_INHERITED = 0x5A696E68
const OT_SCRIPT_UNKNOWN = 0x5A7A7A7A
pub const OT_SCRIPT_ARABIC = 0x41726162
const OT_SCRIPT_HEBREW = 0x48656272
const OT_SCRIPT_SYRIAC = 0x53797263
const OT_SCRIPT_NKO = 0x4E6B6F6F
const OT_SCRIPT_MONGOLIAN = 0x4D6F6E67
const OT_SCRIPT_PHAGS_PA = 0x50686167
const OT_SCRIPT_MANDAIC = 0x4D616E64
const OT_SCRIPT_MANICHAEAN = 0x4D616E69
const OT_SCRIPT_PSALTER_PAHLAVI = 0x50686C70
const OT_SCRIPT_ADLAM = 0x41646C6D
const OT_SCRIPT_HANIFI_ROHINGYA = 0x526F6867
const OT_SCRIPT_SOGDIAN = 0x536F6764
const OT_SCRIPT_CHORASMIAN = 0x43687273
const OT_SCRIPT_OLD_UYGHUR = 0x4F756772
const OT_SCRIPT_THAI = 0x54686169
const OT_SCRIPT_LAO = 0x4C616F6F
const OT_SCRIPT_HANGUL = 0x48616E67
const OT_SCRIPT_BENGALI = 0x42656E67
const OT_SCRIPT_DEVANAGARI = 0x44657661
const OT_SCRIPT_GUJARATI = 0x47756A72
const OT_SCRIPT_GURMUKHI = 0x47757275
const OT_SCRIPT_KANNADA = 0x4B6E6461
const OT_SCRIPT_MALAYALAM = 0x4D6C796D
const OT_SCRIPT_ORIYA = 0x4F727961
const OT_SCRIPT_TAMIL = 0x54616D6C
const OT_SCRIPT_TELUGU = 0x54656C75
const OT_SCRIPT_KHMER = 0x4B686D72
const OT_SCRIPT_MYANMAR = 0x4D796D72
const OT_SCRIPT_SINHALA = 0x53696E68
const OT_SCRIPT_TIBETAN = 0x54696274
pub const OT_SCRIPT_LATIN = 0x4C61746E
pub const OT_SCRIPT_GREEK = 0x4772656B
pub const OT_SCRIPT_CYRILLIC = 0x4379726C
pub const OT_SCRIPT_HAN = 0x48616E69
pub const OT_SCRIPT_HIRAGANA = 0x48697261
pub const OT_SCRIPT_KATAKANA = 0x4B616E61
const OT_SCRIPT_MATH = 0x5A6D7468

// Space fallback kinds (harfrust unicode::space_fallback).
const OT_SPACE_NOT = 0
const OT_SPACE_EM = 1
const OT_SPACE_EM_2 = 2
const OT_SPACE_EM_3 = 3
const OT_SPACE_EM_4 = 4
const OT_SPACE_EM_5 = 5
const OT_SPACE_EM_6 = 6
const OT_SPACE_EM_16 = 16
const OT_SPACE_4_EM_18 = 17
const OT_SPACE = 18
const OT_SPACE_FIGURE = 19
const OT_SPACE_PUNCTUATION = 20
const OT_SPACE_NARROW = 21

// Directions, as harfrust's Direction.
const OT_DIR_INVALID = 0
const OT_DIR_LTR = 4
const OT_DIR_RTL = 5
const OT_DIR_TTB = 6
const OT_DIR_BTT = 7

fn ot_dir_is_horizontal(int d):bool { return d == OT_DIR_LTR || d == OT_DIR_RTL }
fn ot_dir_is_backward(int d):bool { return d == OT_DIR_RTL || d == OT_DIR_BTT }
fn ot_dir_reverse(int d):int {
    if d == OT_DIR_LTR { return OT_DIR_RTL }
    if d == OT_DIR_RTL { return OT_DIR_LTR }
    if d == OT_DIR_TTB { return OT_DIR_BTT }
    if d == OT_DIR_BTT { return OT_DIR_TTB }
    return d
}

pub fn ot_gc(int u):int {
    if u < 128 { return ot_gc_ascii(u) }
    if u < 0 || u >= 1114110 { return OT_GC_CN }
    var a = ot_ucd_u8[u >> 9] as int
    var b = ot_ucd_u16[(a << 5) + ((u >> 4) & 31)] as int
    var c = ot_ucd_u8[2176 + b + ((u >> 1) & 7)] as int
    return ot_ucd_u8[7944 + (c << 1) + (u & 1)] as int
}

fn ot_gc_ascii(int u):int {
    if u <= 31 || u == 127 { return OT_GC_CC }
    if u == 32 { return OT_GC_ZS }
    if u >= 48 && u <= 57 { return OT_GC_ND }
    if u >= 65 && u <= 90 { return OT_GC_LU }
    if u >= 97 && u <= 122 { return OT_GC_LL }
    if u == 40 || u == 91 || u == 123 { return OT_GC_PS }
    if u == 41 || u == 93 || u == 125 { return OT_GC_PE }
    if u == 36 { return OT_GC_SC }
    if u == 43 || u == 60 || u == 61 || u == 62 || u == 124 || u == 126 { return OT_GC_SM }
    if u == 94 || u == 96 { return OT_GC_SK }
    if u == 95 { return OT_GC_PC }
    if u == 45 { return OT_GC_PD }
    return OT_GC_PO
}

pub fn ot_gc_is_mark(int gc):bool { return gc == OT_GC_MC || gc == OT_GC_ME || gc == OT_GC_MN }

fn ot_gc_is_letter(int gc):bool {
    return gc == OT_GC_LL || gc == OT_GC_LM || gc == OT_GC_LO || gc == OT_GC_LT || gc == OT_GC_LU
}

fn ot_ccc(int u):int {
    if u < 0 || u >= 125259 { return 0 }
    var a = ot_ucd_u8[8332 + (u >> 9)] as int
    var b = ot_ucd_u8[8577 + (a << 4) + ((u >> 5) & 15)] as int
    var c = ot_ucd_u8[9308 + (b << 3) + ((u >> 2) & 7)] as int
    return ot_ucd_u8[10432 + (c << 2) + (u & 3)] as int
}

fn ot_mcc(int u):int {
    // SAKOT after tone marks, PADMA after vowel marks, TSA -PHRU before U+0F74.
    if u == 0x1A60 || u == 0x0FC6 { return 254 }
    if u == 0x0F39 { return 127 }
    return ot_mcc_table[ot_ccc(u)] as int
}

fn ot_ucd_b4(int base, int i):int {
    return ((ot_ucd_u8[base + (i >> 1)] as int) >> ((i & 1) << 2)) & 15
}

// The mirrored code point, or 0 when there is none.
fn ot_mirror(int u):int {
    if u < 0 || u >= 121617 { return 0 }
    var a = ot_ucd_b4(10952, u >> 9)
    var b = ot_ucd_u8[11071 + (a << 4) + ((u >> 5) & 15)] as int
    var c = ot_ucd_u8[11272 + (b << 3) + ((u >> 2) & 7)] as int
    var d = ot_ucd_u8[11624 + c + (u & 3)] as int
    var delta = ot_ucd_palette[d] as int
    if delta == 0 { return 0 }
    return u + delta
}

pub fn ot_script(int u):u32 {
    if u < 0 || u > 0x10FFFF { return OT_SCRIPT_UNKNOWN as u32 }
    var index = 2
    if u < 918000 {
        var a = ot_ucd_u8[11824 + (u >> 10)] as int
        var b = ot_ucd_u16[3392 + (a << 4) + ((u >> 6) & 15)] as int
        var c = ot_ucd_u16[4520 + b + ((u >> 3) & 7)] as int
        index = ot_ucd_u8[12721 + c + (u & 7)] as int
    }
    return ot_ucd_sc_map[index]
}

fn ot_ucd_dm(int u):int {
    if u < 0 || u >= 195102 { return 0 }
    var a = ot_ucd_u8[18713 + (u >> 9)] as int
    var b = ot_ucd_u8[19095 + (a << 5) + ((u >> 4) & 31)] as int
    return ot_ucd_u16[7816 + (b << 4) + (u & 15)] as int
}

fn ot_is_ext_pict(int u):bool {
    if u < 0 || u >= 131070 { return false }
    var i = u >> 10
    var a = ((ot_emoji_u8[i >> 1] as int) >> ((i & 1) << 2)) & 15
    var b = ot_emoji_u8[64 + (a << 4) + ((u >> 6) & 15)] as int
    var bit = (b << 6) + (u & 63)
    return (((ot_emoji_u8[224 + (bit >> 3)] as int) >> (bit & 7)) & 1) != 0
}

const OT_HANGUL_S_BASE = 0xAC00
const OT_HANGUL_L_BASE = 0x1100
const OT_HANGUL_V_BASE = 0x1161
const OT_HANGUL_T_BASE = 0x11A7
const OT_HANGUL_L_COUNT = 19
const OT_HANGUL_V_COUNT = 21
const OT_HANGUL_T_COUNT = 28
const OT_HANGUL_N_COUNT = 588
const OT_HANGUL_S_COUNT = 11172

// One step of canonical decomposition: (a, b), b == 0 for a singleton, a == 0 for none.
fn ot_decompose(int ab):(int, int) {
    var si = ab - OT_HANGUL_S_BASE
    if si >= 0 && si < OT_HANGUL_S_COUNT {
        if si % OT_HANGUL_T_COUNT != 0 {
            return (OT_HANGUL_S_BASE + (si / OT_HANGUL_T_COUNT) * OT_HANGUL_T_COUNT, OT_HANGUL_T_BASE + (si % OT_HANGUL_T_COUNT))
        }
        return (OT_HANGUL_L_BASE + (si / OT_HANGUL_N_COUNT), OT_HANGUL_V_BASE + (si % OT_HANGUL_N_COUNT) / OT_HANGUL_T_COUNT)
    }
    var i = ot_ucd_dm(ab)
    if i == 0 { return (0, 0) }
    i -= 1
    if i < 825 { return (ot_ucd_dm1_p0_map[i] as int, 0) }
    if i < 935 { return (0x20000 | (ot_ucd_dm1_p2_map[i - 825] as int), 0) }
    i -= 935
    if i < 638 {
        var v = ot_ucd_dm2_u32_map[i] as int
        return (v >> 21, ((v >> 14) & 0x7F) | 0x300)
    }
    i -= 638
    var w = ot_ucd_dm2_u64_map[i]
    return ((w >> 42) as int, ((w >> 21) & 0x1FFFFF) as int)
}

// The canonical composition of a and b, or 0.
fn ot_compose(int a, int b):int {
    if a >= OT_HANGUL_L_BASE && a < OT_HANGUL_L_BASE + OT_HANGUL_L_COUNT && b >= OT_HANGUL_V_BASE && b < OT_HANGUL_V_BASE + OT_HANGUL_V_COUNT {
        return OT_HANGUL_S_BASE + (a - OT_HANGUL_L_BASE) * OT_HANGUL_N_COUNT + (b - OT_HANGUL_V_BASE) * OT_HANGUL_T_COUNT
    }
    if a >= OT_HANGUL_S_BASE && a <= OT_HANGUL_S_BASE + OT_HANGUL_S_COUNT - OT_HANGUL_T_COUNT && b > OT_HANGUL_T_BASE && b < OT_HANGUL_T_BASE + OT_HANGUL_T_COUNT && (a - OT_HANGUL_S_BASE) % OT_HANGUL_T_COUNT == 0 {
        return a + (b - OT_HANGUL_T_BASE)
    }
    if (a & 0xFFFFF800) == 0 && (b & 0xFFFFFF80) == 0x300 {
        var key = ((a & 0x7FF) << 21) | ((b & 0x7F) << 14)
        var low = 0
        var high = 638
        for low < high {
            var middle = (low + high) / 2
            var v = ot_ucd_dm2_u32_map[middle] as int
            var probe = v & 0xFFFFC000
            if probe < key {
                low = middle + 1
            } else if probe > key {
                high = middle
            } else {
                return v & 0x3FFF
            }
        }
        return 0
    }
    var key64 = ((a as u64) << 42) | ((b as u64) << 21)
    var lo = 0
    var hi = 408
    for lo < hi {
        var middle = (lo + hi) / 2
        var v = ot_ucd_dm2_u64_map[middle]
        var probe = v & 0xFFFFFFFFFFE00000
        if probe < key64 {
            lo = middle + 1
        } else if probe > key64 {
            hi = middle
        } else {
            return (v & 0x1FFFFF) as int
        }
    }
    return 0
}

fn ot_is_default_ignorable(int ch):bool {
    var plane = ch >> 16
    if plane == 0 {
        var page = ch >> 8
        if page == 0x00 { return ch == 0x00AD }
        if page == 0x03 { return ch == 0x034F }
        if page == 0x06 { return ch == 0x061C }
        if page == 0x17 { return ch >= 0x17B4 && ch <= 0x17B5 }
        if page == 0x18 { return ch >= 0x180B && ch <= 0x180F }
        if page == 0x20 { return (ch >= 0x200B && ch <= 0x200F) || (ch >= 0x202A && ch <= 0x202E) || (ch >= 0x2060 && ch <= 0x206F) }
        if page == 0xFE { return (ch >= 0xFE00 && ch <= 0xFE0F) || ch == 0xFEFF }
        if page == 0xFF { return ch >= 0xFFF0 && ch <= 0xFFF8 }
        return false
    }
    if plane == 0x01 { return ch >= 0x1D173 && ch <= 0x1D17A }
    if plane == 0x0E { return ch >= 0xE0000 && ch <= 0xE0FFF }
    return false
}

fn ot_is_variation_selector(int u):bool {
    return (u >= 0xFE00 && u <= 0xFE0F) || (u >= 0xE0100 && u <= 0xE01EF)
}

fn ot_space_fallback(int u):int {
    if u == 0x0020 || u == 0x00A0 { return OT_SPACE }
    if u == 0x2000 || u == 0x2002 { return OT_SPACE_EM_2 }
    if u == 0x2001 || u == 0x2003 || u == 0x3000 { return OT_SPACE_EM }
    if u == 0x2004 { return OT_SPACE_EM_3 }
    if u == 0x2005 { return OT_SPACE_EM_4 }
    if u == 0x2006 { return OT_SPACE_EM_6 }
    if u == 0x2007 { return OT_SPACE_FIGURE }
    if u == 0x2008 { return OT_SPACE_PUNCTUATION }
    if u == 0x2009 { return OT_SPACE_EM_5 }
    if u == 0x200A { return OT_SPACE_EM_16 }
    if u == 0x202F { return OT_SPACE_NARROW }
    if u == 0x205F { return OT_SPACE_4_EM_18 }
    return OT_SPACE_NOT
}

fn ot_tag(int a, int b, int c, int d):u32 {
    return ((a << 24) | (b << 16) | (c << 8) | d) as u32
}

// harfrust Direction::from_script: the horizontal direction a script is written in.
fn ot_script_direction(u32 script):int {
    var s = script as int
    if s == 0x41726162 || s == 0x48656272 || s == 0x53797263 || s == 0x54686161 || s == 0x43707274 || s == 0x4B686172 || s == 0x50686E78 || s == 0x4E6B6F6F || s == 0x4C796469 || s == 0x41767374 || s == 0x41726D69 || s == 0x50686C69 || s == 0x50727469 || s == 0x53617262 || s == 0x4F726B68 || s == 0x53616D72 || s == 0x4D616E64 || s == 0x4D657263 || s == 0x4D65726F || s == 0x4D616E69 || s == 0x4D656E64 || s == 0x4E626174 || s == 0x4E617262 || s == 0x50616C6D || s == 0x50686C70 || s == 0x48617472 || s == 0x41646C6D || s == 0x526F6867 || s == 0x536F676F || s == 0x536F6764 || s == 0x456C796D || s == 0x43687273 || s == 0x59657A69 || s == 0x4F756772 || s == 0x47617261 || s == 0x53696474 {
        return OT_DIR_RTL
    }
    if s == 0x48756E67 || s == 0x4974616C || s == 0x52756E72 || s == 0x54666E67 { return OT_DIR_INVALID }
    return OT_DIR_LTR
}
