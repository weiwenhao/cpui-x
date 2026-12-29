mod font

import allocator as ac
import libc

// Port of face.rs load, read, modifiable and is_modifiable, with LOADED: font file contents in
// use, shared across weights, sizes and windows. An unchanged file already in use yields the same
// copy; a file that changed (another length or modification time) is loaded anew. The contents
// are freed with their last reference (font_data_release, Arc's drop). The platform part (stat,
// map, read) is in font_read*.x.
//
// Fonts given as bytes (FontSpec::Bytes, face.rs built_in) are kept by the catalog under
// `embedded:` keys (font_catalog_t.add_bytes), not here.

pub const FONT_DATA_MAPPED = 0
pub const FONT_DATA_OWNED = 1

// FontData behind its Arc: the bytes, how they are held, and the strong references.
pub type font_data_t = struct {
    bool ok
    int kind
    anyptr bytes
    int len
    int refs
}

// face.rs Source: the identity of a font file's contents.
pub type font_source_t = struct {
    string path
    i64 len
    i64 modified_s
    i64 modified_ns
}

fn font_source_t.same(self, font_source_t other):bool {
    return self.path == other.path && self.len == other.len && self.modified_s == other.modified_s && self.modified_ns == other.modified_ns
}

// One LOADED entry: the source and its contents, held weakly (refs 0 once dropped).
type font_loaded_t = struct {
    font_source_t source
    ptr<font_data_t> data
}

type font_load_state_t = struct {
    bool ready
    vec<font_loaded_t> loaded
}

var font_load_state = font_load_state_t{}

fn font_load_ready() {
    if !font_load_state.ready {
        font_load_state.loaded = vec<font_loaded_t>.alloc(&ac.heap, font_loaded_t{}, 0)
        font_load_state.ready = true
    }
}

// face.rs is_modifiable: whether a file may be modified while in use. True if the current user
// owns it, or group or others can write (S_IWGRP | S_IWOTH). Files of root or another account
// count as stable; running as root, non-root files count as modifiable.
pub fn font_is_modifiable(u32 owner, u32 mode, u32 user):bool {
    var by_owner = owner != 0 && (owner == user || user == 0)
    return by_owner || (mode & 0x12) != 0
}

// The contents in use for `source` (in_use), or null.
fn font_load_in_use(font_source_t source):ptr<font_data_t> {
    font_load_ready()
    for var i = 0; i < font_load_state.loaded.len(); i += 1 {
        var entry = font_load_state.loaded[i]
        if entry.source.same(source) && entry.data.refs > 0 { return entry.data }
    }
    return null
}

// face.rs load: the contents of the font file `path`, or null if unreadable. Each non-null
// result is one reference, given back with font_data_release.
pub fn font_load(string path):ptr<font_data_t> {
    var opened = font_read_open(path)
    if !opened.ok { return null }
    var known = font_load_in_use(opened.source)
    if known != null {
        font_read_close(opened)
        known.refs += 1
        return known
    }
    var read = font_read_data(opened)
    font_read_close(opened)
    if !read.ok { return null }
    read.refs = 1
    var cell = vec<font_data_t>.alloc(&ac.heap, read, 1)
    ptr<font_data_t> data = &cell[0]
    // Dead entries go on the next load.
    font_load_ready()
    var kept = vec<font_loaded_t>.alloc(&ac.heap, font_loaded_t{}, 0)
    for var i = 0; i < font_load_state.loaded.len(); i += 1 {
        var entry = font_load_state.loaded[i]
        if entry.data.refs > 0 { kept.push(entry) } else { entry.source.path.deinit() }
    }
    // The caller may free its path.
    opened.source.path = font_str_copy(path)
    kept.push(font_loaded_t{source: opened.source, data: data})
    font_load_state.loaded.deinit()
    font_load_state.loaded = kept
    return data
}

// Drops one reference to `data`; the last frees the contents (unmapped or freed).
pub fn font_data_release(ptr<font_data_t> data) {
    if data == null || data.refs <= 0 { return }
    data.refs -= 1
    if data.refs > 0 { return }
    if data.kind == FONT_DATA_MAPPED {
        font_read_unmap(data.bytes, data.len)
    } else {
        libc.free(data.bytes)
    }
    data.bytes = null
}

// Gives back the memory of the mapped font file whose contents are at `bytes`, which was only looked at.
fn font_load_forget(anyptr bytes) {
    font_load_ready()
    for var i = 0; i < font_load_state.loaded.len(); i += 1 {
        var data = font_load_state.loaded[i].data
        if data.refs > 0 && data.kind == FONT_DATA_MAPPED && data.bytes == bytes { font_read_forget(bytes, data.len) }
    }
}

// LOADED entries of `path` whose contents are still in use (what face.rs tests count).
pub fn font_loaded_live(string path):int {
    font_load_ready()
    var n = 0
    for var i = 0; i < font_load_state.loaded.len(); i += 1 {
        var entry = font_load_state.loaded[i]
        if entry.source.path == path && entry.data.refs > 0 { n += 1 }
    }
    return n
}

// Fonts::load's file loading, for the catalog: adds every face of the font file at `path`, once.
// The catalog keeps its reference to the contents for as long as the process runs.
pub fn font_catalog_t.load_file(*self, string path):void {
    if path.len() == 0 || font_catalog_find_path(*self, path) >= 0 { return }
    var data = font_load(path)
    if data == null { return }
    var first = self.add_mapped(path, data.bytes, data.len, 0 as u32)
    if first < 0 {
        font_data_release(data)
        return
    }
    var count = self.entries[first].face_count
    self.reserve(count - 1)
    for var face = 1; face < count; face += 1 {
        self.add_mapped(path, data.bytes, data.len, face as u32)
    }
    // Of a collection's ten faces one is used, or none.
    if count > 1 { font_load_forget(data.bytes) }
}
