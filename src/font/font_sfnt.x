mod font

import allocator as ac

// Minimal real TrueType/OpenType sfnt reader for Nax x.
//
// Reads the tables FontSystem needs for family matching, metrics, advances
// and character mapping:
//   head, hhea, hmtx, maxp, cmap (formats 0/4/6/12/13), name (UTF-16BE and
//   ASCII Mac names), OS/2, post, loca/glyf bounding boxes, and fvar's wght
//   axis range. Single fonts and .ttc collections are supported.
//
// Explicitly not implemented: CFF/CFF2 charstrings/outlines, glyf outline
// extraction, variable-axis instancing (HVAR/gvar), named instances, font
// hinting/GSUB/GPOS/kern, colour tables, and glyph rasterization. CFF/OTTO
// fonts still parse metrics/cmap/names when they have the common tables.
// Malformed or truncated data yields ok=false (no panics / out-of-bounds reads).

pub type font_sfnt_t = struct {
    bool ok
    anyptr data
    int len
    int face_offset
    int num_tables
    int units_per_em
    int num_glyphs
    int num_hmetrics
    int ascender
    int descender
    int weight_class
    int width_class
    bool italic
    bool bold
    int index_to_loc_format
    bool has_outlines
    // Glyphs only in an `hvgl` table of a version not read here: the system
    // draws them (system_outline), the cmap and metrics are read here.
    bool has_hvgl
    int head_off
    int hhea_off
    int hmtx_off
    int maxp_off
    int cmap_table_off
    int cmap_off
    int cmap_format
    int name_off
    int name_len
    int os2_off
    int os2_len
    int post_off
    int post_len
    int loca_off
    int loca_len
    int glyf_off
    int glyf_len
    int fvar_off
    int fvar_len
    int kern_off
    int kern_len
    int gpos_off
    int gpos_len
    int gsub_off
    int gsub_len
    bool has_x_height
    int x_height
    bool has_cap_height
    int cap_height
    int gdef_off
    int gdef_len
    // Variation tables (font_var.x): offsets 0 when absent.
    int avar_off
    int avar_len
    int hvar_off
    int mvar_off
    int gvar_off
    int gvar_len
    // `CFF ` and `CFF2` outlines (font_cff.x): offset 0 when absent.
    int cff_off
    int cff_len
    int cff2_off
    int cff2_len
    // `hvgl` outlines (font_hvgl_darwin.x): offset 0 when absent, not readable or beside other outlines.
    int hvgl_off
    int hvgl_len
    // AAT `morx` and `feat` (font_morx.x): offset 0 when absent.
    int morx_off
    int trak_off
    int stat_off
    int morx_len
    int feat_off
    int feat_len
    // AAT `kerx` and `ankr` (ot_aat_kern.x): offset 0 when absent.
    int kerx_off
    int kerx_len
    int ankr_off
    int ankr_len
    ptr<font_layout_t> layout
    // Variation coordinates (ptr<font_coords_t>) this call reads the font at,
    // as Face::at gives them; null at the default instance.
    anyptr coords
}

fn font_sfnt_u8(anyptr data, int len, int off):int {
    if off < 0 || off >= len { return -1 }
    var p = (data as int + off) as anyptr as ptr<u8>
    return *p as int
}

fn font_sfnt_u16(anyptr data, int len, int off):int {
    if off < 0 || off > len - 2 { return -1 }
    var high = *((data as int + off) as anyptr as ptr<u8>)
    var low = *((data as int + off + 1) as anyptr as ptr<u8>)
    return ((high as int) << 8) | (low as int)
}

fn font_sfnt_i16(anyptr data, int len, int off):int {
    var v = font_sfnt_u16(data, len, off)
    if v < 0 { return -1 }
    if v >= 32768 { return v - 65536 }
    return v
}

fn font_sfnt_u32(anyptr data, int len, int off):int {
    if off < 0 || off > len - 4 { return -1 }
    var high = font_sfnt_u16(data, len, off)
    var low = font_sfnt_u16(data, len, off + 2)
    return (high << 16) | low
}

fn font_sfnt_tag_is(anyptr data, int len, int off, string tag):bool {
    if off < 0 || off + 4 > len || tag.len() != 4 { return false }
    var i = 0
    for i < 4 {
        if font_sfnt_u8(data, len, off + i) != (tag[i] as int) { return false }
        i += 1
    }
    return true
}

fn font_sfnt_magic_ok(int magic):bool {
    if magic == 0x00010000 || magic == 0x4f54544f || magic == 0x74727565 { return true }
    return false
}

// Number of faces in a font file or collection; 0 when it is not sfnt.
pub fn font_sfnt_face_count(anyptr data, int len):int {
    if len < 4 { return 0 }
    var magic = font_sfnt_u32(data, len, 0)
    if magic < 0 { return 0 }
    if magic == 0x74746366 {
        if len < 12 { return 0 }
        var count = font_sfnt_u32(data, len, 8)
        if count <= 0 || count > 4096 { return 0 }
        return count
    }
    if font_sfnt_magic_ok(magic) { return 1 }
    return 0
}

pub type font_sfnt_cmap_choice_t = struct {
    int offset
    int format
    int score
}

