mod render

import libc
import allocator as ac

// Port of cpui-render/src/text/system_outline.rs (apple): CoreText supplies the
// outlines of fonts whose glyphs this renderer cannot read, such as PingFang
// since macOS 15, whose glyphs are only in the undocumented `hvgl` table. The
// character map and metrics are still read from the sfnt.
//
// CoreFoundation, CoreGraphics and CoreText are opened with dlopen, so nothing
// links against them; their functions are called through two-word fn values
// {addr, env} built from dlsym addresses.

// Font size at which CoreText outlines are taken as 1 em; near common units per
// em, to keep precision.
const SYSTEM_OUTLINE_SIZE = 1000.0

#linkid dlopen
fn so_dlopen(anyptr path, i32 mode):anyptr
#linkid dlsym
fn so_dlsym(anyptr handle, anyptr name):anyptr

type so_cfn_t = struct {
    anyptr addr
    anyptr env
}

type so_rect_t = struct {
    f64 x
    f64 y
    f64 w
    f64 h
}

type so_affine_t = struct {
    f64 a
    f64 b
    f64 c
    f64 d
    f64 tx
    f64 ty
}

// CGPathElement: the element type, then a pointer to its points.
type so_element_t = struct {
    i32 kind
    anyptr points
}

type so_points_t = struct {
    f64 x0
    f64 y0
    f64 x1
    f64 y1
    f64 x2
    f64 y2
}

type so_url_fn = fn(anyptr, anyptr, i64, u8):anyptr
type so_str_fn = fn(anyptr, anyptr, u32):anyptr
type so_dict_fn = fn(anyptr, anyptr, anyptr, i64, anyptr, anyptr):anyptr
type so_obj_fn = fn(anyptr):anyptr
type so_font_fn = fn(anyptr, f64, anyptr):anyptr
type so_glyphs_fn = fn(anyptr, anyptr, anyptr, i64):u8
type so_path_fn = fn(anyptr, u16, anyptr):anyptr
type so_bool_fn = fn(anyptr):u8
type so_rect_fn = fn(anyptr):so_rect_t
type so_bitmap_fn = fn(anyptr, u64, u64, u64, u64, anyptr, u32):anyptr
type so_ctm_fn = fn(anyptr, f64, f64):void
type so_add_fn = fn(anyptr, anyptr):void
type so_void_fn = fn(anyptr):void
type so_width_fn = fn(anyptr, f64):void
type so_mode_fn = fn(anyptr, i32):void
type so_apply_fn = fn(anyptr, anyptr, anyptr):void

type so_api_t = struct {
    bool tried
    bool ok
    anyptr url_create
    anyptr string_create
    anyptr dict_create
    anyptr key_callbacks
    anyptr value_callbacks
    anyptr release
    anyptr url_attribute
    anyptr name_attribute
    anyptr descriptor_create
    anyptr font_create
    anyptr glyphs_for_characters
    anyptr path_for_glyph
    anyptr path_is_empty
    anyptr path_bounds
    anyptr path_apply
    anyptr bitmap_create
    anyptr translate
    anyptr add_path
    anyptr fill_path
    anyptr line_width
    anyptr line_join
    anyptr draw_path
    anyptr flush
}

so_api_t g_so = so_api_t{}

fn so_sym(anyptr lib, string name, ptr<bool> ok):anyptr {
    if lib == null {
        *ok = false
        return null
    }
    var p = so_dlsym(lib, name.to_cstr() as anyptr)
    if p == null { *ok = false }
    return p
}

