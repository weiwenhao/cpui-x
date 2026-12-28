#!target windows
mod font

import libc

// The file access of face.rs load elsewhere (Windows): the file is read into memory, its identity being its
// path and length (no modification time is read here, so a file rewritten at the same length is
// taken for the one loaded). cpui maps files on Windows; nothing is mapped here yet.

pub type font_opened_t = struct {
    bool ok
    libc.fileptr file
    font_source_t source
    bool regular
}

fn font_read_open(string path):font_opened_t {
    var file = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if file == (0 as libc.fileptr) { return font_opened_t{} }
    if libc.fseek(file, 0 as i64, libc.SEEK_END) != 0 {
        libc.fclose(file)
        return font_opened_t{}
    }
    var length = libc.ftell(file)
    if length < 0 || libc.fseek(file, 0 as i64, libc.SEEK_SET) != 0 {
        libc.fclose(file)
        return font_opened_t{}
    }
    return font_opened_t{ok: true, file: file, source: font_source_t{path: path, len: length}, regular: true}
}

fn font_read_close(font_opened_t opened) {
    if opened.ok { libc.fclose(opened.file) }
}

fn font_read_data(font_opened_t opened):font_data_t {
    var size = opened.source.len as int
    var bytes = libc.malloc((size + 1) as u64)
    if bytes == null { return font_data_t{} }
    var read = libc.fread(bytes, 1 as u64, size as u64, opened.file)
    if read != size as u64 {
        libc.free(bytes)
        return font_data_t{}
    }
    return font_data_t{ok: true, kind: FONT_DATA_OWNED, bytes: bytes, len: size}
}

fn font_read_unmap(anyptr data, int len) {}

fn font_read_forget(anyptr data, int len) {}

pub fn font_path_is_file(string path):bool {
    var opened = font_read_open(path)
    if !opened.ok { return false }
    font_read_close(opened)
    return true
}
