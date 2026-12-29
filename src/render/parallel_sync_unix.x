#!target linux, darwin
mod render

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
#linkid pthread_create
fn render_pthread_create(ptr<u64> thread, anyptr attr, anyptr start_routine, anyptr arg):i32
#linkid pthread_join
fn render_pthread_join(u64 thread, anyptr retval):i32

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
