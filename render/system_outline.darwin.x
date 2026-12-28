mod render

import libc
import allocator as ac
import objc
import objc.core_foundation as cf
import objc.core_graphics as cg
import objc.core_text as ct

// Port of cpui-render/src/text/system_outline.rs (apple): CoreText supplies the
// outlines of fonts whose glyphs this renderer cannot read, such as PingFang
// since macOS 15, whose glyphs are only in the undocumented `hvgl` table. The
// character map and metrics are still read from the sfnt.

// Font size at which CoreText outlines are taken as 1 em; near common units per
// em, to keep precision.
const SYSTEM_OUTLINE_SIZE = 1000.0

bool g_so_opened = false

// AppKit first, loaded at launch in a Rust binary: a CoreText font made before AppKit bridges
// CTFont to NSFont keeps a plain CF class, and AppKit's font cache, shared with CoreText's,
// later hands it to a window, which then throws.
fn so_open():void {
    if g_so_opened { return }
    g_so_opened = true
    objc.load('/System/Library/Frameworks/AppKit.framework/AppKit')
}

// CFRelease does not take null.
fn so_release(anyptr object):void {
    if object != null { cf.cf_release(object) }
}

// The text as a CFString of ours.
fn so_text(string text):cf.cf_string_t {
    return cf.cf_string_create_with_bytes(null, text.ref() as ptr<u8>, text.len(), cf.CF_STRING_ENCODING_UTF8, false)
}

// A CFString as UTF-8; '' when it is not one.
fn so_string(anyptr text):string {
    if text == null || cf.cf_get_type_id(text) != cf.cf_string_get_type_id() { return '' }
    [u8; 4096] buf = []
    if !cf.cf_string_get_c_string(text as cf.cf_string_t, &buf[0] as anyptr as libc.cstr, 4096, cf.CF_STRING_ENCODING_UTF8) { return '' }
    return so_copy(&buf[0])
}

// The text up to its NUL, copied.
fn so_copy(ptr<u8> text):string { return string.alloc(&ac.heap, text as anyptr, libc.strlen(text as anyptr as libc.cstr) as int) }

pub fn system_outline_supported():bool { return true }

// Characters from different ranges for checking glyph IDs.
fn so_probe(int i):int {
    if i == 0 { return 0x61 }
    if i == 1 { return 0x30 }
    if i == 2 { return 0x4e2d }
    return 0x3002
}

// Creates the CoreText font for `postscript` in the file `path`, giving both
// URL and name, at SYSTEM_OUTLINE_SIZE. Null on failure.
fn so_create(string path, string postscript):ct.ct_font_t {
    var url = cf.cf_url_create_from_file_system_representation(null, path.ref() as ptr<u8>, path.len(), false)
    var name = so_text(postscript)
    if url == null || name == null {
        so_release(url as anyptr)
        so_release(name as anyptr)
        return null
    }
    [anyptr; 2] keys = [ct.ct_font_url_attribute() as anyptr, ct.ct_font_name_attribute() as anyptr]
    [anyptr; 2] values = [url as anyptr, name as anyptr]
    var of_keys = cf.cf_type_dictionary_key_call_backs()
    var of_values = cf.cf_type_dictionary_value_call_backs()
    var attributes = cf.cf_dictionary_create(null, &keys[0], &values[0], 2, &of_keys, &of_values)
    cf.cf_release(url as anyptr)
    cf.cf_release(name as anyptr)
    var descriptor = ct.ct_font_descriptor_create_with_attributes(attributes)
    cf.cf_release(attributes as anyptr)
    var font = ct.ct_font_create_with_font_descriptor(descriptor, SYSTEM_OUTLINE_SIZE, null)
    cf.cf_release(descriptor as anyptr)
    return font
}

// The system's glyph for `cp` (BMP), 0 when unmapped.
fn so_glyph(ct.ct_font_t font, int cp):u16 {
    u16 unit = cp as u16
    u16 glyph = 0
    if !ct.ct_font_get_glyphs_for_characters(font, &unit, &glyph, 1) { return 0 }
    return glyph
}

