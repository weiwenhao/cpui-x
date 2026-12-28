mod font

import allocator as ac

// Fonts whose outlines are unreadable without their instructions: read-fonts 0.47's
// tables/glyf/hint_reliant.rs (FreeType's "tricky" fonts), matched by family name or by the
// checksums of their control value table and programs.

pub fn tth_is_hint_reliant(font_sfnt_t f):bool {
    if !f.ok || f.glyf_off <= 0 { return false }
    if f.layout != null && f.layout.reliant != 0 { return f.layout.reliant == 2 }
    var reliant = tth_hint_reliant_name(f) || tth_hint_reliant_id(f)
    if f.layout != null {
        f.layout.reliant = 1
        if reliant { f.layout.reliant = 2 }
    }
    return reliant
}

fn tth_hint_reliant_name(font_sfnt_t f):bool {
    if f.name_off <= 0 || f.name_len < 6 { return false }
    var wws = false
    if f.os2_off > 0 && f.os2_len >= 64 {
        var sel = font_sfnt_u16(f.data, f.len, f.os2_off + 62)
        wws = sel >= 0 && (sel & 0x100) != 0
    }
    var name = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var found = false
    if !wws { found = tth_ascii_name(f, 21, &name) }
    if !found { found = tth_ascii_name(f, 16, &name) }
    if !found { found = tth_ascii_name(f, 1, &name) }
    var matched = found && tth_hint_reliant_name_list(name)
    name.deinit()
    return matched
}

// AsciiName::read and bytes: the record Windows English, else Apple English or Roman, else
// Unicode, as ASCII with '?' for anything else, up to its first NUL.
fn tth_ascii_name(font_sfnt_t f, int id, ptr<vec<u8>> out):bool {
    var count = font_sfnt_u16(f.data, f.len, f.name_off + 2)
    var storage = font_sfnt_u16(f.data, f.len, f.name_off + 4)
    if count <= 0 || storage < 0 { return false }
    var apple_english = -1
    var apple_roman = -1
    var windows = -1
    var unicode = -1
    var windows_is_english = false
    var i = 0
    for i < count {
        var rec = f.name_off + 6 + 12 * i
        if rec + 12 > f.name_off + f.name_len { break }
        var platform = font_sfnt_u16(f.data, f.len, rec)
        var encoding = font_sfnt_u16(f.data, f.len, rec + 2)
        var language = font_sfnt_u16(f.data, f.len, rec + 4)
        var nid = font_sfnt_u16(f.data, f.len, rec + 6)
        var n = font_sfnt_u16(f.data, f.len, rec + 8)
        if nid == id && n > 0 {
            if platform == 0 || platform == 2 {
                unicode = rec
            } else if platform == 1 && language == 0 {
                apple_english = rec
            } else if platform == 1 && encoding == 0 {
                apple_roman = rec
            } else if platform == 3 {
                var english = (language & 0x3ff) == 0x009
                if (windows < 0 || english) && (encoding == 0 || encoding == 1 || encoding == 10) {
                    windows = rec
                    windows_is_english = english
                }
            }
        }
        i += 1
    }
    var apple = apple_english
    if apple < 0 { apple = apple_roman }
    var record = -1
    var utf16 = true
    if windows >= 0 && (apple < 0 || windows_is_english) {
        record = windows
    } else if apple >= 0 {
        record = apple
        utf16 = false
    } else if unicode >= 0 {
        record = unicode
    } else {
        return false
    }
    var n = font_sfnt_u16(f.data, f.len, record + 8)
    var offset = font_sfnt_u16(f.data, f.len, record + 10)
    var start = f.name_off + storage + offset
    if start < f.name_off || start + n > f.name_off + f.name_len || start + n > f.len { return false }
    var step = 1
    if utf16 { step = 2 }
    var at = start
    for at + step <= start + n {
        var code = font_sfnt_u8(f.data, f.len, at)
        if utf16 { code = (code << 8) | font_sfnt_u8(f.data, f.len, at + 1) }
        if code == 0 { break }
        if code >= 32 && code <= 127 {
            (*out).push(code as u8)
        } else {
            (*out).push(63 as u8)
        }
        at += step
    }
    return true
}

