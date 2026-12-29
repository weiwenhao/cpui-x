#!target linux
mod render

// Linux: pthreads from the libc nax links. A zeroed pthread_mutex_t is
// PTHREAD_MUTEX_INITIALIZER, so the two pool locks are zeroed globals; 40 bytes
// is the size of one on x86_64, arm64 and riscv64.
[u64; 5] g_parallel_init_lock = [0, 0, 0, 0, 0]
[u64; 5] g_parallel_job_lock = [0, 0, 0, 0, 0]

#linkid pthread_mutex_trylock
fn render_pthread_mutex_trylock(anyptr m):i32

pub fn parallel_pool_init_lock():void { render_pthread_mutex_lock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_init_unlock():void { render_pthread_mutex_unlock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_job_try_lock():bool { return render_pthread_mutex_trylock(&g_parallel_job_lock[0] as anyptr) == 0 }
pub fn parallel_pool_job_unlock():void { render_pthread_mutex_unlock(&g_parallel_job_lock[0] as anyptr) }

pub fn parallel_threads_available():bool { return true }
pub fn parallel_threads_count():int { return 4 }

// Called by a new thread first.
pub fn parallel_thread_begin():void {}

pub fn parallel_thread_spawn(anyptr start_routine, anyptr arg):u64 {
    var t = 0 as u64
    var rc = render_pthread_create(&t, null, start_routine, arg)
    if rc != 0 { return 0 as u64 }
    return t
}
