#!target darwin
mod render

import libc

// Mirrored memory on macOS: the second half of the allocation is remapped onto the first (mach_vm_remap).
#linkid task_self_trap
fn mirror_task():u32
#linkid mach_vm_allocate
fn mirror_vm_allocate(u32 task, ptr<u64> address, u64 size, i32 flags):i32
#linkid mach_vm_deallocate
fn mirror_vm_deallocate(u32 task, u64 address, u64 size):i32
#linkid mach_vm_purgable_control
fn mirror_vm_purgable(u32 task, u64 address, i32 control, ptr<i32> state):i32
#linkid mach_vm_remap
fn mirror_vm_remap(u32 target, ptr<u64> address, u64 size, u64 mask, i32 flags, u32 source, u64 from, i32 copy, ptr<i32> now, ptr<i32> max, u32 inherit):i32

// VM_FLAGS_ANYWHERE
const MIRROR_VM_FLAGS_NEW = 1
// VM_FLAGS_FIXED | VM_FLAGS_OVERWRITE
const MIRROR_VM_FLAGS_OVER = 16384
// The same and VM_FLAGS_PURGABLE. Purgeable memory, which stays as long as nobody marks it volatile, is accounted by what
// there is of it. Other memory counts in the process's footprint once for each place it is mapped at: twice here.
const MIRROR_VM_FLAGS_PIXELS = 16386
// VM_PURGABLE_SET_STATE; VM_PURGABLE_NONVOLATILE, VM_PURGABLE_VOLATILE, VM_PURGABLE_EMPTY
const MIRROR_VM_SET_STATE = 0
const MIRROR_VM_KEEP = 0
const MIRROR_VM_VOLATILE = 1
const MIRROR_VM_EMPTY = 2
// VM_INHERIT_NONE
const MIRROR_VM_INHERIT_NONE = 2

pub fn mirror_page():int { return libc.getpagesize() as int }

// `size` is a multiple of the page size. Null when the kernel refuses.
pub fn mirror_map(int size):anyptr {
    var task = mirror_task()
    u64 base = 0
    if mirror_vm_allocate(task, &base, (size * 2) as u64, MIRROR_VM_FLAGS_NEW as i32) != 0 { return null }
    // Memory of its own size, not half of what is reserved: only a whole object can be marked.
    var first = base
    if mirror_vm_allocate(task, &first, size as u64, MIRROR_VM_FLAGS_PIXELS as i32) != 0 {
        mirror_vm_deallocate(task, base, (size * 2) as u64)
        return null
    }
    var second = base + (size as u64)
    i32 now = 0
    i32 max = 0
    var rc = mirror_vm_remap(task, &second, size as u64, 0, MIRROR_VM_FLAGS_OVER as i32, task, base, 0, &now, &max, MIRROR_VM_INHERIT_NONE as u32)
    if rc != 0 || second != base + (size as u64) {
        mirror_vm_deallocate(task, base, (size * 2) as u64)
        return null
    }
    return base as anyptr
}

const MIRROR_GIVES = true

// Lets the system take the memory when it needs some; until it does, the bytes stay. False when it cannot be marked.
pub fn mirror_give(anyptr base):bool {
    i32 state = MIRROR_VM_VOLATILE as i32
    return mirror_vm_purgable(mirror_task(), base as u64, MIRROR_VM_SET_STATE as i32, &state) == 0
}

// The end of that. False when the bytes were taken: they are zero now.
pub fn mirror_take(anyptr base):bool {
    i32 state = MIRROR_VM_KEEP as i32
    if mirror_vm_purgable(mirror_task(), base as u64, MIRROR_VM_SET_STATE as i32, &state) != 0 { return false }
    return state != MIRROR_VM_EMPTY
}

pub fn mirror_unmap(anyptr base, int size):void {
    mirror_vm_deallocate(mirror_task(), base as u64, (size * 2) as u64)
}