fn so_api():bool {
    if g_so.tried { return g_so.ok }
    g_so.tried = true
    // AppKit first, loaded at launch in a Rust binary: a CoreText font made before AppKit bridges
    // CTFont to NSFont keeps a plain CF class, and AppKit's font cache, shared with CoreText's,
    // later hands it to a window, which then throws.
    so_dlopen('/System/Library/Frameworks/AppKit.framework/AppKit'.to_cstr() as anyptr, 2 as i32)
    var cf = so_dlopen('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation'.to_cstr() as anyptr, 2 as i32)
    var cg = so_dlopen('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics'.to_cstr() as anyptr, 2 as i32)
    var ct = so_dlopen('/System/Library/Frameworks/CoreText.framework/CoreText'.to_cstr() as anyptr, 2 as i32)
    var ok = true
    g_so.url_create = so_sym(cf, 'CFURLCreateFromFileSystemRepresentation', &ok)
    g_so.string_create = so_sym(cf, 'CFStringCreateWithCString', &ok)
    g_so.dict_create = so_sym(cf, 'CFDictionaryCreate', &ok)
    g_so.key_callbacks = so_sym(cf, 'kCFTypeDictionaryKeyCallBacks', &ok)
    g_so.value_callbacks = so_sym(cf, 'kCFTypeDictionaryValueCallBacks', &ok)
    g_so.release = so_sym(cf, 'CFRelease', &ok)
    g_so.url_attribute = so_sym(ct, 'kCTFontURLAttribute', &ok)
    g_so.name_attribute = so_sym(ct, 'kCTFontNameAttribute', &ok)
    g_so.descriptor_create = so_sym(ct, 'CTFontDescriptorCreateWithAttributes', &ok)
    g_so.font_create = so_sym(ct, 'CTFontCreateWithFontDescriptor', &ok)
    g_so.glyphs_for_characters = so_sym(ct, 'CTFontGetGlyphsForCharacters', &ok)
    g_so.path_for_glyph = so_sym(ct, 'CTFontCreatePathForGlyph', &ok)
    g_so.path_is_empty = so_sym(cg, 'CGPathIsEmpty', &ok)
    g_so.path_bounds = so_sym(cg, 'CGPathGetPathBoundingBox', &ok)
    g_so.path_apply = so_sym(cg, 'CGPathApply', &ok)
    g_so.bitmap_create = so_sym(cg, 'CGBitmapContextCreate', &ok)
    g_so.translate = so_sym(cg, 'CGContextTranslateCTM', &ok)
    g_so.add_path = so_sym(cg, 'CGContextAddPath', &ok)
    g_so.fill_path = so_sym(cg, 'CGContextFillPath', &ok)
    g_so.line_width = so_sym(cg, 'CGContextSetLineWidth', &ok)
    g_so.line_join = so_sym(cg, 'CGContextSetLineJoin', &ok)
    g_so.draw_path = so_sym(cg, 'CGContextDrawPath', &ok)
    g_so.flush = so_sym(cg, 'CGContextFlush', &ok)
    g_so.ok = ok
    return ok
}

fn so_release(anyptr object) {
    if object == null { return }
    var c = so_cfn_t{addr: g_so.release}
    var f = (&c as anyptr) as so_void_fn
    f(object)
}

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
fn so_create(string path, string postscript):anyptr {
    var c_url = so_cfn_t{addr: g_so.url_create}
    var f_url = (&c_url as anyptr) as so_url_fn
    var url = f_url(null, path.to_cstr() as anyptr, path.len() as i64, 0 as u8)
    if url == null { return null }
    var c_str = so_cfn_t{addr: g_so.string_create}
    var f_str = (&c_str as anyptr) as so_str_fn
    // kCFStringEncodingUTF8
    var name = f_str(null, postscript.to_cstr() as anyptr, 0x08000100 as u32)
    if name == null {
        so_release(url)
        return null
    }
    var keys = vec<anyptr>.alloc(&ac.heap, null, 2)
    var values = vec<anyptr>.alloc(&ac.heap, null, 2)
    keys[0] = *(g_so.url_attribute as ptr<anyptr>)
    keys[1] = *(g_so.name_attribute as ptr<anyptr>)
    values[0] = url
    values[1] = name
    var c_dict = so_cfn_t{addr: g_so.dict_create}
    var f_dict = (&c_dict as anyptr) as so_dict_fn
    var attributes = f_dict(null, &keys[0] as anyptr, &values[0] as anyptr, 2, g_so.key_callbacks, g_so.value_callbacks)
    so_release(url)
    so_release(name)
    if attributes == null { return null }
    var c_desc = so_cfn_t{addr: g_so.descriptor_create}
    var f_desc = (&c_desc as anyptr) as so_obj_fn
    var descriptor = f_desc(attributes)
    so_release(attributes)
    if descriptor == null { return null }
    var c_font = so_cfn_t{addr: g_so.font_create}
    var f_font = (&c_font as anyptr) as so_font_fn
    var font = f_font(descriptor, SYSTEM_OUTLINE_SIZE, null)
    so_release(descriptor)
    return font
}