// The outlines of one font: what CoreText's font is created from, and the font once a glyph is
// asked for. state: 0 not created, 1 created, 2 refused.
type so_outlines_t = struct {
    ct.ct_font_t font
    int state
    string path
    string postscript
    font_sfnt_t sfnt
    anyptr next
}

// Every outlines handed out, the last first: the same font is asked of the system once.
anyptr g_so_outlines = null

// Provides outlines for the font `sfnt`, opened from `path`, with PostScript
// name `postscript`. Null without a name, or once the system has refused them. Creating
// from the file avoids another installed copy of the same name.
//
// CoreText's font is created when its first glyph is asked for (system_outline_ready): the
// first one of a process takes about 4 ms and loads AppKit, for a font most windows never show.
pub fn system_outline_new(string path, string postscript, font_sfnt_t sfnt):anyptr {
    if postscript.len() == 0 { return null }
    var at = g_so_outlines
    for at != null {
        var known = at as ptr<so_outlines_t>
        if known.postscript == postscript && known.path == path {
            if known.state == 2 { return null }
            return at
        }
        at = known.next
    }
    var cell = vec<so_outlines_t>.alloc(&ac.heap, so_outlines_t{path: path, postscript: postscript, sfnt: sfnt, next: g_so_outlines}, 1)
    g_so_outlines = &cell[0] as anyptr
    return g_so_outlines
}

// Whether the system has given `outlines`, asking it now if it has not been asked. It has not
// when it does not open the font or when its glyph IDs differ from the font's.
pub fn system_outline_ready(anyptr outlines):bool {
    return so_font_of(outlines) != null
}

// Whether the system was asked for `outlines` and refused.
pub fn system_outline_refused(anyptr outlines):bool {
    if outlines == null { return true }
    var o = outlines as ptr<so_outlines_t>
    return o.state == 2
}

fn so_font_of(anyptr outlines):ct.ct_font_t {
    if outlines == null { return null }
    var o = outlines as ptr<so_outlines_t>
    if o.state != 0 { return o.font }
    o.state = 2
    so_open()
    var font = so_create(o.path, o.postscript)
    if font == null { return null }
    var p = 0
    for p < 4 {
        var cp = so_probe(p)
        if so_glyph(font, cp) != font_sfnt_glyph(o.sfnt, cp) {
            cf.cf_release(font as anyptr)
            return null
        }
        p += 1
    }
    o.font = font
    o.state = 1
    return font
}

// The outline of `glyph` through `transform`; null without one, as for a space.
fn so_path(ct.ct_font_t font, u16 glyph, ptr<cf.cg_affine_transform_t> transform):cg.cg_path_t {
    var path = ct.ct_font_create_path_for_glyph(font, glyph, transform)
    if path != null && cg.cg_path_is_empty(path) {
        cf.cf_release(path as anyptr)
        return null
    }
    return path
}

pub type system_ink_t = struct {
    bool ok
    f32 left
    f32 right
}

// The outline's horizontal extent in em from the pen; ok=false without an
// outline.
pub fn system_outline_ink_x(anyptr outlines, u16 glyph):system_ink_t {
    var font = so_font_of(outlines)
    if font == null { return system_ink_t{} }
    var outline = so_path(font, glyph, null)
    if outline == null { return system_ink_t{} }
    var bounds = cg.cg_path_get_path_bounding_box(outline)
    cf.cf_release(outline as anyptr)
    var left = bounds.origin.x / SYSTEM_OUTLINE_SIZE
    var right = (bounds.origin.x + bounds.size.width) / SYSTEM_OUTLINE_SIZE
    return system_ink_t{ok: true, left: left as f32, right: right as f32}
}

pub type system_coverage_t = struct {
    bool ok
    int left
    int top
    int width
    int height
    vec<u8> data
}

