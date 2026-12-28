#!target linux
mod font

import allocator as ac
import libc

// The file access of face.rs load on Linux (Unix): the identity of a font file (Source: path,
// length, modification time), then its contents, mapped read-only when the current user cannot
// modify the file and read into memory otherwise. A font of ten thousand characters is 20 MB, and
// opening one reads its tables only: mapped, the rest of it is never in memory.

#linkid open
fn font_read_sys_open(anyptr path, i32 flags):i32
#linkid close
fn font_read_sys_close(i32 fd):i32
#linkid fstat
fn font_read_sys_fstat(i32 fd, anyptr st):i32
#linkid read
fn font_read_sys_read(i32 fd, anyptr buf, u64 n):i64

// An open font file: its descriptor and metadata.
pub type font_opened_t = struct {
    bool ok
    i32 fd
    font_source_t source
    u32 owner
    u32 mode
    // S_IFREG: a regular file (Path::is_file).
    bool regular
}

// File::open and File::metadata. struct stat: st_size i64 at 48, st_mtim at 88 on every 64-bit
// Linux, st_mode and st_uid where font_stat*.x says; 144 bytes at most.
fn font_read_open(string path):font_opened_t {
    var fd = font_read_sys_open(path.to_cstr() as anyptr, 0 as i32)
    if fd < 0 { return font_opened_t{} }
    var st = vec<u8>.alloc(&ac.heap, 0 as u8, 144)
    if font_read_sys_fstat(fd, &st[0] as anyptr) != 0 {
        font_read_sys_close(fd)
        st.deinit()
        return font_opened_t{}
    }
    var mode = *(&st[FONT_STAT_MODE] as anyptr as ptr<u32>)
    var owner = *(&st[FONT_STAT_UID] as anyptr as ptr<u32>)
    var mtime_s = *(&st[88] as anyptr as ptr<i64>)
    var mtime_ns = *(&st[96] as anyptr as ptr<i64>)
    var size = *(&st[48] as anyptr as ptr<i64>)
    st.deinit()
    return font_opened_t{
        ok: true,
        fd: fd,
        source: font_source_t{path: path, len: size, modified_s: mtime_s, modified_ns: mtime_ns},
        owner: owner,
        mode: mode,
        regular: (mode & 0xf000) == 0x8000,
    }
}

fn font_read_close(font_opened_t opened) {
    if opened.ok { font_read_sys_close(opened.fd) }
}

// face.rs read: the contents of an open file, read into memory when the current user may modify
// it (modifiable) and mapped otherwise; ok false on failure.
fn font_read_data(font_opened_t opened):font_data_t {
    var size = opened.source.len as int
    if !opened.regular { return font_data_t{} }
    if font_is_modifiable(opened.owner, opened.mode, libc.geteuid()) {
        // read_to_end: an empty file reads as no bytes.
        var bytes = libc.malloc((size + 1) as u64)
        if bytes == null { return font_data_t{} }
        var done = 0
        for done < size {
            var got = font_read_sys_read(opened.fd, (bytes as int + done) as anyptr, (size - done) as u64)
            if got < 0 {
                libc.free(bytes)
                return font_data_t{}
            }
            if got == 0 { break }
            done += got as int
        }
        return font_data_t{ok: true, kind: FONT_DATA_OWNED, bytes: bytes, len: done}
    }
    // memmap2::Mmap::map: PROT_READ, MAP_PRIVATE; an empty file cannot be mapped.
    if size <= 0 { return font_data_t{} }
    var data = libc.mmap(null, size, 1, 2, opened.fd as int, 0)
    if data == null || (data as int) == -1 { return font_data_t{} }
    return font_data_t{ok: true, kind: FONT_DATA_MAPPED, bytes: data, len: size}
}

fn font_read_unmap(anyptr data, int len) {
    libc.munmap(data, len)
}

#linkid madvise
fn font_read_sys_madvise(anyptr addr, u64 len, i32 advice):i32

// Gives back the pages of a mapped file read so far (MADV_DONTNEED); one read again comes from the kernel's cache of the
// file. The kernel maps 64 KB around every byte read, so that looking at the names of a font takes this process a
// megabyte.
fn font_read_forget(anyptr data, int len) {
    font_read_sys_madvise(data, len as u64, 4 as i32)
}

// Path::is_file.
pub fn font_path_is_file(string path):bool {
    var opened = font_read_open(path)
    if !opened.ok { return false }
    font_read_close(opened)
    return opened.regular
}