// The system's glyph for `cp` (BMP), 0 when unmapped.
fn so_glyph(anyptr font, int cp):u16 {
    var units = vec<u16>.alloc(&ac.heap, 0 as u16, 2)
    var glyphs = vec<u16>.alloc(&ac.heap, 0 as u16, 2)
    units[0] = cp as u16
    var c = so_cfn_t{addr: g_so.glyphs_for_characters}
    var f = (&c as anyptr) as so_glyphs_fn
    var mapped = f(font, &units[0] as anyptr, &glyphs[0] as anyptr, 1)
    if mapped == 0 { return 0 }
    return glyphs[0]
}

// The outlines of one font: what CoreText's font is created from, and the font once a glyph is
// asked for. state: 0 not created, 1 created, 2 refused.
type so_outlines_t = struct {
    anyptr font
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

fn so_font_of(anyptr outlines):anyptr {
    if outlines == null { return null }
    var o = outlines as ptr<so_outlines_t>
    if o.state != 0 { return o.font }
    o.state = 2
    if !so_api() { return null }
    var font = so_create(o.path, o.postscript)
    if font == null { return null }
    var p = 0
    for p < 4 {
        var cp = so_probe(p)
        if so_glyph(font, cp) != font_sfnt_glyph(o.sfnt, cp) {
            so_release(font)
            return null
        }
        p += 1
    }
    o.font = font
    o.state = 1
    return font
}

fn so_path(anyptr font, u16 glyph, anyptr transform):anyptr {
    var c = so_cfn_t{addr: g_so.path_for_glyph}
    var f = (&c as anyptr) as so_path_fn
    return f(font, glyph, transform)
}

fn so_empty(anyptr path):bool {
    var c = so_cfn_t{addr: g_so.path_is_empty}
    var f = (&c as anyptr) as so_bool_fn
    return f(path) != 0
}

fn so_bounds(anyptr path):so_rect_t {
    var c = so_cfn_t{addr: g_so.path_bounds}
    var f = (&c as anyptr) as so_rect_fn
    return f(path)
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
    var identity = so_affine_t{a: 1.0, b: 0.0, c: 0.0, d: 1.0, tx: 0.0, ty: 0.0}
    var outline = so_path(font, glyph, &identity as anyptr)
    if outline == null { return system_ink_t{} }
    if so_empty(outline) {
        so_release(outline)
        return system_ink_t{}
    }
    var bounds = so_bounds(outline)
    so_release(outline)
    var left = bounds.x / SYSTEM_OUTLINE_SIZE
    var right = (bounds.x + bounds.w) / SYSTEM_OUTLINE_SIZE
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
    var transform = so_affine_t{a: scale * (squeeze as f64), b: 0.0, c: scale * (slant as f64), d: scale, tx: dx as f64, ty: 0.0}
    var outline = so_path(font, glyph, &transform as anyptr)
    if outline == null { return system_coverage_t{} }
    if so_empty(outline) {
        so_release(outline)
        return system_coverage_t{}
    }
    var bounds = so_bounds(outline)
    // A stroke extends half its width on each side.
    var grow = (bold as f64) / 2.0
    var left = libc.floor(bounds.x - grow)
    var bottom = libc.floor(bounds.y - grow)
    var right = libc.ceil(bounds.x + bounds.w + grow)
    var top = libc.ceil(bounds.y + bounds.h + grow)
    var width = (right - left) as int
    var height = (top - bottom) as int
    if width <= 0 || height <= 0 {
        so_release(outline)
        return system_coverage_t{}
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, width * height)
    var c_bitmap = so_cfn_t{addr: g_so.bitmap_create}
    var f_bitmap = (&c_bitmap as anyptr) as so_bitmap_fn
    // kCGImageAlphaOnly: alpha-only bitmaps take no color space.
    var context = f_bitmap(&data[0] as anyptr, width as u64, height as u64, 8 as u64, width as u64, null, 7 as u32)
    if context == null {
        so_release(outline)
        return system_coverage_t{}
    }
    // The origin is bottom left but memory starts at the top row.
    var c_translate = so_cfn_t{addr: g_so.translate}
    var f_translate = (&c_translate as anyptr) as so_ctm_fn
    f_translate(context, 0.0 - left, 0.0 - bottom)
    var c_add = so_cfn_t{addr: g_so.add_path}
    var f_add = (&c_add as anyptr) as so_add_fn
    f_add(context, outline)
    if bold > 0.0 {
        var c_width = so_cfn_t{addr: g_so.line_width}
        var f_width = (&c_width as anyptr) as so_width_fn
        f_width(context, bold as f64)
        var c_join = so_cfn_t{addr: g_so.line_join}
        var f_join = (&c_join as anyptr) as so_mode_fn
        // kCGLineJoinRound
        f_join(context, 1 as i32)
        var c_draw = so_cfn_t{addr: g_so.draw_path}
        var f_draw = (&c_draw as anyptr) as so_mode_fn
        // kCGPathFillStroke
        f_draw(context, 3 as i32)
    } else {
        var c_fill = so_cfn_t{addr: g_so.fill_path}
        var f_fill = (&c_fill as anyptr) as so_void_fn
        f_fill(context)
    }
    var c_flush = so_cfn_t{addr: g_so.flush}
    var f_flush = (&c_flush as anyptr) as so_void_fn
    f_flush(context)
    so_release(context)
    so_release(outline)
    return system_coverage_t{ok: true, left: left as int, top: top as int, width: width, height: height, data: data}
}

// Receives path elements; CGPathApply calls so_element synchronously. Commands
// past `cmds.len()` are only counted, so nothing allocates in the callback.
type so_sink_t = struct {
    vec<outline_command_t> cmds
    int count
    f32 scale
}

fn so_element(anyptr info, anyptr element):void {
    var sink = info as ptr<so_sink_t>
    var e = element as ptr<so_element_t>
    var kind = e.kind as int
    if kind > 4 { return }
    var at = sink.count
    sink.count += 1
    if at >= sink.cmds.len() { return }
    var s = sink.scale
    if kind == 4 {
        sink.cmds[at] = outline_close()
        return
    }
    var p = e.points as ptr<so_points_t>
    if kind == 0 {
        sink.cmds[at] = outline_move((p.x0 as f32) * s, (p.y0 as f32) * s)
    } else if kind == 1 {
        sink.cmds[at] = outline_line((p.x0 as f32) * s, (p.y0 as f32) * s)
    } else if kind == 2 {
        sink.cmds[at] = outline_quad((p.x0 as f32) * s, (p.y0 as f32) * s, (p.x1 as f32) * s, (p.y1 as f32) * s)
    } else {
        sink.cmds[at] = outline_cubic((p.x0 as f32) * s, (p.y0 as f32) * s, (p.x1 as f32) * s, (p.y1 as f32) * s, (p.x2 as f32) * s, (p.y2 as f32) * s)
    }
}

fn so_apply(anyptr outline, ptr<so_sink_t> sink) {
    var c = so_cfn_t{addr: g_so.path_apply}
    var f = (&c as anyptr) as so_apply_fn
    f(outline, sink as anyptr, libc.to_cfn(so_element as anyptr))
}

// The outline of `glyph` scaled to 1 em = `em`, y up as in the font; empty for
// glyphs without an outline, such as a space.
pub fn system_outline_commands(anyptr outlines, u16 glyph, f32 em):vec<outline_command_t> {
    var font = so_font_of(outlines)
    var outline = null as anyptr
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
    so_release(outline)
    var out = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, sink.count)
    var i = 0
    for i < sink.count {
        out[i] = sink.cmds[i]
        i += 1
    }
    sink.cmds.deinit()
    return out
}

