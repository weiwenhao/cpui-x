import allocator as ac
import cpui.core as core
import cpui.render as render

const COUNT = 1048576

fn main() {
    var words = vec<u64>.alloc(&ac.heap, 0 as u64, COUNT)
    var rects = vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, COUNT)
    var targets = vec<f32>.alloc(&ac.heap, 0.0 as f32, COUNT)
    var index = 0
    for index < COUNT {
        words[index] = (index as u64) * 2654435761 as u64
        rects[index] = render.rect_new(((index * 37) % 997) as f32, ((index * 13) % 701) as f32, 84.0, 46.0)
        targets[index] = ((index / 13) % 2) as f32
        index += 1
    }
    var clip = render.rect_new(40.0, 20.0, 780.0, 560.0)
    var round = 0
    for round < 2 {
        var hasher = render.fx_hasher_new()
        index = 0
        var start = core.monotonic_now_ns()
        for index < COUNT {
            hasher.write_u64(words[index])
            index += 1
        }
        var elapsed = core.monotonic_now_ns() - start
        println('hash', elapsed, hasher.finish())

        var sum = 0.0 as f64
        index = 0
        start = core.monotonic_now_ns()
        for index < COUNT {
            var cut = rects[index].intersect(clip)
            sum += (cut.x + cut.y + cut.w * cut.h) as f64
            index += 1
        }
        elapsed = core.monotonic_now_ns() - start
        println('rect', elapsed, sum as u64)

        var transition = core.context_transition_at(0.0)
        sum = 0.0
        index = 0
        start = core.monotonic_now_ns()
        for index < COUNT {
            sum += transition.step(targets[index], 0.015625, 0.125) as f64
            index += 1
        }
        elapsed = core.monotonic_now_ns() - start
        println('transition', elapsed, (sum * 64.0) as u64)

        start = core.monotonic_now_ns()
        var digest = render.fx_hash_u64s(0 as u64, &words[0] as anyptr, COUNT)
        elapsed = core.monotonic_now_ns() - start
        println('hash_asm', elapsed, digest)
        round += 1
    }
}