fn font_sfnt_select_cmap(font_sfnt_t f):font_sfnt_cmap_choice_t {
    var best = font_sfnt_cmap_choice_t{offset: -1, format: 0, score: 0}
    if f.cmap_table_off <= 0 { return best }
    var count = font_sfnt_u16(f.data, f.len, f.cmap_table_off + 2)
    if count <= 0 { return best }
    var i = 0
    for i < count {
        var rec = f.cmap_table_off + 4 + 8 * i
        var platform = font_sfnt_u16(f.data, f.len, rec)
        var encoding = font_sfnt_u16(f.data, f.len, rec + 2)
        var sub = font_sfnt_u32(f.data, f.len, rec + 4)
        if platform < 0 || sub < 0 { i += 1; continue }
        var off = f.cmap_table_off + sub
        var format = font_sfnt_u16(f.data, f.len, off)
        if format < 0 { i += 1; continue }
        var unicode = false
        if platform == 0 { unicode = true }
        if platform == 3 && (encoding == 0 || encoding == 1 || encoding == 10) { unicode = true }
        if !unicode { i += 1; continue }
        if format != 0 && format != 4 && format != 6 && format != 12 && format != 13 { i += 1; continue }
        var fmt_score = 1
        if format == 4 { fmt_score = 3 } else if format == 12 || format == 13 { fmt_score = 4 } else if format == 6 { fmt_score = 2 }
        var plat_score = 1
        if platform == 3 && encoding == 10 { plat_score = 2 } else if platform == 0 { plat_score = 2 } else if platform == 3 && encoding == 1 { plat_score = 1 }
        var score = fmt_score * 10 + plat_score
        if score > best.score {
            best.offset = off
            best.format = format
            best.score = score
        }
        i += 1
    }
    return best
}

pub fn font_sfnt_open(anyptr data, int len, u32 index):font_sfnt_t {
    var f = font_sfnt_t{}
    f.data = data
    f.len = len
    if len < 12 { return f }
    var magic = font_sfnt_u32(data, len, 0)
    var face_offset = 0
    if magic == 0x74746366 {
        var count = font_sfnt_face_count(data, len)
        if (index as int) >= count { return f }
        face_offset = font_sfnt_u32(data, len, 12 + 4 * (index as int))
        if face_offset < 0 || face_offset + 12 > len { return f }
        magic = font_sfnt_u32(data, len, face_offset)
    } else if index != 0 {
        return f
    }
    if !font_sfnt_magic_ok(magic) { return f }
    var num_tables = font_sfnt_u16(data, len, face_offset + 4)
    if num_tables <= 0 || face_offset + 12 + num_tables * 16 > len { return f }
    f.face_offset = face_offset
    f.num_tables = num_tables
    var i = 0
    for i < num_tables {
        var rec = face_offset + 12 + 16 * i
        var off = font_sfnt_u32(data, len, rec + 8)
        var tlen = font_sfnt_u32(data, len, rec + 12)
        if off < 0 || tlen < 0 || off + tlen > len { i += 1; continue }
        if font_sfnt_tag_is(data, len, rec, 'head') { f.head_off = off } else if font_sfnt_tag_is(data, len, rec, 'hhea') { f.hhea_off = off } else if font_sfnt_tag_is(data, len, rec, 'hmtx') { f.hmtx_off = off } else if font_sfnt_tag_is(data, len, rec, 'maxp') { f.maxp_off = off } else if font_sfnt_tag_is(data, len, rec, 'cmap') { f.cmap_table_off = off } else if font_sfnt_tag_is(data, len, rec, 'name') { f.name_off = off; f.name_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'OS/2') { f.os2_off = off; f.os2_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'post') { f.post_off = off; f.post_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'loca') { f.loca_off = off; f.loca_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'glyf') { f.glyf_off = off; f.glyf_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'fvar') { f.fvar_off = off; f.fvar_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'kern') { f.kern_off = off; f.kern_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'GPOS') { f.gpos_off = off; f.gpos_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'GSUB') { f.gsub_off = off; f.gsub_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'GDEF') { f.gdef_off = off; f.gdef_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'CFF ') { f.cff_off = off; f.cff_len = tlen; f.has_outlines = true } else if font_sfnt_tag_is(data, len, rec, 'CFF2') { f.cff2_off = off; f.cff2_len = tlen; f.has_outlines = true } else if font_sfnt_tag_is(data, len, rec, 'sbix') || font_sfnt_tag_is(data, len, rec, 'CBDT') { f.has_outlines = true } else if font_sfnt_tag_is(data, len, rec, 'hvgl') { f.has_hvgl = true; if font_hvgl_readable(data, off, tlen) { f.hvgl_off = off; f.hvgl_len = tlen } } else if font_sfnt_tag_is(data, len, rec, 'avar') { f.avar_off = off; f.avar_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'HVAR') { f.hvar_off = off } else if font_sfnt_tag_is(data, len, rec, 'MVAR') { f.mvar_off = off } else if font_sfnt_tag_is(data, len, rec, 'gvar') { f.gvar_off = off; f.gvar_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'morx') { f.morx_off = off; f.morx_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'feat') { f.feat_off = off; f.feat_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'trak') { f.trak_off = off } else if font_sfnt_tag_is(data, len, rec, 'STAT') { f.stat_off = off } else if font_sfnt_tag_is(data, len, rec, 'kerx') { f.kerx_off = off; f.kerx_len = tlen } else if font_sfnt_tag_is(data, len, rec, 'ankr') { f.ankr_off = off; f.ankr_len = tlen }
        i += 1
    }
    if f.head_off <= 0 || f.hhea_off <= 0 || f.hmtx_off <= 0 || f.maxp_off <= 0 || f.cmap_table_off <= 0 { return f }
    if f.glyf_off > 0 && f.loca_off > 0 { f.has_outlines = true }
    if f.hvgl_off > 0 {
        if (f.glyf_off > 0 && f.loca_off > 0) || f.cff_off > 0 || f.cff2_off > 0 { f.hvgl_off = 0 } else { f.has_outlines = true }
    }
    // face.rs select: hvgl of another version qualifies only where the system draws it.
    if !f.has_outlines && !(f.has_hvgl && system_outline_supported()) { return f }
    var units = font_sfnt_u16(data, len, f.head_off + 18)
    if units <= 0 { return f }
    f.units_per_em = units
    f.index_to_loc_format = font_sfnt_i16(data, len, f.head_off + 50)
    var ng = font_sfnt_u16(data, len, f.maxp_off + 4)
    if ng <= 0 { return f }
    f.num_glyphs = ng
    f.num_hmetrics = font_sfnt_u16(data, len, f.hhea_off + 34)
    if f.num_hmetrics <= 0 { return f }
    f.ascender = font_sfnt_i16(data, len, f.hhea_off + 4)
    f.descender = font_sfnt_i16(data, len, f.hhea_off + 6)
    var choice = font_sfnt_select_cmap(f)
    if choice.offset < 0 { return f }
    f.cmap_off = choice.offset
    f.cmap_format = choice.format

    var head_mac = font_sfnt_u16(data, len, f.head_off + 44)
    if f.os2_off > 0 && f.os2_len >= 78 {
        var version = font_sfnt_u16(data, len, f.os2_off)
        f.weight_class = font_sfnt_u16(data, len, f.os2_off + 4)
        f.width_class = font_sfnt_u16(data, len, f.os2_off + 6)
        var selection = font_sfnt_u16(data, len, f.os2_off + 62)
        if selection > 0 && (selection & 1) != 0 { f.italic = true }
        if version >= 2 && f.os2_len >= 90 {
            var xh = font_sfnt_i16(data, len, f.os2_off + 86)
            var ch = font_sfnt_i16(data, len, f.os2_off + 88)
            if xh > 0 { f.has_x_height = true; f.x_height = xh }
            if ch > 0 { f.has_cap_height = true; f.cap_height = ch }
        }
    } else {
        f.weight_class = 400
        f.width_class = 5
        if head_mac > 0 && (head_mac & 1) != 0 { f.bold = true }
        if head_mac > 0 && (head_mac & 2) != 0 { f.italic = true }
    }
    if head_mac > 0 && (head_mac & 2) != 0 { f.italic = true }
    if f.weight_class <= 0 { f.weight_class = 400 }
    if f.weight_class >= 600 { f.bold = true }
    if f.width_class <= 0 { f.width_class = 5 }
    f.ok = true
    return f
}