// font_path.rs apple::for_char: CoreText's pick for one character, over every
// installed font (candidates.rs font_for_char).
type so_fc_api_t = struct {
    bool tried
    bool ok
    anyptr descriptor_with_name
    anyptr matching_descriptor
    anyptr string_with_characters
    anyptr for_string
    anyptr copy_descriptor
    anyptr copy_attribute
    anyptr url_path
    anyptr string_get
    anyptr get_type
    anyptr url_type
    anyptr string_type
    // Helvetica at 13 points, the font the cascade starts from.
    anyptr base
}

so_fc_api_t g_so_fc = so_fc_api_t{}

type so_name_size_fn = fn(anyptr, f64):anyptr
type so_obj2_fn = fn(anyptr, anyptr):anyptr
type so_chars_fn = fn(anyptr, anyptr, i64):anyptr
type so_for_string_fn = fn(anyptr, anyptr, i64, i64):anyptr
type so_url_path_fn = fn(anyptr, u8, anyptr, i64):u8
type so_cstring_fn = fn(anyptr, anyptr, i64, u32):u8
type so_type_fn = fn(anyptr):u64
type so_type_id_fn = fn():u64

fn so_fc_api():bool {
    if g_so_fc.tried { return g_so_fc.ok }
    g_so_fc.tried = true
    if !so_api() { return false }
    var cf = so_dlopen('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation'.to_cstr() as anyptr, 2 as i32)
    var ct = so_dlopen('/System/Library/Frameworks/CoreText.framework/CoreText'.to_cstr() as anyptr, 2 as i32)
    var ok = true
    g_so_fc.descriptor_with_name = so_sym(ct, 'CTFontDescriptorCreateWithNameAndSize', &ok)
    g_so_fc.matching_descriptor = so_sym(ct, 'CTFontDescriptorCreateMatchingFontDescriptor', &ok)
    g_so_fc.string_with_characters = so_sym(cf, 'CFStringCreateWithCharacters', &ok)
    g_so_fc.for_string = so_sym(ct, 'CTFontCreateForString', &ok)
    g_so_fc.copy_descriptor = so_sym(ct, 'CTFontCopyFontDescriptor', &ok)
    g_so_fc.copy_attribute = so_sym(ct, 'CTFontDescriptorCopyAttribute', &ok)
    g_so_fc.url_path = so_sym(cf, 'CFURLGetFileSystemRepresentation', &ok)
    g_so_fc.string_get = so_sym(cf, 'CFStringGetCString', &ok)
    g_so_fc.get_type = so_sym(cf, 'CFGetTypeID', &ok)
    g_so_fc.url_type = so_sym(cf, 'CFURLGetTypeID', &ok)
    g_so_fc.string_type = so_sym(cf, 'CFStringGetTypeID', &ok)
    if !ok { return false }
    // apple::lookup("Helvetica"): the descriptor CoreText matches for the
    // name, then a font of it at 13 points.
    var c_str = so_cfn_t{addr: g_so.string_create}
    var f_str = (&c_str as anyptr) as so_str_fn
    var name = f_str(null, 'Helvetica'.to_cstr() as anyptr, 0x08000100 as u32)
    if name == null { return false }
    var c_named = so_cfn_t{addr: g_so_fc.descriptor_with_name}
    var f_named = (&c_named as anyptr) as so_name_size_fn
    var requested = f_named(name, 0.0)
    so_release(name)
    if requested == null { return false }
    var c_match = so_cfn_t{addr: g_so_fc.matching_descriptor}
    var f_match = (&c_match as anyptr) as so_obj2_fn
    var matched = f_match(requested, null)
    so_release(requested)
    if matched == null { return false }
    var c_font = so_cfn_t{addr: g_so.font_create}
    var f_font = (&c_font as anyptr) as so_font_fn
    g_so_fc.base = f_font(matched, 13.0, null)
    so_release(matched)
    if g_so_fc.base == null { return false }
    g_so_fc.ok = true
    return true
}