// Fills `glyph` into an 8-bit coverage bitmap, rows top to bottom; ok=false
// without an outline. `size` is in physical pixels, `dx` the subpixel shift,
// `slant` the tangent of the shear angle, `squeeze` the factor on the width
// and `bold` the stroke width in pixels. `top` is the height of the bitmap's
// top edge above the baseline.
pub fn system_outline_fill(anyptr outlines, u16 glyph, f32 size, f32 dx, f32 slant, f32 squeeze, f32 bold):system_coverage_t {
    var font = so_font_of(outlines)
    if font == null { return system_coverage_t{} }
    var scale = (size as f64) / SYSTEM_OUTLINE_SIZE
    // CoreGraphics y points up, so positive slant leans right.
    var transform = cf.cg_affine_transform_t{a: scale * (squeeze as f64), b: 0.0, c: scale * (slant as f64), d: scale, tx: dx as f64, ty: 0.0}
    var outline = so_path(font, glyph, &transform)
    if outline == null { return system_coverage_t{} }
    var bounds = cg.cg_path_get_path_bounding_box(outline)
    // A stroke extends half its width on each side.
    var grow = (bold as f64) / 2.0
    var left = libc.floor(bounds.origin.x - grow)
    var bottom = libc.floor(bounds.origin.y - grow)
    var right = libc.ceil(bounds.origin.x + bounds.size.width + grow)
    var top = libc.ceil(bounds.origin.y + bounds.size.height + grow)
    var width = (right - left) as int
    var height = (top - bottom) as int
    if width <= 0 || height <= 0 {
        cf.cf_release(outline as anyptr)
        return system_coverage_t{}
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, width * height)
    // Alpha-only bitmaps take no color space.
    var context = cg.cg_bitmap_context_create(&data[0] as anyptr, width as u64, height as u64, 8, width as u64, null, cg.CG_IMAGE_ALPHA_ONLY)
    if context == null {
        cf.cf_release(outline as anyptr)
        return system_coverage_t{}
    }
    // The origin is bottom left but memory starts at the top row.
    cg.cg_context_translate_ctm(context, 0.0 - left, 0.0 - bottom)
    cg.cg_context_add_path(context, outline)
    if bold > 0.0 {
        cg.cg_context_set_line_width(context, bold as f64)
        cg.cg_context_set_line_join(context, cg.CG_LINE_JOIN_ROUND)
        cg.cg_context_draw_path(context, cg.CG_PATH_FILL_STROKE)
    } else {
        cg.cg_context_fill_path(context)
    }
    cg.cg_context_flush(context)
    cf.cf_release(context as anyptr)
    cf.cf_release(outline as anyptr)
    return system_coverage_t{ok: true, left: left as int, top: top as int, width: width, height: height, data: data}
}

// Receives path elements; CGPathApply calls so_element synchronously. Commands
// past `cmds.len()` are only counted, so nothing allocates in the callback.
type so_sink_t = struct {
    vec<outline_command_t> cmds
    int count
    f32 scale
}

fn so_element(anyptr info, ptr<cg.cg_path_element_t> e):void {
    var sink = info as ptr<so_sink_t>
    var at = sink.count
    sink.count += 1
    if at >= sink.cmds.len() { return }
    var s = sink.scale
    if e.type_ == cg.CG_PATH_ELEMENT_CLOSE_SUBPATH {
        sink.cmds[at] = outline_close()
        return
    }
    var p = e.points as anyptr as ptr<[objc.point_t; 3]>
    if e.type_ == cg.CG_PATH_ELEMENT_MOVE_TO_POINT {
        sink.cmds[at] = outline_move((p[0].x as f32) * s, (p[0].y as f32) * s)
    } else if e.type_ == cg.CG_PATH_ELEMENT_ADD_LINE_TO_POINT {
        sink.cmds[at] = outline_line((p[0].x as f32) * s, (p[0].y as f32) * s)
    } else if e.type_ == cg.CG_PATH_ELEMENT_ADD_QUAD_CURVE_TO_POINT {
        sink.cmds[at] = outline_quad((p[0].x as f32) * s, (p[0].y as f32) * s, (p[1].x as f32) * s, (p[1].y as f32) * s)
    } else {
        sink.cmds[at] = outline_cubic((p[0].x as f32) * s, (p[0].y as f32) * s, (p[1].x as f32) * s, (p[1].y as f32) * s, (p[2].x as f32) * s, (p[2].y as f32) * s)
    }
}

fn so_apply(cg.cg_path_t outline, ptr<so_sink_t> sink):void { cg.cg_path_apply(outline, sink as anyptr, libc.to_cfn(so_element as anyptr)) }