// ---------------------------------------------------------------------------
// cmap lookup.

fn font_sfnt_cmap_format4(font_sfnt_t f, int cp):u16 {
    if cp < 0 || cp > 0xffff { return 0 }
    var off = f.cmap_off
    var seg2 = font_sfnt_u16(f.data, f.len, off + 6)
    if seg2 <= 0 { return 0 }
    var seg = seg2 / 2
    var end_base = off + 14
    var start_base = end_base + seg2 + 2
    var delta_base = start_base + seg2
    var range_base = delta_base + seg2
    var lo = 0
    var hi = seg
    for lo < hi {
        var mid = (lo + hi) / 2
        var end = font_sfnt_u16(f.data, f.len, end_base + 2 * mid)
        if end < cp { lo = mid + 1 } else { hi = mid }
    }
    if lo >= seg { return 0 }
    var end_code = font_sfnt_u16(f.data, f.len, end_base + 2 * lo)
    var start_code = font_sfnt_u16(f.data, f.len, start_base + 2 * lo)
    if end_code < 0 || start_code < 0 || cp < start_code || cp > end_code { return 0 }
    var delta = font_sfnt_i16(f.data, f.len, delta_base + 2 * lo)
    var range_off = font_sfnt_u16(f.data, f.len, range_base + 2 * lo)
    if range_off < 0 { return 0 }
    if range_off == 0 {
        return ((cp + delta) & 0xffff) as u16
    }
    var addr = range_base + 2 * lo + range_off + 2 * (cp - start_code)
    var gid = font_sfnt_u16(f.data, f.len, addr)
    if gid <= 0 { return 0 }
    return ((gid + delta) & 0xffff) as u16
}

fn font_sfnt_cmap_format12(font_sfnt_t f, int cp, bool many_to_one):u16 {
    var off = f.cmap_off
    var groups = font_sfnt_u32(f.data, f.len, off + 12)
    if groups <= 0 { return 0 }
    var lo = 0
    var hi = groups
    for lo < hi {
        var mid = (lo + hi) / 2
        var at = off + 16 + 12 * mid
        var end = font_sfnt_u32(f.data, f.len, at + 4)
        if end < cp { lo = mid + 1 } else { hi = mid }
    }
    if lo >= groups { return 0 }
    var at = off + 16 + 12 * lo
    var start = font_sfnt_u32(f.data, f.len, at)
    var end = font_sfnt_u32(f.data, f.len, at + 4)
    var glyph = font_sfnt_u32(f.data, f.len, at + 8)
    if start < 0 || end < 0 || glyph < 0 || cp < start || cp > end { return 0 }
    if many_to_one { return (glyph & 0xffff) as u16 }
    return ((glyph + (cp - start)) & 0xffff) as u16
}

pub fn font_sfnt_glyph(font_sfnt_t f, int cp):u16 {
    if !f.ok || cp < 0 { return 0 }
    var fmt = f.cmap_format
    var off = f.cmap_off
    var gid = 0
    if fmt == 4 {
        gid = font_sfnt_cmap_format4(f, cp) as int
    } else if fmt == 12 || fmt == 13 {
        gid = font_sfnt_cmap_format12(f, cp, fmt == 13) as int
    } else if fmt == 6 {
        var first = font_sfnt_u16(f.data, f.len, off + 6)
        var count = font_sfnt_u16(f.data, f.len, off + 8)
        if first >= 0 && count > 0 && cp >= first && cp < first + count {
            gid = font_sfnt_u16(f.data, f.len, off + 10 + 2 * (cp - first))
        }
    } else if fmt == 0 {
        if cp < 256 { gid = font_sfnt_u8(f.data, f.len, off + 6 + cp) }
    }
    if gid <= 0 || gid >= f.num_glyphs { return 0 }
    return gid as u16
}

// ---------------------------------------------------------------------------
// Metrics / advances / glyph ink top.

