#!target linux
mod render

// Linux: pthreads from the libc nax links. A zeroed pthread_mutex_t is
// PTHREAD_MUTEX_INITIALIZER, so the two pool locks are zeroed globals; 40 bytes
// is the size of one on x86_64, arm64 and riscv64.
[u64; 5] g_parallel_init_lock = [0, 0, 0, 0, 0]
[u64; 5] g_parallel_job_lock = [0, 0, 0, 0, 0]

#linkid pthread_mutex_init
fn render_pthread_mutex_init(anyptr m, anyptr attr):i32
#linkid pthread_mutex_lock
fn render_pthread_mutex_lock(anyptr m):i32
#linkid pthread_mutex_trylock
fn render_pthread_mutex_trylock(anyptr m):i32
#linkid pthread_mutex_unlock
fn render_pthread_mutex_unlock(anyptr m):i32
#linkid pthread_cond_init
fn render_pthread_cond_init(anyptr c, anyptr attr):i32
#linkid pthread_cond_wait
fn render_pthread_cond_wait(anyptr c, anyptr m):i32
#linkid pthread_cond_broadcast
fn render_pthread_cond_broadcast(anyptr c):i32
#linkid pthread_create
fn render_pthread_create(ptr<u64> thread, anyptr attr, anyptr start_routine, anyptr arg):i32
#linkid pthread_join
fn render_pthread_join(u64 thread, anyptr retval):i32

pub fn parallel_pool_init_lock():void { render_pthread_mutex_lock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_init_unlock():void { render_pthread_mutex_unlock(&g_parallel_init_lock[0] as anyptr) }
pub fn parallel_pool_job_try_lock():bool { return render_pthread_mutex_trylock(&g_parallel_job_lock[0] as anyptr) == 0 }
pub fn parallel_pool_job_unlock():void { render_pthread_mutex_unlock(&g_parallel_job_lock[0] as anyptr) }

pub fn parallel_threads_available():bool { return true }
pub fn parallel_threads_count():int { return 4 }

// Called by a new thread first.
fn parallel_thread_begin():void {}

pub fn parallel_thread_spawn(anyptr start_routine, anyptr arg):u64 {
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
