mod render

// Waiting for another thread without going to sleep, for a moment: waking a sleeping one takes the kernel tens of
// microseconds, longer than most of what a frame hands over.

#target amd64
inst CPU_RELAX() -> {
    // pause
    return [0xf3 as u8, 0x90]
}

#target arm64
inst CPU_RELAX() -> {
    // isb: yield does nothing on most cores
    return [0xd5033fdf as u32]
}

// Looks at the word at `p` up to `times` times, until it is not `value` any more. Whether it changed.
#target amd64, arm64
asm parallel_spin(anyptr p, i64 value, i64 times):i64 {
    i64 left = MOV times
look:
    i64 now = LD [p]
    BNE now, value, changed
    CPU_RELAX
    left = SUB left, 1
    BGT left, 0, look
    RET 0
changed:
    RET 1
}

#target riscv64
fn parallel_spin(anyptr p, int value, int times):int { return 0 }

// Adds one to the word at `p`, which other threads do as well, and returns what it was.
#target amd64
inst FETCH_ADD(amd64.RDI at, amd64.RAX by):(amd64.RAX old) -> {
    // lock xadd [rdi], rax
    return [0xf0 as u8, 0x48, 0x0f, 0xc1, 0x07]
}

#target darwin_arm64
inst FETCH_ADD(reg64 at, reg64 by):(reg64 old) -> {
    // ldaddal by, old, [at]: every Mac has it, other arm64 machines need not
    return [0xf8e00000 | (by.id << 16) | (at.id << 5) | old.id]
}

#target amd64, darwin_arm64
asm parallel_fetch_next(anyptr p):i64 {
    i64 one = 1
    i64 at = FETCH_ADD p, one
    RET at
}

#target linux_arm64, riscv64, windows_arm64
fn parallel_fetch_next(anyptr p):int {
    var next = p as ptr<int>
    parallel_sync_lock(g_pp_sync)
    var at = *next
    *next = at + 1
    parallel_sync_unlock(g_pp_sync)
    return at
}