pub fn font_sfnt_advance(font_sfnt_t f, u16 glyph):int {
    if !f.ok || f.num_hmetrics <= 0 { return 0 }
    var gid = glyph as int
    if gid >= f.num_glyphs { return 0 }
    var idx = gid
    if idx >= f.num_hmetrics { idx = f.num_hmetrics - 1 }
    var adv = font_sfnt_u16(f.data, f.len, f.hmtx_off + 4 * idx)
    if adv < 0 { return 0 }
    return adv
}

fn font_sfnt_loca(font_sfnt_t f, int gid):int {
    if f.loca_off <= 0 || gid < 0 || gid > f.num_glyphs { return -1 }
    if f.index_to_loc_format == 0 {
        var v = font_sfnt_u16(f.data, f.len, f.loca_off + 2 * gid)
        if v < 0 { return -1 }
        return v * 2
    }
    return font_sfnt_u32(f.data, f.len, f.loca_off + 4 * gid)
}

pub fn font_sfnt_glyph_has_ink(font_sfnt_t f, u16 glyph):bool {
    if !f.ok || f.glyf_off <= 0 || f.loca_off <= 0 { return false }
    var gid = glyph as int
    if gid <= 0 || gid >= f.num_glyphs { return false }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || b <= a { return false }
    if f.glyf_off + b > f.len || a + 10 > b { return false }
    return true
}

// ---------------------------------------------------------------------------
// name table.

pub type font_sfnt_name_t = struct {
    bool has
    string value
}

fn font_sfnt_name_record_score(int platform, int encoding, int lang):int {
    if platform == 3 {
        if lang == 0x0409 { return 6 }
        return 3
    }
    if platform == 0 {
        if lang == 0 { return 5 }
        return 2
    }
    if platform == 1 {
        if lang == 0 { return 4 }
        return 1
    }
    return 0
}

pub fn font_sfnt_utf8_push(ptr<vec<u8>> out, int cp):void {
    if cp < 0 { return }
    if cp < 128 {
        (*out).push(cp as u8)
    } else if cp < 2048 {
        (*out).push((192 | (cp >> 6)) as u8)
        (*out).push((128 | (cp & 63)) as u8)
    } else if cp < 65536 {
        (*out).push((224 | (cp >> 12)) as u8)
        (*out).push((128 | ((cp >> 6) & 63)) as u8)
        (*out).push((128 | (cp & 63)) as u8)
    } else {
        (*out).push((240 | (cp >> 18)) as u8)
        (*out).push((128 | ((cp >> 12) & 63)) as u8)
        (*out).push((128 | ((cp >> 6) & 63)) as u8)
        (*out).push((128 | (cp & 63)) as u8)
    }
}

fn font_sfnt_decode_name(anyptr data, int len, int start, int n, int platform):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    if platform == 3 || platform == 0 {
        var i = 0
        for i + 1 < n {
            var u = font_sfnt_u16(data, len, start + i)
            if u < 0 { break }
            var cp = u
            if u >= 0xd800 && u <= 0xdbff && i + 3 < n {
                var lo = font_sfnt_u16(data, len, start + i + 2)
                if lo >= 0xdc00 && lo <= 0xdfff {
                    cp = 0x10000 + ((u - 0xd800) << 10) + (lo - 0xdc00)
                    i += 2
                }
            }
            font_sfnt_utf8_push(&buf, cp)
            i += 2
        }
    } else {
        var i = 0
        for i < n {
            var b = font_sfnt_u8(data, len, start + i)
            if b < 0 { break }
            if b < 128 { buf.push(b as u8) } else { buf.push(63) }
            i += 1
        }
    }
    if buf.len() == 0 {
        buf.deinit()
        return ''
    }
    var out = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len())
    buf.deinit()
    return out
}

pub fn font_sfnt_name(font_sfnt_t f, int name_id):font_sfnt_name_t {
    if !f.ok || f.name_off <= 0 || f.name_len < 6 { return font_sfnt_name_t{has: false, value: ''} }
    var count = font_sfnt_u16(f.data, f.len, f.name_off + 2)
    var storage = font_sfnt_u16(f.data, f.len, f.name_off + 4)
    if count <= 0 || storage < 0 { return font_sfnt_name_t{has: false, value: ''} }
    var best_score = 0
    var best_len = 0
    var best_start = -1
    var best_platform = 3
    var i = 0
    for i < count {
        var rec = f.name_off + 6 + 12 * i
        // A table of a hundred names is asked for one after the other.
        if font_sfnt_u16(f.data, f.len, rec + 6) != name_id {
            i += 1
            continue
        }
        var platform = font_sfnt_u16(f.data, f.len, rec)
        var encoding = font_sfnt_u16(f.data, f.len, rec + 2)
        var language = font_sfnt_u16(f.data, f.len, rec + 4)
        var n = font_sfnt_u16(f.data, f.len, rec + 8)
        var offset = font_sfnt_u16(f.data, f.len, rec + 10)
        if n > 0 && offset >= 0 && platform >= 0 && language >= 0 {
            var start = f.name_off + storage + offset
            if start >= f.name_off && start + n <= f.name_off + f.name_len && start + n <= f.len {
                var score = font_sfnt_name_record_score(platform, encoding, language)
                if best_start < 0 || score > best_score {
                    best_score = score
                    best_start = start
                    best_len = n
                    best_platform = platform
                }
            }
        }
        i += 1
    }
    if best_start < 0 { return font_sfnt_name_t{has: false, value: ''} }
    return font_sfnt_name_t{has: true, value: font_sfnt_decode_name(f.data, f.len, best_start, best_len, best_platform)}
}

pub fn font_sfnt_family(font_sfnt_t f):string {
    var n = font_sfnt_name(f, 16)
    if n.has { return font_str_trim(n.value) }
    var m = font_sfnt_name(f, 1)
    if m.has { return font_str_trim(m.value) }
    return ''
}

pub fn font_sfnt_postscript_name(font_sfnt_t f):font_sfnt_name_t {
    return font_sfnt_name(f, 6)
}

