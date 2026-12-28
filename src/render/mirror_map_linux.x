#!target linux
mod render

import libc

// Mirrored memory on Linux: a memfd mapped twice, side by side, over a reserved range.
const MIRROR_PROT_RW = 3
const MIRROR_MAP_SHARED = 1
const MIRROR_MAP_FIXED = 16
// MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE
const MIRROR_MAP_RESERVE = 16418
const MIRROR_HUGEPAGE = 14
const MIRROR_HUGE = 2097152

#linkid mmap
fn mirror_mmap(anyptr addr, u64 len, i32 prot, i32 flags, i32 fd, i64 off):anyptr
#linkid munmap
fn mirror_munmap(anyptr addr, u64 len):i32
#linkid madvise
fn mirror_madvise(anyptr addr, u64 len, i32 advice):i32
#linkid memfd_create
fn mirror_memfd_create(anyptr name, u32 flags):i32

pub fn mirror_page():int { return libc.getpagesize() as int }

// `size` is a multiple of the page size. Null when the kernel refuses.
pub fn mirror_map(int size):anyptr {
    [u8; 5] name = [99, 112, 117, 105, 0]
    var fd = mirror_memfd_create(&name[0] as anyptr, 1)
    if fd < 0 { return null }
    var failed = -1
    if libc.ftruncate(fd, size as i64) != 0 {
        libc.close(fd)
        return null
    }
    // Room for the start to lie where a large page can: the first frame then writes to three pages of 2 MB and a few
    // hundred small ones, not to two thousand of them, each of which the kernel hands out and clears on its own.
    var spare = 0
    if size >= MIRROR_HUGE * 2 { spare = MIRROR_HUGE }
    var room = mirror_mmap(null, (size * 2 + spare) as u64, 0, MIRROR_MAP_RESERVE as i32, -1 as i32, 0)
    if room as int == failed {
        libc.close(fd)
        return null
    }
    var base = room
    if spare > 0 {
        base = ((room as int + spare - 1) / spare * spare) as anyptr
        var before = base as int - room as int
        if before > 0 { mirror_munmap(room, before as u64) }
        if spare > before { mirror_munmap((base as int + size * 2) as anyptr, (spare - before) as u64) }
    }
    var second = (base as int + size) as anyptr
    var shared = (MIRROR_MAP_SHARED | MIRROR_MAP_FIXED) as i32
    var a = mirror_mmap(base, size as u64, MIRROR_PROT_RW as i32, shared, fd, 0)
    var b = mirror_mmap(second, size as u64, MIRROR_PROT_RW as i32, shared, fd, 0)
    libc.close(fd)
    if a as int == failed || b as int == failed {
        mirror_munmap(base, (size * 2) as u64)
        return null
    }
    if spare > 0 { mirror_madvise(base, size as u64, MIRROR_HUGEPAGE as i32) }
    return base
}

pub fn mirror_unmap(anyptr base, int size):void {
    mirror_munmap(base, (size * 2) as u64)
}

// See mirror_map_darwin.x: here the memory stays.
const MIRROR_GIVES = false
pub fn mirror_give(anyptr base):bool { return false }
pub fn mirror_take(anyptr base):bool { return true }
