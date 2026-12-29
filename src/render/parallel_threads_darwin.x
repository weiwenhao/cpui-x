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
pub fn parallel_thread_begin():void { render_pthread_set_qos_class_self(g_parallel_qos, 0) }

pub fn parallel_thread_spawn(anyptr start_routine, anyptr arg):u64 {
    g_parallel_qos = render_qos_class_self()
    if g_parallel_qos < PARALLEL_QOS_LEAST { g_parallel_qos = PARALLEL_QOS_LEAST }
    var t = 0 as u64
    var rc = render_pthread_create(&t, null, start_routine, arg)
    if rc != 0 { return 0 as u64 }
    return t
}
