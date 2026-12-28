mod render

// Port of cpui-render/src/text/font_path.rs value types FontSpec/FontError/FontFile.
// Paths/names are Nax string views; files are resolved by the platform layer later.

pub const FONT_SPEC_NAME = 0
pub const FONT_SPEC_PATH = 1
pub const FONT_SPEC_BYTES = 2
pub const FONT_SPEC_GENERIC = 3

pub type font_spec_t = struct {
    int kind
    string name
    anyptr bytes
    int bytes_len
    int generic
}

pub fn font_spec_name(string name):font_spec_t { return font_spec_t{kind: FONT_SPEC_NAME, name: name} }
pub fn font_spec_path(string path):font_spec_t { return font_spec_t{kind: FONT_SPEC_PATH, name: path} }
pub fn font_spec_bytes(anyptr bytes, int len):font_spec_t { return font_spec_t{kind: FONT_SPEC_BYTES, bytes: bytes, bytes_len: len} }
pub fn font_spec_generic(int generic):font_spec_t { return font_spec_t{kind: FONT_SPEC_GENERIC, generic: generic} }

pub const FONT_ERROR_NOT_FOUND = 0
pub const FONT_ERROR_UNSUPPORTED = 1

pub type font_file_t = struct {
    string path
    bool has_postscript
    string postscript
    bool has_index
    u32 index
}

pub fn font_file_first(string path):font_file_t {
    return font_file_t{path: path}
}