pub fn font_sfnt_style_flags(font_sfnt_t f):font_match_style_flags_t {
    return font_match_style_flags_t{bold: f.weight_class >= 600, italic: f.italic}
}

// ---------------------------------------------------------------------------
// TrueType glyf outlines (simple and composite glyphs).
//
// Coordinates are extracted in font units (y up) and converted through the
// existing render outline pipeline (OutlineGlyph in em, y down). Instructions
// are skipped. Variable-font deltas (gvar/HVAR), CFF/CFF2 charstrings and
// composite point-matching arguments are not applied.

fn font_sfnt_at_u8(font_sfnt_t f, int base, int limit, int pos):int {
    if pos < 0 || base + pos + 1 > limit || base + pos >= f.len { return -1 }
    return font_sfnt_u8(f.data, f.len, base + pos)
}

fn font_sfnt_at_u16(font_sfnt_t f, int base, int limit, int pos):int {
    if pos < 0 || base + pos + 2 > limit || base + pos + 2 > f.len { return -1 }
    return font_sfnt_u16(f.data, f.len, base + pos)
}

fn font_sfnt_at_i16(font_sfnt_t f, int base, int limit, int pos):int {
    if pos < 0 || base + pos + 2 > limit || base + pos + 2 > f.len { return -1 }
    return font_sfnt_i16(f.data, f.len, base + pos)
}

fn font_sfnt_at_f2dot14(font_sfnt_t f, int base, int limit, int pos):f32 {
    var v = font_sfnt_at_u16(f, base, limit, pos)
    if v < 0 { return 0.0 }
    if v >= 32768 { v = v - 65536 }
    return (v as f32) / (16384.0 as f32)
}

fn font_sfnt_emit_contour(vec<f32> xs, vec<f32> ys, vec<u8> flags, int start, int end, ptr<vec<outline_command_t>> out):bool {
    var n = end - start + 1
    if n <= 0 { return true }
    var first_on = -1
    var k = 0
    for k < n {
        if ((flags[start + k] as int) & 1) != 0 {
            first_on = k
            break
        }
        k += 1
    }
    var sx = (0.0 as f32)
    var sy = (0.0 as f32)
    if first_on >= 0 {
        sx = xs[start + first_on]
        sy = ys[start + first_on]
    } else {
        sx = (xs[end] + xs[start]) / (2.0 as f32)
        sy = (ys[end] + ys[start]) / (2.0 as f32)
    }
    (*out).push(outline_move(sx, sy))
    var count = n - 1
    var first_iter = 0
    if first_on >= 0 {
        first_iter = (first_on + 1) % n
    } else {
        count = n
        first_iter = 0
    }
    var have = false
    var cx = (0.0 as f32)
    var cy = (0.0 as f32)
    k = 0
    for k < count {
        var at = start + ((first_iter + k) % n)
        var px = xs[at]
        var py = ys[at]
        var on = ((flags[at] as int) & 1) != 0
        if on {
            if have {
                (*out).push(outline_quad(cx, cy, px, py))
                have = false
            } else {
                (*out).push(outline_line(px, py))
            }
        } else {
            if have {
                var mx = (cx + px) / (2.0 as f32)
                var my = (cy + py) / (2.0 as f32)
                (*out).push(outline_quad(cx, cy, mx, my))
                cx = px
                cy = py
            } else {
                cx = px
                cy = py
                have = true
            }
        }
        k += 1
    }
    if have { (*out).push(outline_quad(cx, cy, sx, sy)) }
    (*out).push(outline_close())
    return true
}

// Emits every contour of `points` (contour ends are indices into them).
fn font_sfnt_emit_points(vec<f32> xs, vec<f32> ys, vec<u8> flags, vec<int> ends, ptr<vec<outline_command_t>> out):bool {
    var start = 0
    var ci = 0
    for ci < ends.len() {
        var end = ends[ci]
        if !font_sfnt_emit_contour(xs, ys, flags, start, end, out) { return false }
        start = end + 1
        ci += 1
    }
    return true
}

// The points of a simple glyph in font units: contour ends, flags (bit 0 on
// curve) and coordinates.
pub type font_sfnt_points_t = struct {
    bool ok
    vec<int> ends
    vec<u8> flags
    vec<f32> xs
    vec<f32> ys
}

fn font_sfnt_points_t.release(*self):void {
    self.ends.deinit()
    self.flags.deinit()
    self.xs.deinit()
    self.ys.deinit()
}