// The outline of `glyph` scaled to 1 em = `em`, y up as in the font; empty for
// glyphs without an outline, such as a space.
pub fn system_outline_commands(anyptr outlines, u16 glyph, f32 em):vec<outline_command_t> {
    var font = so_font_of(outlines)
    cg.cg_path_t outline = null
    if font != null { outline = so_path(font, glyph, null) }
    if outline == null { return vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0) }
    var sink = so_sink_t{cmds: vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 64), count: 0, scale: em / (SYSTEM_OUTLINE_SIZE as f32)}
    so_apply(outline, &sink)
    if sink.count > sink.cmds.len() {
        sink.cmds.deinit()
        sink.cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, sink.count)
        sink.count = 0
        so_apply(outline, &sink)
    }
    cf.cf_release(outline as anyptr)
    var out = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, sink.count)
    var i = 0
    for i < sink.count {
        out[i] = sink.cmds[i]
        i += 1
    }
    sink.cmds.deinit()
    return out
}

// Helvetica at 13 points, the font the cascade starts from.
ct.ct_font_t g_so_base = null

// apple::lookup: the descriptor CoreText matches for a family, PostScript or localized name; null when none does.
fn so_lookup(string name):ct.ct_font_descriptor_t {
    so_open()
    var text = so_text(name)
    if text == null { return null }
    var requested = ct.ct_font_descriptor_create_with_name_and_size(text, 0.0)
    cf.cf_release(text as anyptr)
    var matched = ct.ct_font_descriptor_create_matching_font_descriptor(requested, null)
    cf.cf_release(requested as anyptr)
    return matched
}

// apple::font_file: the file and PostScript name of `descriptor`, which is released; an empty
// path when either is missing.
fn so_font_file(ct.ct_font_descriptor_t descriptor):font_file_t {
    var out = font_file_t{}
    var url = ct.ct_font_descriptor_copy_attribute(descriptor, ct.ct_font_url_attribute())
    if url != null && cf.cf_get_type_id(url) == cf.cf_url_get_type_id() {
        [u8; 4096] buf = []
        if cf.cf_url_get_file_system_representation(url as cf.cf_url_t, true, &buf[0], 4096) { out.path = so_copy(&buf[0]) }
    }
    so_release(url)
    if out.path.len() > 0 {
        var name = ct.ct_font_descriptor_copy_attribute(descriptor, ct.ct_font_name_attribute())
        out.postscript = so_string(name)
        out.has_postscript = out.postscript.len() > 0
        so_release(name)
    }
    cf.cf_release(descriptor as anyptr)
    return out
}

// font_path.rs apple::for_char, CoreText's pick for one character over every installed font
// (candidates.rs font_for_char): the font it substitutes for `cp`, starting from Helvetica; an
// empty path when it has no file, as the last resort font may not.
pub fn system_font_for_char(int cp):font_file_t {
    if cp < 0 || cp > 0x10ffff { return font_file_t{} }
    if g_so_base == null {
        var matched = so_lookup('Helvetica')
        if matched == null { return font_file_t{} }
        g_so_base = ct.ct_font_create_with_font_descriptor(matched, 13.0, null)
        cf.cf_release(matched as anyptr)
    }
    [u16; 2] units = [cp as u16, 0]
    var n = 1
    if cp >= 0x10000 {
        var v = cp - 0x10000
        units[0] = (0xd800 + (v >> 10)) as u16
        units[1] = (0xdc00 + (v & 0x3ff)) as u16
        n = 2
    }
    var text = cf.cf_string_create_with_characters(null, &units[0], n)
    var font = ct.ct_font_create_for_string(g_so_base, text, cf.cf_range_t{location: 0, length: n})
    cf.cf_release(text as anyptr)
    if font == null { return font_file_t{} }
    var descriptor = ct.ct_font_copy_font_descriptor(font)
    cf.cf_release(font as anyptr)
    return so_font_file(descriptor)
}

// apple::lookup then apple::font_file (apple::resolve): the file of the descriptor CoreText picks
// for a name (regular face); an empty path when none matches. Descriptors are matched because
// CTFontCreateWithName silently substitutes Helvetica. Reserved names starting with `.` count as
// missing.
pub fn system_font_resolve(string name):font_file_t {
    if name.len() == 0 || name[0] == 46 { return font_file_t{} }
    var matched = so_lookup(name)
    if matched == null { return font_file_t{} }
    var out = so_font_file(matched)
    // font_file: only a file that is there.
    if out.path.len() > 0 && !font_path_is_file(out.path) { return font_file_t{} }
    return out
}

