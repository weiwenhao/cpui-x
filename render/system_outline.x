mod render

import allocator as ac

// Port of cpui-render/src/text/system_outline.rs off Apple platforms:
// `hvgl`-only fonts are unusable here, so no font ever gets system outlines.

pub fn system_outline_supported():bool { return false }

pub fn system_outline_new(string path, string postscript, font_sfnt_t sfnt):anyptr { return null }

pub fn system_outline_ready(anyptr outlines):bool { return false }

pub fn system_outline_refused(anyptr outlines):bool { return true }

pub type system_ink_t = struct {
    bool ok
    f32 left
    f32 right
}

pub fn system_outline_ink_x(anyptr outlines, u16 glyph):system_ink_t { return system_ink_t{} }

pub type system_coverage_t = struct {
    bool ok
    int left
    int top
    int width
    int height
    vec<u8> data
}

pub fn system_outline_fill(anyptr outlines, u16 glyph, f32 size, f32 dx, f32 slant, f32 squeeze, f32 bold):system_coverage_t {
    return system_coverage_t{}
}

pub fn system_outline_commands(anyptr outlines, u16 glyph, f32 em):vec<outline_command_t> {
    return vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
}

// candidates.rs font_for_char: no system cascade to ask here.
pub fn system_font_for_char(int cp):font_file_t { return font_file_t{} }

// font_path.rs apple: no CoreText here, so no names resolve and no families are listed.
pub fn system_font_resolve(string name):font_file_t { return font_file_t{} }

pub fn system_font_families():vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

pub fn system_fonts_apple():bool { return false }

// glyphs.rs GlyphCache::new: hinting on every platform but Apple's.
pub fn glyph_cache_t.use_platform_hinting(*self) { self.use_hinting() }

// candidates.rs user_languages: not asked for where fontconfig knows them.
pub fn system_languages():vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

pub fn system_outline_advance(anyptr outlines, u16 glyph, f32 em):f32 { return 0.0 }

// font_path.rs FaceMatch: a face of a family with the style it has.
pub type system_face_match_t = struct {
    bool ok
    font_file_t file
    bool bold
    bool italic
}

// font_path.rs resolve_face without CoreText: fontconfig, or file names such as `Family Bold
// Italic`, which this platform does not read here (none is found).
pub fn system_font_resolve_face(string name, bool bold, bool italic):system_face_match_t { return system_face_match_t{} }
