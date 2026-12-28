#!target darwin
mod render

[u32; 1] g_parallel_init_lock = [0]
[u32; 1] g_parallel_job_lock = [0]

#linkid os_unfair_lock_lock
fn render_os_unfair_lock_lock(anyptr lock):void
#linkid os_unfair_lock_unlock
fn render_os_unfair_lock_unlock(anyptr lock):void
#linkid os_unfair_lock_trylock
fn render_os_unfair_lock_trylock(anyptr lock):bool

pub fn parallel_pool_init_lock():void { render_os_unfair_lock_lock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_init_unlock():void { render_os_unfair_lock_unlock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_job_try_lock():bool { return render_os_unfair_lock_trylock(&g_parallel_job_lock[0] as anyptr) }
pub fn parallel_pool_job_unlock():void { render_os_unfair_lock_unlock(&g_parallel_job_lock[0] as anyptr) }

// Nax x-mode FFI: libSystem's pthread_create/pthread_join are linked by default
// on macOS. A Nax function becomes a C entry point through libc.to_cfn.
// pthread_t is an unsigned long (u64) on macOS.
#linkid pthread_create
fn render_pthread_create(ptr<u64> thread, anyptr attr, anyptr start_routine, anyptr arg):i32
#linkid pthread_join
fn render_pthread_join(u64 thread, anyptr retval):i32

pub fn parallel_threads_available():bool { return true }
pub fn parallel_threads_count():int { return 4 }

// The system runs a new thread as the default class; one that draws for a window's thread is waited for as that is, and
// belongs on the fast cores with it.
#linkid qos_class_self
fn render_qos_class_self():u32
#linkid pthread_set_qos_class_self_np
fn render_pthread_set_qos_class_self(u32 class, i32 relative):i32

// QOS_CLASS_USER_INITIATED
const PARALLEL_QOS_LEAST = 0x19
u32 g_parallel_qos = 0

// Called by a new thread first.
fn parallel_thread_begin():void { render_pthread_set_qos_class_self(g_parallel_qos, 0) }

pub fn parallel_thread_spawn(anyptr start_routine, anyptr arg):u64 {
    g_parallel_qos = render_qos_class_self()
    if g_parallel_qos < PARALLEL_QOS_LEAST { g_parallel_qos = PARALLEL_QOS_LEAST }
    var t = 0 as u64
    var rc = render_pthread_create(&t, null, start_routine, arg)
    if rc != 0 { return 0 as u64 }
    return t
}

pub fn parallel_thread_join(u64 thread):bool {
    if thread == 0 as u64 { return false }
    return render_pthread_join(thread, null) == 0
}

// Persistent-pool synchronization: a 256-byte zeroed block holds one
// pthread_mutex_t (offset 0) and two pthread_cond_t (64, 128).
#linkid pthread_mutex_init
fn render_pthread_mutex_init(anyptr m, anyptr attr):i32
#linkid pthread_mutex_lock
fn render_pthread_mutex_lock(anyptr m):i32
#linkid pthread_mutex_unlock
fn render_pthread_mutex_unlock(anyptr m):i32
#linkid pthread_cond_init
fn render_pthread_cond_init(anyptr c, anyptr attr):i32
#linkid pthread_cond_wait
fn render_pthread_cond_wait(anyptr c, anyptr m):i32
#linkid pthread_cond_broadcast
fn render_pthread_cond_broadcast(anyptr c):i32

fn parallel_sync_ptr(anyptr block, int off):anyptr {
    return (block as anyptr as int + off) as anyptr
}

pub fn parallel_sync_init(anyptr block):void {
    render_pthread_mutex_init(block, null)
    render_pthread_cond_init(parallel_sync_ptr(block, 64), null)
    render_pthread_cond_init(parallel_sync_ptr(block, 128), null)
}
pub fn parallel_sync_lock(anyptr block):void { render_pthread_mutex_lock(block) }
pub fn parallel_sync_unlock(anyptr block):void { render_pthread_mutex_unlock(block) }
pub fn parallel_sync_wait_job(anyptr block):void { render_pthread_cond_wait(parallel_sync_ptr(block, 64), block) }
pub fn parallel_sync_signal_job(anyptr block):void { render_pthread_cond_broadcast(parallel_sync_ptr(block, 64)) }
pub fn parallel_sync_wait_done(anyptr block):void { render_pthread_cond_wait(parallel_sync_ptr(block, 128), block) }
pub fn parallel_sync_signal_done(anyptr block):void { render_pthread_cond_broadcast(parallel_sync_ptr(block, 128)) }