fn font_sfnt_simple_points(font_sfnt_t f, int base, int limit, int ncont):font_sfnt_points_t {
    var p = font_sfnt_points_t{
        ok: false,
        ends: vec<int>.alloc(&ac.heap, 0, 0),
        flags: vec<u8>.alloc(&ac.heap, 0, 0),
        xs: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        ys: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
    }
    if ncont <= 0 {
        p.ok = true
        return p
    }
    if base + 10 + 2 * ncont + 2 > limit { return p }
    var prev = -1
    var i = 0
    for i < ncont {
        var e = font_sfnt_at_u16(f, base, limit, 10 + 2 * i)
        if e < 0 || e <= prev { return p }
        p.ends.push(e)
        prev = e
        i += 1
    }
    var point_count = prev + 1
    if point_count <= 0 || point_count > 65536 { return p }
    var pos = 10 + 2 * ncont
    var ilen = font_sfnt_at_u16(f, base, limit, pos)
    if ilen < 0 { return p }
    pos += 2
    if pos + ilen > limit - base { return p }
    pos += ilen
    for p.flags.len() < point_count {
        var fl = font_sfnt_at_u8(f, base, limit, pos)
        if fl < 0 { return p }
        pos += 1
        var repeat = 0
        if (fl & 8) != 0 {
            var rv = font_sfnt_at_u8(f, base, limit, pos)
            if rv < 0 { return p }
            pos += 1
            repeat = rv
        }
        var r = 0
        for r < repeat + 1 {
            if p.flags.len() >= point_count { return p }
            p.flags.push(fl as u8)
            r += 1
        }
    }
    if p.flags.len() != point_count { return p }
    p.xs = vec<f32>.alloc(&ac.heap, 0.0 as f32, point_count)
    p.ys = vec<f32>.alloc(&ac.heap, 0.0 as f32, point_count)
    var acc = 0
    i = 0
    for i < point_count {
        var fl = p.flags[i] as int
        if (fl & 2) != 0 {
            var d = font_sfnt_at_u8(f, base, limit, pos)
            if d < 0 { return p }
            pos += 1
            if (fl & 16) != 0 { acc += d } else { acc -= d }
        } else if (fl & 16) == 0 {
            if pos + 2 > limit - base { return p }
            var d2 = font_sfnt_i16(f.data, f.len, base + pos)
            pos += 2
            acc += d2
        }
        p.xs[i] = acc as f32
        i += 1
    }
    acc = 0
    i = 0
    for i < point_count {
        var fl2 = p.flags[i] as int
        if (fl2 & 4) != 0 {
            var d = font_sfnt_at_u8(f, base, limit, pos)
            if d < 0 { return p }
            pos += 1
            if (fl2 & 32) != 0 { acc += d } else { acc -= d }
        } else if (fl2 & 32) == 0 {
            if pos + 2 > limit - base { return p }
            var d2 = font_sfnt_i16(f.data, f.len, base + pos)
            pos += 2
            acc += d2
        }
        p.ys[i] = acc as f32
        i += 1
    }
    p.ok = true
    return p
}

fn font_sfnt_extract_simple(font_sfnt_t f, int base, int limit, int ncont, ptr<vec<outline_command_t>> out):bool {
    if ncont <= 0 { return true }
    var p = font_sfnt_simple_points(f, base, limit, ncont)
    var ok = p.ok && font_sfnt_emit_points(p.xs, p.ys, p.flags, p.ends, out)
    p.release()
    return ok
}

fn font_sfnt_tx(f32 x, f32 y, f32 xx, f32 xy, f32 yx, f32 yy, f32 dx, f32 dy):(f32, f32) {
    return (xx * x + yx * y + dx, xy * x + yy * y + dy)
}

fn font_sfnt_append_transformed(ptr<vec<outline_command_t>> out, vec<outline_command_t> src, f32 xx, f32 xy, f32 yx, f32 yy, f32 dx, f32 dy):void {
    var i = 0
    for i < src.len() {
        var c = src[i]
        if c.kind == OUTLINE_CMD_CLOSE {
            (*out).push(outline_close())
        } else if c.kind == OUTLINE_CMD_MOVE {
            var p0 = font_sfnt_tx(c.x0, c.y0, xx, xy, yx, yy, dx, dy)
            (*out).push(outline_move(p0[0], p0[1]))
        } else if c.kind == OUTLINE_CMD_LINE {
            var p1 = font_sfnt_tx(c.x0, c.y0, xx, xy, yx, yy, dx, dy)
            (*out).push(outline_line(p1[0], p1[1]))
        } else if c.kind == OUTLINE_CMD_QUAD {
            var q0 = font_sfnt_tx(c.x0, c.y0, xx, xy, yx, yy, dx, dy)
            var q1 = font_sfnt_tx(c.x1, c.y1, xx, xy, yx, yy, dx, dy)
            (*out).push(outline_quad(q0[0], q0[1], q1[0], q1[1]))
        } else if c.kind == OUTLINE_CMD_CUBIC {
            var b0 = font_sfnt_tx(c.x0, c.y0, xx, xy, yx, yy, dx, dy)
            var b1 = font_sfnt_tx(c.x1, c.y1, xx, xy, yx, yy, dx, dy)
            var b2 = font_sfnt_tx(c.x2, c.y2, xx, xy, yx, yy, dx, dy)
            (*out).push(outline_cubic(b0[0], b0[1], b1[0], b1[1], b2[0], b2[1]))
        }
        i += 1
    }
}