// The texts of a list, which is released.
fn so_strings(cf.cf_array_t list):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    if list == null { return out }
    var count = cf.cf_array_get_count(list)
    var i = 0
    for i < count {
        out.push(so_string(cf.cf_array_get_value_at_index(list, i)))
        i += 1
    }
    cf.cf_release(list as anyptr)
    return out
}

// apple::families: installed family names from CoreText, possibly localized.
pub fn system_font_families():vec<string> {
    so_open()
    return so_strings(ct.ct_font_manager_copy_available_font_family_names())
}

// Whether installed fonts are CoreText's (font_list.rs list, font_path.rs resolve_name).
pub fn system_fonts_apple():bool { return true }

// glyphs.rs GlyphCache::new: no hinting on Apple platforms, so nothing here may refer to use_hinting.
pub fn glyph_cache_t.use_platform_hinting(*self) { self.hinting = false }

// candidates.rs user_languages (sys_locale::get_locales): the languages of the system's settings, best first, as tags such
// as `zh-Hans-CN`. AppKit is opened with CoreFoundation: PingFang, the font for most of them, needs it next, and one after
// the other they take a fifth longer.
pub fn system_languages():vec<string> {
    so_open()
    return so_strings(cf.cf_locale_copy_preferred_languages())
}

// system_outline/apple/tests.rs SystemOutlines::advance: CoreText's advance of `glyph`, scaled
// to 1 em = `em`.
pub fn system_outline_advance(anyptr outlines, u16 glyph, f32 em):f32 {
    var font = so_font_of(outlines)
    if font == null { return 0.0 }
    // Without a place for the advance of each only the total is returned.
    var total = ct.ct_font_get_advances_for_glyphs(font, ct.CT_FONT_ORIENTATION_HORIZONTAL, &glyph, null, 1)
    return ((total * (em as f64)) / SYSTEM_OUTLINE_SIZE) as f32
}

// font_path.rs FaceMatch: a face of a family with the style it has.
pub type system_face_match_t = struct {
    bool ok
    font_file_t file
    bool bold
    bool italic
}

fn so_traits(bool bold, bool italic):ct.ct_font_symbolic_traits_t {
    ct.ct_font_symbolic_traits_t t = 0
    if bold { t = t | ct.CT_FONT_TRAIT_BOLD }
    if italic { t = t | ct.CT_FONT_TRAIT_ITALIC }
    return t
}

// apple::resolve_face: asks for the style within an existing family; without both bold and
// italic, tries bold alone, then italic alone. The result's style is that of the face found.
pub fn system_font_resolve_face(string name, bool bold, bool italic):system_face_match_t {
    if name.len() == 0 || name[0] == 46 { return system_face_match_t{} }
    var matched = so_lookup(name)
    if matched == null { return system_face_match_t{} }
    var base = ct.ct_font_create_with_font_descriptor(matched, 13.0, null)
    cf.cf_release(matched as anyptr)
    var font = base
    [ct.ct_font_symbolic_traits_t; 3] tries = [so_traits(bold, italic), so_traits(bold, false), so_traits(false, italic)]
    var k = 0
    for k < 3 {
        var traits = tries[k]
        k += 1
        if traits == 0 { continue }
        var styled = ct.ct_font_create_copy_with_symbolic_traits(base, 0.0, null, traits, traits)
        if styled != null {
            font = styled
            break
        }
    }
    var got = ct.ct_font_get_symbolic_traits(font)
    var descriptor = ct.ct_font_copy_font_descriptor(font)
    if font != base { cf.cf_release(font as anyptr) }
    cf.cf_release(base as anyptr)
    var file = so_font_file(descriptor)
    if file.path.len() == 0 || !font_path_is_file(file.path) { return system_face_match_t{} }
    return system_face_match_t{ok: true, file: file, bold: (got & ct.CT_FONT_TRAIT_BOLD) != 0, italic: (got & ct.CT_FONT_TRAIT_ITALIC) != 0}
}