// matches_hint_reliant_name_list: any listed name within the family, past a subset tag such
// as "ABCDEF+".
fn tth_hint_reliant_name_list(vec<u8> name):bool {
    var skip = 0
    if name.len() >= 8 && (name[6] as int) == 43 {
        var tagged = true
        var i = 0
        for i < 6 {
            var c = name[i] as int
            if c < 65 || c > 90 { tagged = false }
            i += 1
        }
        if tagged { skip = 7 }
    }
    return tth_name_has(name, skip, 'cpop') || tth_name_has(name, skip, 'DFGirl-W6-WIN-BF') || tth_name_has(name, skip, 'DFGothic-EB') || tth_name_has(name, skip, 'DFGyoSho-Lt') || tth_name_has(name, skip, 'DFHei') || tth_name_has(name, skip, 'DFHSGothic-W5') || tth_name_has(name, skip, 'DFHSMincho-W3') || tth_name_has(name, skip, 'DFHSMincho-W7') || tth_name_has(name, skip, 'DFKaiSho-SB') || tth_name_has(name, skip, 'DFKaiShu') || tth_name_has(name, skip, 'DFKai-SB') || tth_name_has(name, skip, 'DFMing') || tth_name_has(name, skip, 'DLC') || tth_name_has(name, skip, 'HuaTianKaiTi?') || tth_name_has(name, skip, 'HuaTianSongTi?') || tth_name_has(name, skip, 'Ming(for ISO10646)') || tth_name_has(name, skip, 'MingLiU') || tth_name_has(name, skip, 'MingMedium') || tth_name_has(name, skip, 'PMingLiU') || tth_name_has(name, skip, 'MingLi43')
}

fn tth_name_has(vec<u8> name, int from, string tricky):bool {
    var n = tricky.len()
    var at = from
    for at + n <= name.len() {
        var k = 0
        for k < n && (name[at + k] as int) == (tricky[k] as int) {
            k += 1
        }
        if k == n { return true }
        at += 1
    }
    return false
}

// compute_checksum: big-endian u32 words, the remainder padded with zeros.
fn tth_checksum(font_sfnt_t f, int at, int len):int {
    var sum = 0
    var i = 0
    for i + 4 <= len {
        sum = (sum + font_sfnt_u32(f.data, f.len, at + i)) & 0xFFFFFFFF
        i += 4
    }
    var rem = 0
    var shift = 24
    for i < len {
        rem = rem | (font_sfnt_u8(f.data, f.len, at + i) << shift)
        shift -= 8
        i += 1
    }
    return (sum + rem) & 0xFFFFFFFF
}

type tth_font_id_t = struct {
    int cvt_sum
    int cvt_len
    int fpgm_sum
    int fpgm_len
    int prep_sum
    int prep_len
}

fn tth_id_is(tth_font_id_t id, int cs, int cl, int fs, int fl, int ps, int pl):bool {
    return id.cvt_sum == cs && id.cvt_len == cl && id.fpgm_sum == fs && id.fpgm_len == fl && id.prep_sum == ps && id.prep_len == pl
}

