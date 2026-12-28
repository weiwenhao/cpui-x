mod render

// Fallback target without a native thread FFI binding.
pub fn parallel_threads_available():bool { return false }
pub fn parallel_threads_count():int { return 1 }
fn parallel_thread_begin():void {}
pub fn parallel_thread_spawn(anyptr start_routine, anyptr arg):u64 { return 0 as u64 }
pub fn parallel_thread_join(u64 thread):bool { return false }
pub fn parallel_pool_init_lock():void {}
pub fn parallel_pool_init_unlock():void {}
pub fn parallel_pool_job_try_lock():bool { return false }
pub fn parallel_pool_job_unlock():void {}

pub fn parallel_sync_init(anyptr block):void {}
pub fn parallel_sync_lock(anyptr block):void {}
pub fn parallel_sync_unlock(anyptr block):void {}
pub fn parallel_sync_wait_job(anyptr block):void {}
pub fn parallel_sync_signal_job(anyptr block):void {}
pub fn parallel_sync_wait_done(anyptr block):void {}
pub fn parallel_sync_signal_done(anyptr block):void {}