fn so_type_is(anyptr object, anyptr type_fn):bool {
    var c_get = so_cfn_t{addr: g_so_fc.get_type}
    var f_get = (&c_get as anyptr) as so_type_fn
    var c_id = so_cfn_t{addr: type_fn}
    var f_id = (&c_id as anyptr) as so_type_id_fn
    return f_get(object) == f_id()
}

// apple::font_file: the file and PostScript name of `descriptor`; an empty
// path when either is missing.
fn so_font_file(anyptr descriptor):font_file_t {
    var c_attr = so_cfn_t{addr: g_so_fc.copy_attribute}
    var f_attr = (&c_attr as anyptr) as so_obj2_fn
    var url = f_attr(descriptor, *(g_so.url_attribute as ptr<anyptr>))
    if url == null { return font_file_t{} }
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 4096)
    var got = false
    if so_type_is(url, g_so_fc.url_type) {
        var c_path = so_cfn_t{addr: g_so_fc.url_path}
        var f_path = (&c_path as anyptr) as so_url_path_fn
        got = f_path(url, 1 as u8, &buf[0] as anyptr, buf.len() as i64) != 0
    }
    so_release(url)
    var n = 0
    for got && n < buf.len() && buf[n] != 0 {
        n += 1
    }
    if !got || n == 0 { return font_file_t{} }
    var out = font_file_t{path: string.alloc(&ac.heap, &buf[0] as anyptr, n)}
    var name = f_attr(descriptor, *(g_so.name_attribute as ptr<anyptr>))
    if name != null {
        if so_type_is(name, g_so_fc.string_type) {
            var c_get = so_cfn_t{addr: g_so_fc.string_get}
            var f_get = (&c_get as anyptr) as so_cstring_fn
            buf[0] = 0
            if f_get(name, &buf[0] as anyptr, buf.len() as i64, 0x08000100 as u32) != 0 {
                var m = 0
                for m < buf.len() && buf[m] != 0 {
                    m += 1
                }
                out.has_postscript = true
                out.postscript = string.alloc(&ac.heap, &buf[0] as anyptr, m)
            }
        }
        so_release(name)
    }
    return out
}