fn tth_hint_reliant_id(font_sfnt_t f):bool {
    var id = tth_font_id_t{}
    var cvt = font_sfnt_table_at(f, 'cvt ')
    if cvt[1] > 0 {
        // TableId::from_cvt: the FWORDs taken in pairs.
        var words = cvt[1] / 2
        var sum = 0
        var i = 0
        for i < words {
            var high = font_sfnt_u16(f.data, f.len, cvt[0] + 2 * i)
            var low = 0
            if i + 1 < words { low = font_sfnt_u16(f.data, f.len, cvt[0] + 2 * i + 2) }
            sum = (sum + ((high << 16) | low)) & 0xFFFFFFFF
            i += 2
        }
        id.cvt_sum = sum
        id.cvt_len = words * 2
    }
    var fpgm = font_sfnt_table_at(f, 'fpgm')
    if fpgm[1] > 0 {
        id.fpgm_sum = tth_checksum(f, fpgm[0], fpgm[1])
        id.fpgm_len = fpgm[1]
    }
    var prep = font_sfnt_table_at(f, 'prep')
    if prep[1] > 0 {
        id.prep_sum = tth_checksum(f, prep[0], prep[1])
        id.prep_len = prep[1]
    }
    if tth_id_is(id, 0x05BCF058, 0x000002E4, 0x28233BF1, 0x000087C4, 0xA344A1EA, 0x000001E1) { return true }
    if tth_id_is(id, 0x05BCF058, 0x000002E4, 0x28233BF1, 0x000087C4, 0xA344A1EB, 0x000001E1) { return true }
    if tth_id_is(id, 0x12C3EBB2, 0x00000350, 0xB680EE64, 0x000087A7, 0xCE939563, 0x00000758) { return true }
    if tth_id_is(id, 0x11E5EAD4, 0x00000350, 0xCE5956E9, 0x0000BC85, 0x8272F416, 0x00000045) { return true }
    if tth_id_is(id, 0x1257EB46, 0x00000350, 0xF699D160, 0x0000715F, 0xD222F568, 0x000003BC) { return true }
    if tth_id_is(id, 0x1262EB4E, 0x00000350, 0xE86A5D64, 0x00007940, 0x7850F729, 0x000005FF) { return true }
    if tth_id_is(id, 0x122DEB0A, 0x00000350, 0x3D16328A, 0x0000859B, 0xA93FC33B, 0x000002CB) { return true }
    if tth_id_is(id, 0x125FEB26, 0x00000350, 0xA5ACC982, 0x00007EE1, 0x90999196, 0x0000041F) { return true }
    if tth_id_is(id, 0x11E5EAD4, 0x00000350, 0x5A30CA3B, 0x00009063, 0x13A42602, 0x0000007E) { return true }
    if tth_id_is(id, 0x11E5EAD4, 0x00000350, 0xA6E78C01, 0x00008998, 0x13A42602, 0x0000007E) { return true }
    if tth_id_is(id, 0x11E5EAD4, 0x00000360, 0x9DB282B2, 0x0000C06E, 0x53E6D7CA, 0x00000082) { return true }
    if tth_id_is(id, 0x1243EB18, 0x00000350, 0xBA0A8C30, 0x000074AD, 0xF3D83409, 0x0000037B) { return true }
    if tth_id_is(id, 0x07DCF546, 0x00000308, 0x40FE7C90, 0x00008E2A, 0x608174B5, 0x0000007A) { return true }
    if tth_id_is(id, 0xEB891238, 0x00000308, 0xD2E4DCD4, 0x0000676F, 0x8EA5F293, 0x000003B8) { return true }
    if tth_id_is(id, 0xFFFBFFFC, 0x00000008, 0x9C9E48B8, 0x0000BEA2, 0x70020112, 0x00000008) { return true }
    if tth_id_is(id, 0xFFFBFFFC, 0x00000008, 0x0A5A0483, 0x00017C39, 0x70020112, 0x00000008) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x40C92555, 0x000000E5, 0xA39B58E3, 0x0000117C) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x33C41652, 0x000000E5, 0x26D6C52A, 0x00000F6A) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x6DB1651D, 0x0000019D, 0x6C6E4B03, 0x00002492) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x40C92555, 0x000000E5, 0xDE51FAD0, 0x0000117C) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x85E47664, 0x000000E5, 0xA6C62831, 0x00001CAA) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x2D891CFD, 0x0000019D, 0xA0604633, 0x00001DE8) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x40AA774C, 0x000001CB, 0x9B5CAA96, 0x00001F9A) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x0D3DE9CB, 0x00000141, 0xD4127766, 0x00002280) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x4A692698, 0x000001F0, 0x340D4346, 0x00001FCA) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0xCD34C604, 0x00000166, 0x6CF31046, 0x000022B0) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0x5DA75315, 0x0000019D, 0x40745A5F, 0x000022E0) { return true }
    if tth_id_is(id, 0x00000000, 0x00000000, 0xF055FC48, 0x000001C2, 0x3900DED3, 0x00001E18) { return true }
    if tth_id_is(id, 0x00170003, 0x00000060, 0xDBB4306E, 0x000058AA, 0xD643482A, 0x00000035) { return true }
    if tth_id_is(id, 0x1269EB58, 0x00000350, 0x5CD5957A, 0x00006A4E, 0xF758323A, 0x00000380) { return true }
    if tth_id_is(id, 0x122FEB0B, 0x00000350, 0x7F10919A, 0x000070A9, 0x7CD7E7B7, 0x0000025C) { return true }
    return false
}