fn font_sfnt_extract_glyph(font_sfnt_t f, u16 glyph, int depth, ptr<vec<outline_command_t>> out):bool {
    if !f.ok || depth > 16 { return false }
    if f.glyf_off <= 0 || f.loca_off <= 0 { return false }
    var gid = glyph as int
    if gid < 0 || gid >= f.num_glyphs { return false }
    var a = font_sfnt_loca(f, gid)
    var b = font_sfnt_loca(f, gid + 1)
    if a < 0 || b < 0 || b < a || f.glyf_off + b > f.len { return false }
    if a == b { return true }
    if b - a < 10 { return false }
    var base = f.glyf_off + a
    var limit = f.glyf_off + b
    var ncont = font_sfnt_i16(f.data, f.len, base)
    if ncont >= 0 { return font_sfnt_extract_simple(f, base, limit, ncont, out) }
    if ncont != -1 { return false }

    // Composite glyph.
    var pos = 10
    var more = true
    var comp_count = 0
    for more {
        if pos + 4 > limit - base { return false }
        var flags = font_sfnt_at_u16(f, base, limit, pos)
        var gi = font_sfnt_at_u16(f, base, limit, pos + 2)
        pos += 4
        if flags < 0 || gi <= 0 || gi >= f.num_glyphs { return false }
        var arg1 = 0
        var arg2 = 0
        if (flags & 1) != 0 {
            if pos + 4 > limit - base { return false }
            arg1 = font_sfnt_at_i16(f, base, limit, pos)
            arg2 = font_sfnt_at_i16(f, base, limit, pos + 2)
            pos += 4
        } else {
            if pos + 2 > limit - base { return false }
            var ba = font_sfnt_at_u8(f, base, limit, pos)
            var bb = font_sfnt_at_u8(f, base, limit, pos + 1)
            pos += 2
            if (flags & 2) != 0 {
                if ba >= 128 { arg1 = ba - 256 } else { arg1 = ba }
                if bb >= 128 { arg2 = bb - 256 } else { arg2 = bb }
            } else {
                arg1 = ba
                arg2 = bb
            }
        }
        // Point-matching composite arguments need point correspondence tracking;
        // treat them as unsupported so we never emit a misplaced outline.
        if (flags & 2) == 0 { return false }
        var dx = arg1 as f32
        var dy = arg2 as f32
        var xx = (1.0 as f32)
        var xy = (0.0 as f32)
        var yx = (0.0 as f32)
        var yy = (1.0 as f32)
        if (flags & 8) != 0 {
            if pos + 2 > limit - base { return false }
            var s = font_sfnt_at_f2dot14(f, base, limit, pos)
            pos += 2
            xx = s
            yy = s
        } else if (flags & 0x40) != 0 {
            if pos + 4 > limit - base { return false }
            xx = font_sfnt_at_f2dot14(f, base, limit, pos)
            yy = font_sfnt_at_f2dot14(f, base, limit, pos + 2)
            pos += 4
        } else if (flags & 0x80) != 0 {
            if pos + 8 > limit - base { return false }
            xx = font_sfnt_at_f2dot14(f, base, limit, pos)
            xy = font_sfnt_at_f2dot14(f, base, limit, pos + 2)
            yx = font_sfnt_at_f2dot14(f, base, limit, pos + 4)
            yy = font_sfnt_at_f2dot14(f, base, limit, pos + 6)
            pos += 8
        }
        if (flags & 0x0800) != 0 {
            var ox = xx * dx + yx * dy
            var oy = xy * dx + yy * dy
            dx = ox
            dy = oy
        }
        var tmp = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
        if !font_sfnt_extract_glyph(f, gi as u16, depth + 1, &tmp) {
            tmp.deinit()
            return false
        }
        font_sfnt_append_transformed(out, tmp, xx, xy, yx, yy, dx, dy)
        tmp.deinit()
        comp_count += 1
        if comp_count > 64 { return false }
        if (flags & 0x20) == 0 { more = false }
    }
    return true
}

pub type font_sfnt_outline_units_t = struct {
    bool ok
    vec<outline_command_t> commands
}

// Extracts the glyph outline in font units (y up), TrueType quadratic commands.
// `ok` is false for invalid indices, unsupported composite point matching or
// malformed glyph data; an empty glyph returns ok with zero commands.
pub fn font_sfnt_glyph_commands(font_sfnt_t f, u16 glyph):font_sfnt_outline_units_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    var ok = font_sfnt_extract_glyph(f, glyph, 0, &cmds)
    return font_sfnt_outline_units_t{ok: ok, commands: cmds}
}

// Existing render OutlineGlyph: contours in em, y down, plus advance in em.
// `skew` shears for synthesized italics (see outline_glyph_from_units).
pub fn font_sfnt_outline(font_sfnt_t f, u16 glyph, f32 skew):outline_glyph_option_t {
    if f.units_per_em <= 0 { return outline_glyph_option_t{} }
    var got = font_sfnt_glyph_commands(f, glyph)
    if !got.ok {
        got.commands.deinit()
        return outline_glyph_option_t{}
    }
    var advance = font_sfnt_advance(f, glyph) as f32
    return outline_glyph_of_units(got.commands, advance, f.units_per_em as f32, skew)
}

// OutlineMetrics (em units): ascent/descent from the line Metrics::h_line
// picks and x-height from OS/2, falling back to 0.5 when OS/2 has no positive
// x-height (outline.rs OutlineFonts::metrics, at the default location).
pub fn font_sfnt_outline_metrics(font_sfnt_t f):outline_metrics_t {
    var face = font_face_metrics_read(f)
    return outline_metrics_from_units(face.ascender, face.descender, face.x_height, face.units_per_em, face.has_x_height)
}

// ---------------------------------------------------------------------------
// Kerning: legacy TrueType `kern` (Microsoft version 0, format 0 subtables)
// and OpenType GPOS PairAdjustment lookups (format 1/2, Extension lookups).
//
// Only x-advance adjustments are applied. GPOS lookup flags, scripts/languages
// other than selecting `kern` features, device/variation tables and value
// placements are not applied. GPOS takes precedence over legacy kern.

fn font_sfnt_value_size(int fmt):int {
    var n = 0
    var b = 1
    var i = 0
    for i < 8 {
        if (fmt & b) != 0 { n += 2 }
        b = b << 1
        i += 1
    }
    return n
}

// ---------------------------------------------------------------------------
// Simple GSUB ligature substitution for `liga` features (lookup type 4 and
// Extension type 7, format 1 LigatureSubst). Script/language selection,
// lookup flags and contextual/other lookup types are not modelled.

// GDEF (glyph classes, mark attachment classes, mark glyph sets) and lookup
// flags, ported from harfrust's check_glyph_property / match_properties_mark.
fn font_sfnt_coverage_abs(font_sfnt_t f, int cov, u16 glyph):int {
    if cov <= 0 { return -1 }
    return font_sfnt_coverage_index(f.data, f.len, cov, glyph as int)
}

fn font_sfnt_classdef_abs(font_sfnt_t f, int def_abs, u16 glyph):int {
    var limit = f.gdef_off + f.gdef_len
    if limit > f.len { limit = f.len }
    return font_sfnt_class_index(f.data, limit, def_abs, glyph as int)
}

pub fn font_sfnt_gdef_glyph_class(font_sfnt_t f, u16 glyph):int {
    if f.gdef_off <= 0 || f.gdef_len < 12 { return 0 }
    var rel = font_sfnt_u16(f.data, f.len, f.gdef_off + 4)
    if rel <= 0 { return 0 }
    return font_sfnt_classdef_abs(f, f.gdef_off + rel, glyph)
}