// The font CoreText substitutes for `cp`, starting from Helvetica: an empty
// path when it has no file, as the last resort font may not.
pub fn system_font_for_char(int cp):font_file_t {
    if cp < 0 || cp > 0x10ffff || !so_fc_api() { return font_file_t{} }
    var units = vec<u16>.alloc(&ac.heap, 0 as u16, 2)
    var n = 1
    if cp >= 0x10000 {
        var v = cp - 0x10000
        units[0] = (0xd800 + (v >> 10)) as u16
        units[1] = (0xdc00 + (v & 0x3ff)) as u16
        n = 2
    } else {
        units[0] = cp as u16
    }
    var c_chars = so_cfn_t{addr: g_so_fc.string_with_characters}
    var f_chars = (&c_chars as anyptr) as so_chars_fn
    var text = f_chars(null, &units[0] as anyptr, n as i64)
    if text == null { return font_file_t{} }
    var c_for = so_cfn_t{addr: g_so_fc.for_string}
    var f_for = (&c_for as anyptr) as so_for_string_fn
    var font = f_for(g_so_fc.base, text, 0 as i64, n as i64)
    so_release(text)
    if font == null { return font_file_t{} }
    var c_desc = so_cfn_t{addr: g_so_fc.copy_descriptor}
    var f_desc = (&c_desc as anyptr) as so_obj_fn
    var descriptor = f_desc(font)
    so_release(font)
    if descriptor == null { return font_file_t{} }
    var out = so_font_file(descriptor)
    so_release(descriptor)
    return out
}

// font_path.rs apple: CoreText names fonts and lists families.
type so_names_api_t = struct {
    bool tried
    bool ok
    anyptr families
    anyptr array_count
    anyptr array_at
    anyptr advances
}

so_names_api_t g_so_names = so_names_api_t{}

type so_count_fn = fn(anyptr):i64
type so_at_fn = fn(anyptr, i64):anyptr
type so_none_fn = fn():anyptr
type so_advances_fn = fn(anyptr, u32, anyptr, anyptr, i64):f64

fn so_names_api():bool {
    if g_so_names.tried { return g_so_names.ok }
    g_so_names.tried = true
    if !so_fc_api() { return false }
    var cf = so_dlopen('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation'.to_cstr() as anyptr, 2 as i32)
    var ct = so_dlopen('/System/Library/Frameworks/CoreText.framework/CoreText'.to_cstr() as anyptr, 2 as i32)
    var ok = true
    g_so_names.families = so_sym(ct, 'CTFontManagerCopyAvailableFontFamilyNames', &ok)
    g_so_names.array_count = so_sym(cf, 'CFArrayGetCount', &ok)
    g_so_names.array_at = so_sym(cf, 'CFArrayGetValueAtIndex', &ok)
    g_so_names.advances = so_sym(ct, 'CTFontGetAdvancesForGlyphs', &ok)
    g_so_names.ok = ok
    return ok
}

// A CFString as UTF-8; '' when it is not one.
fn so_string(anyptr text):string {
    if text == null || !so_type_is(text, g_so_fc.string_type) { return '' }
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 4096)
    var c_get = so_cfn_t{addr: g_so_fc.string_get}
    var f_get = (&c_get as anyptr) as so_cstring_fn
    if f_get(text, &buf[0] as anyptr, buf.len() as i64, 0x08000100 as u32) == 0 { return '' }
    var n = 0
    for n < buf.len() && buf[n] != 0 {
        n += 1
    }
    return string.alloc(&ac.heap, &buf[0] as anyptr, n)
}

