import objc
import objc.foundation as ns
import objc.foundation.{text}
import allocator as ac
import libc

// Closures as blocks: with results, kept after the call, called on another thread; and blocks of the system called from nax.

fn check(string what, bool right) {
    if !right {
        println('wrong:', what)
        libc.exit(1)
    }
}

fn main() {
    var pool = objc.pool_open()
    defer objc.pool_close(pool)

    var words = text('pear apple fig').components_separated_by_string(text(' '))
    int sign = -1
    var sorted = words.sorted_array_using_comparator(fn(anyptr a, anyptr b):ns.ns_comparison_result_t {
        return ((a as ns.ns_string_t).compare(b as ns.ns_string_t) as int * sign) as ns.ns_comparison_result_t
    })
    var line = sorted.components_joined_by_string(text(',')).to_string_alloc(&ac.heap)
    check('sorted', line == 'pear,fig,apple')

    // Kept by the queue: this frame is gone when it is called.
    var queue = ns.ns_operation_queue_t.new()
    int sum = 0
    var p = &sum
    for int i = 1; i <= 20; i += 1 { later(queue, p, i) }
    queue.wait_until_all_operations_are_finished()
    check('kept by a queue', sum == 210)

    var b = objc.block2(fn(int a, f64 by):f64 { return (a + sign) as f64 * by }, fn(int a, f64 by):f64 { return 0.0 })
    check('called from nax', objc.call2<f64, int, f64>(&b as anyptr, 4, 1.5) == 4.5)
}

fn later(ns.ns_operation_queue_t queue, ptr<int> sum, int i) {
    [int; 8] held = []
    held[7] = i
    queue.set_max_concurrent_operation_count(1)
    queue.add_operation_with_block(fn() { *sum += held[7] })
}
