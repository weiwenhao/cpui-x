#!target windows
mod render

[u64; 1] g_parallel_init_lock = [0]
[u64; 1] g_parallel_job_lock = [0]

#linkid AcquireSRWLockExclusive
fn win_acquire_pool_lock(anyptr lock):void
#linkid ReleaseSRWLockExclusive
fn win_release_pool_lock(anyptr lock):void
#linkid TryAcquireSRWLockExclusive
fn win_try_pool_lock(anyptr lock):i32

pub fn parallel_pool_init_lock():void { win_acquire_pool_lock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_init_unlock():void { win_release_pool_lock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_job_try_lock():bool { return win_try_pool_lock(&g_parallel_job_lock[0] as anyptr) != 0 }
pub fn parallel_pool_job_unlock():void { win_release_pool_lock(&g_parallel_job_lock[0] as anyptr) }

// Nax x-mode FFI into Win32 kernel32 (linked by default in the Nax Windows
// sysroot). CreateThread's start routine has C ABI and receives one pointer;
// libc.to_cfn converts a Nax function value to the callable address.
#linkid CreateThread
fn win_create_thread(anyptr attrs, int stack_size, anyptr start, anyptr param, u32 flags, ptr<u32> id):anyptr
#linkid WaitForSingleObject
fn win_wait_for_single_object(anyptr handle, u32 ms):u32
#linkid CloseHandle
fn win_close_handle(anyptr handle):i32

pub fn parallel_threads_available():bool { return true }
pub fn parallel_threads_count():int { return 4 }

// Called by a new thread first.
pub fn parallel_thread_begin():void {}

pub fn parallel_thread_spawn(anyptr start_routine, anyptr arg):u64 {
    var id = 0 as u32
    var h = win_create_thread(null, 0, start_routine, arg, 0 as u32, &id)
    if h == null { return 0 as u64 }
    return h as int as u64
}

pub fn parallel_thread_join(u64 thread):bool {
    if thread == 0 as u64 { return false }
    var h = thread as int as anyptr
    var wait = win_wait_for_single_object(h, 0xFFFFFFFF as u32)
    win_close_handle(h)
    return wait == 0 as u32
}

// Persistent-pool synchronization: zeroed 256-byte block = SRWLOCK at 0,
// CONDITION_VARIABLE job at 16, CONDITION_VARIABLE done at 32.
#linkid InitializeSRWLock
fn win_initialize_sr_w_lock(anyptr l):void
#linkid AcquireSRWLockExclusive
fn win_acquire_sr_w_lock_exclusive(anyptr l):void
#linkid ReleaseSRWLockExclusive
fn win_release_sr_w_lock_exclusive(anyptr l):void
#linkid InitializeConditionVariable
fn win_initialize_condition_variable(anyptr c):void
#linkid WakeAllConditionVariable
fn win_wake_all_condition_variable(anyptr c):void
#linkid SleepConditionVariableSRW
fn win_sleep_condition_variable_srw(anyptr c, anyptr l, u32 ms, u32 flags):i32

fn parallel_sync_ptr(anyptr block, int off):anyptr {
    return (block as anyptr as int + off) as anyptr
}

pub fn parallel_sync_init(anyptr block):void {
    win_initialize_sr_w_lock(block)
    win_initialize_condition_variable(parallel_sync_ptr(block, 16))
    win_initialize_condition_variable(parallel_sync_ptr(block, 32))
}
pub fn parallel_sync_lock(anyptr block):void { win_acquire_sr_w_lock_exclusive(block) }
pub fn parallel_sync_unlock(anyptr block):void { win_release_sr_w_lock_exclusive(block) }
pub fn parallel_sync_wait_job(anyptr block):void { win_sleep_condition_variable_srw(parallel_sync_ptr(block, 16), block, 0xFFFFFFFF as u32, 0 as u32) }
pub fn parallel_sync_signal_job(anyptr block):void { win_wake_all_condition_variable(parallel_sync_ptr(block, 16)) }
pub fn parallel_sync_wait_done(anyptr block):void { win_sleep_condition_variable_srw(parallel_sync_ptr(block, 32), block, 0xFFFFFFFF as u32, 0 as u32) }
pub fn parallel_sync_signal_done(anyptr block):void { win_wake_all_condition_variable(parallel_sync_ptr(block, 32)) }