// apple::lookup then apple::font_file (apple::resolve): the file of the descriptor CoreText picks
// for a family (regular face), PostScript or localized name; an empty path when none matches.
// Descriptors are matched because CTFontCreateWithName silently substitutes Helvetica. Reserved
// names starting with `.` count as missing.
pub fn system_font_resolve(string name):font_file_t {
    if name.len() == 0 || name[0] == 46 || !so_fc_api() { return font_file_t{} }
    var c_str = so_cfn_t{addr: g_so.string_create}
    var f_str = (&c_str as anyptr) as so_str_fn
    var requested_name = f_str(null, name.to_cstr() as anyptr, 0x08000100 as u32)
    if requested_name == null { return font_file_t{} }
    var c_named = so_cfn_t{addr: g_so_fc.descriptor_with_name}
    var f_named = (&c_named as anyptr) as so_name_size_fn
    var requested = f_named(requested_name, 0.0)
    so_release(requested_name)
    if requested == null { return font_file_t{} }
    var c_match = so_cfn_t{addr: g_so_fc.matching_descriptor}
    var f_match = (&c_match as anyptr) as so_obj2_fn
    var matched = f_match(requested, null)
    so_release(requested)
    if matched == null { return font_file_t{} }
    var out = so_font_file(matched)
    so_release(matched)
    // font_file: only a file that is there.
    if out.path.len() > 0 && !font_path_is_file(out.path) { return font_file_t{} }
    return out
}

// apple::families: installed family names from CoreText, possibly localized.
pub fn system_font_families():vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    if !so_names_api() { return out }
    var c_list = so_cfn_t{addr: g_so_names.families}
    var f_list = (&c_list as anyptr) as so_none_fn
    var names = f_list()
    if names == null { return out }
    var c_count = so_cfn_t{addr: g_so_names.array_count}
    var f_count = (&c_count as anyptr) as so_count_fn
    var c_at = so_cfn_t{addr: g_so_names.array_at}
    var f_at = (&c_at as anyptr) as so_at_fn
    var count = f_count(names)
    var i = 0 as i64
    for i < count {
        out.push(so_string(f_at(names, i)))
        i += 1
    }
    so_release(names)
    return out
}

// Whether installed fonts are CoreText's (font_list.rs list, font_path.rs resolve_name).
pub fn system_fonts_apple():bool { return true }

// glyphs.rs GlyphCache::new: no hinting on Apple platforms, so nothing here may refer to use_hinting.
pub fn glyph_cache_t.use_platform_hinting(*self) { self.hinting = false }

// candidates.rs user_languages (sys_locale::get_locales): the languages of the system's settings, best first, as tags such
// as `zh-Hans-CN`. AppKit is opened with CoreFoundation: PingFang, the font for most of them, needs it next (so_api), and
// one after the other they take a fifth longer.
pub fn system_languages():vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    so_dlopen('/System/Library/Frameworks/AppKit.framework/AppKit'.to_cstr() as anyptr, 2 as i32)
    var cf = so_dlopen('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation'.to_cstr() as anyptr, 2 as i32)
    var ok = true
    var c_list = so_cfn_t{addr: so_sym(cf, 'CFLocaleCopyPreferredLanguages', &ok)}
    var c_count = so_cfn_t{addr: so_sym(cf, 'CFArrayGetCount', &ok)}
    var c_at = so_cfn_t{addr: so_sym(cf, 'CFArrayGetValueAtIndex', &ok)}
    var c_get = so_cfn_t{addr: so_sym(cf, 'CFStringGetCString', &ok)}
    var c_release = so_cfn_t{addr: so_sym(cf, 'CFRelease', &ok)}
    if !ok { return out }
    var f_list = (&c_list as anyptr) as so_none_fn
    var f_count = (&c_count as anyptr) as so_count_fn
    var f_at = (&c_at as anyptr) as so_at_fn
    var f_get = (&c_get as anyptr) as so_cstring_fn
    var f_release = (&c_release as anyptr) as so_void_fn
    var tags = f_list()
    if tags == null { return out }
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 256)
    var count = f_count(tags)
    var i = 0 as i64
    for i < count {
        if f_get(f_at(tags, i), &buf[0] as anyptr, buf.len() as i64, 0x08000100 as u32) != 0 {
            var n = 0
            for n < buf.len() && buf[n] != 0 {
                n += 1
            }
            out.push(string.alloc(&ac.heap, &buf[0] as anyptr, n))
        }
        i += 1
    }
    f_release(tags)
    return out
}

// system_outline/apple/tests.rs SystemOutlines::advance: CoreText's advance of `glyph`, scaled
// to 1 em = `em`.
pub fn system_outline_advance(anyptr outlines, u16 glyph, f32 em):f32 {
    var font = so_font_of(outlines)
    if font == null || !so_names_api() { return 0.0 }
    var glyphs = vec<u16>.alloc(&ac.heap, glyph, 1)
    var c = so_cfn_t{addr: g_so_names.advances}
    var f = (&c as anyptr) as so_advances_fn
    // kCTFontOrientationHorizontal; null advances: only the total is returned.
    var total = f(font, 1 as u32, &glyphs[0] as anyptr, null, 1)
    return ((total * (em as f64)) / SYSTEM_OUTLINE_SIZE) as f32
}