pub fn font_sfnt_gdef_mark_attach_class(font_sfnt_t f, u16 glyph):int {
    if f.gdef_off <= 0 || f.gdef_len < 12 { return 0 }
    var rel = font_sfnt_u16(f.data, f.len, f.gdef_off + 10)
    if rel <= 0 { return 0 }
    return font_sfnt_classdef_abs(f, f.gdef_off + rel, glyph)
}

fn font_sfnt_gdef_mark_set_has(font_sfnt_t f, u16 glyph, int set_index):bool {
    if f.gdef_off <= 0 || f.gdef_len < 12 || set_index < 0 { return false }
    var version = font_sfnt_u32(f.data, f.len, f.gdef_off)
    if version < 0 || (version & 0xffff) < 2 { return false }
    var rel = font_sfnt_u16(f.data, f.len, f.gdef_off + 12)
    if rel <= 0 { return false }
    var sets = f.gdef_off + rel
    if font_sfnt_u16(f.data, f.len, sets) != 1 { return false }
    var count = font_sfnt_u16(f.data, f.len, sets + 2)
    if count <= 0 || set_index >= count { return false }
    var cov_rel = font_sfnt_u32(f.data, f.len, sets + 4 + 4 * set_index)
    if cov_rel < 0 { return false }
    return font_sfnt_coverage_abs(f, sets + cov_rel, glyph) >= 0
}

pub fn font_sfnt_glyph_props(font_sfnt_t f, u16 glyph):int {
    if f.layout != null && f.layout.initialized && f.layout.data == f.data && f.layout.face_offset == f.face_offset && f.layout.gdef_limit == f.gdef_off + f.gdef_len && f.layout.data_len == f.len {
        var cached = font_mapping_get(f.layout.properties, glyph)
        if cached >= 0 { return cached }
        var props = font_sfnt_read_props(f, glyph)
        font_mapping_set(f.layout.properties, glyph, props)
        return props
    }
    return font_sfnt_read_props(f, glyph)
}

fn font_sfnt_read_props(font_sfnt_t f, u16 glyph):int {
    var cls = font_sfnt_gdef_glyph_class(f, glyph)
    if cls == 1 { return 0x02 }
    if cls == 2 { return 0x04 }
    if cls == 3 {
        var attach = font_sfnt_gdef_mark_attach_class(f, glyph)
        return ((attach & 0xff) << 8) | 0x08
    }
    return 0
}

pub fn font_sfnt_lookup_props(font_sfnt_t f, int lookup_abs):int {
    var flag = font_sfnt_u16(f.data, f.len, lookup_abs + 2)
    if flag < 0 { return 0 }
    var props = flag
    if (flag & 0x10) != 0 {
        var sub_count = font_sfnt_u16(f.data, f.len, lookup_abs + 4)
        if sub_count > 0 {
            var set_index = font_sfnt_u16(f.data, f.len, lookup_abs + 6 + 2 * sub_count)
            if set_index > 0 { props = props | (set_index << 16) }
        }
    }
    return props
}

// Full GPOS pair value records (placement + advance) and mark attachment
// (mark-to-base lookup type 4, mark-to-mark lookup type 6).

// Unicode -> OpenType script/language tags and ScriptList/LangSys-aware
// feature -> lookup selection for GSUB/GPOS.
pub fn font_sfnt_make_tag(string s):u32 {
    var a = 32
    var b = 32
    var c = 32
    var d = 32
    if s.len() > 0 { a = s[0] as int }
    if s.len() > 1 { b = s[1] as int }
    if s.len() > 2 { c = s[2] as int }
    if s.len() > 3 { d = s[3] as int }
    return ((a << 24) | (b << 16) | (c << 8) | d) as u32
}

// Face metrics at the default location for the metrics conversion in
// font_system.x (glyphs.rs compute_metrics and heights through read-fonts;
// font_bounds.x): the line Metrics::h_line picks, the '0' advance from hmtx,
// x/cap from OS/2, else the ink top of 'x'/'H' (glyph 0 when the font lacks
// them, as the charmap answers).
pub fn font_sfnt_face_metrics(font_sfnt_t f):font_system_face_metrics_t {
    var face = font_face_metrics_read(f)
    if !f.ok { return face }
    face.zero_advance = font_sfnt_advance(f, font_sfnt_glyph(f, 48)) as f32
    var none = font_coords_t{}
    if !(face.has_x_height && face.x_height > 0.0) {
        face.has_x_ink = true
        face.x_ink_top = font_bounds_top(f, font_sfnt_glyph(f, 120), none)
    }
    if !(face.has_cap_height && face.cap_height > 0.0) {
        face.has_cap_ink = true
        face.cap_ink_top = font_bounds_top(f, font_sfnt_glyph(f, 72), none)
    }
    return face
}

pub fn font_sfnt_metrics(font_sfnt_t f, f32 size):text_metrics_t {
    return font_system_metrics_from_face(font_sfnt_face_metrics(f), size)
}

// Where the table `tag` lies and its length, (-1, 0) without it.
pub fn font_sfnt_table_bounds(font_sfnt_t sfnt, string tag):(int, int) {
    if !sfnt.ok || sfnt.num_tables <= 0 { return (-1, 0) }
    var i = 0
    for i < sfnt.num_tables {
        var rec = sfnt.face_offset + 12 + 16 * i
        if rec < 0 || rec + 16 > sfnt.len { break }
        var same = true
        var k = 0
        for k < 4 {
            if font_sfnt_u8(sfnt.data, sfnt.len, rec + k) != (tag[k] as int) { same = false }
            k += 1
        }
        if same {
            var off = font_sfnt_u32(sfnt.data, sfnt.len, rec + 8)
            var tlen = font_sfnt_u32(sfnt.data, sfnt.len, rec + 12)
            if off >= 0 && tlen >= 0 && off + tlen <= sfnt.len { return (off, tlen) }
            return (-1, 0)
        }
        i += 1
    }
    return (-1, 0)
}
