#!target linux
mod font

// Where struct stat of Linux has st_mode and st_uid, u32 each.
#target amd64
const FONT_STAT_MODE = 24
#target amd64
const FONT_STAT_UID = 28

#target arm64, riscv64
const FONT_STAT_MODE = 16
#target arm64, riscv64
const FONT_STAT_UID = 24

const FONT_STAT_SIZE = 48
const FONT_STAT_MTIME = 88

fn font_stat_mode(anyptr st):u32 { return *((st as int + FONT_STAT_MODE) as anyptr as ptr<u32>) }

#linkid madvise
fn font_read_sys_madvise(anyptr addr, u64 len, i32 advice):i32

// Gives back the pages of a mapped file read so far (MADV_DONTNEED); one read again comes from the kernel's cache of the
// file. The kernel maps 64 KB around every byte read, so that looking at the names of a font takes this process a
// megabyte.
fn font_read_forget(anyptr data, int len) {
    font_read_sys_madvise(data, len as u64, 4 as i32)
}