// font_path.rs FaceMatch: a face of a family with the style it has.
pub type system_face_match_t = struct {
    bool ok
    font_file_t file
    bool bold
    bool italic
}

type so_traits_api_t = struct {
    bool tried
    bool ok
    anyptr copy_with_traits
    anyptr get_traits
}

so_traits_api_t g_so_traits = so_traits_api_t{}

type so_with_traits_fn = fn(anyptr, f64, anyptr, u32, u32):anyptr
type so_get_traits_fn = fn(anyptr):u32

fn so_traits_api():bool {
    if g_so_traits.tried { return g_so_traits.ok }
    g_so_traits.tried = true
    if !so_fc_api() { return false }
    var ct = so_dlopen('/System/Library/Frameworks/CoreText.framework/CoreText'.to_cstr() as anyptr, 2 as i32)
    var ok = true
    g_so_traits.copy_with_traits = so_sym(ct, 'CTFontCreateCopyWithSymbolicTraits', &ok)
    g_so_traits.get_traits = so_sym(ct, 'CTFontGetSymbolicTraits', &ok)
    g_so_traits.ok = ok
    return ok
}

// kCTFontTraitItalic and kCTFontTraitBold.
const SO_TRAIT_ITALIC = 1
const SO_TRAIT_BOLD = 2

fn so_traits(bool bold, bool italic):u32 {
    var t = 0
    if bold { t = t | SO_TRAIT_BOLD }
    if italic { t = t | SO_TRAIT_ITALIC }
    return t as u32
}

// apple::resolve_face: asks for the style within an existing family; without both bold and
// italic, tries bold alone, then italic alone. The result's style is that of the face found.
pub fn system_font_resolve_face(string name, bool bold, bool italic):system_face_match_t {
    if name.len() == 0 || name[0] == 46 || !so_traits_api() { return system_face_match_t{} }
    var c_str = so_cfn_t{addr: g_so.string_create}
    var f_str = (&c_str as anyptr) as so_str_fn
    var requested_name = f_str(null, name.to_cstr() as anyptr, 0x08000100 as u32)
    if requested_name == null { return system_face_match_t{} }
    var c_named = so_cfn_t{addr: g_so_fc.descriptor_with_name}
    var f_named = (&c_named as anyptr) as so_name_size_fn
    var requested = f_named(requested_name, 0.0)
    so_release(requested_name)
    if requested == null { return system_face_match_t{} }
    var c_match = so_cfn_t{addr: g_so_fc.matching_descriptor}
    var f_match = (&c_match as anyptr) as so_obj2_fn
    var matched = f_match(requested, null)
    so_release(requested)
    if matched == null { return system_face_match_t{} }
    var c_font = so_cfn_t{addr: g_so.font_create}
    var f_font = (&c_font as anyptr) as so_font_fn
    var base = f_font(matched, 13.0, null)
    so_release(matched)
    if base == null { return system_face_match_t{} }
    var c_with = so_cfn_t{addr: g_so_traits.copy_with_traits}
    var f_with = (&c_with as anyptr) as so_with_traits_fn
    var font = base
    var tries = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    tries.push(so_traits(bold, italic))
    tries.push(so_traits(bold, false))
    tries.push(so_traits(false, italic))
    var k = 0
    for k < tries.len() {
        var traits = tries[k]
        k += 1
        if traits == (0 as u32) { continue }
        var styled = f_with(base, 0.0, null, traits, traits)
        if styled != null {
            font = styled
            break
        }
    }
    var c_get = so_cfn_t{addr: g_so_traits.get_traits}
    var f_get = (&c_get as anyptr) as so_get_traits_fn
    var got = f_get(font) as int
    var c_desc = so_cfn_t{addr: g_so_fc.copy_descriptor}
    var f_desc = (&c_desc as anyptr) as so_obj_fn
    var descriptor = f_desc(font)
    if font != base { so_release(font) }
    so_release(base)
    if descriptor == null { return system_face_match_t{} }
    var file = so_font_file(descriptor)
    so_release(descriptor)
    if file.path.len() == 0 || !font_path_is_file(file.path) { return system_face_match_t{} }
    return system_face_match_t{ok: true, file: file, bold: (got & SO_TRAIT_BOLD) != 0, italic: (got & SO_TRAIT_ITALIC) != 0}
}
