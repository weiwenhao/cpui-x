import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b):bool { var d = a - b; if d < 0.0 { d = -d }; return d < 0.02 }
fn absf(f32 v):f32 { if v < 0.0 { return -v }; return v }

// inertia/tests.rs flick: drags `step` every 16 ms for `frames` frames, then lifts `lift_ms` later.
fn flick(f32 step, int frames, int lift_ms):core.inertia_t {
    var inertia = core.inertia_new()
    var i = 0
    for i < frames {
        inertia.drag(1, step, (i * 16) as f64 / 1000.0)
        i += 1
    }
    inertia.release(((frames - 1) * 16 + lift_ms) as f64 / 1000.0)
    return inertia
}

fn release_speed_comes_from_recent_samples() {
    var inertia = flick(16.0, 10, 0)
    check(inertia.has_fling && absf(inertia.fling_speed - 1000.0) < 1.0, 'release speed comes from recent samples')
}

fn pausing_before_release_does_not_fling() {
    var inertia = flick(16.0, 10, 60)
    check(!inertia.active(), 'pausing before release does not fling')
}

fn slow_drag_does_not_fling() {
    var inertia = flick(0.5, 10, 0)
    check(!inertia.active(), 'a slow drag does not fling')
}

fn fling_decelerates_and_stops() {
    var inertia = flick(16.0, 10, 0)
    var total = 0.0 as f32
    var last = 3.4028235e38 as f32
    var frames = 0
    var down = true
    for true {
        var st = inertia.step((1.0 / 60.0) as f32)
        if !st[0] { break }
        if !(st[2] > 0.0 && st[2] <= last) { down = false }
        total += st[2]
        last = st[2]
        frames += 1
    }
    // From 1000 px/s down to 50 px/s takes about 1.5 s and 475 px.
    check(down && total >= 440.0 && total < 510.0, 'a fling decelerates over about 475 px')
    check(frames >= 80 && frames < 100, 'a fling stops in about 1.5 s')
}

fn catching_stops_the_fling() {
    var inertia = flick(16.0, 10, 0)
    check(inertia.catch_fling(), 'catching takes the fling')
    check(!inertia.active(), 'caught, it is not active')
    check(!inertia.catch_fling(), 'nothing is left to catch')
}

// Four notches of 60 px drawn at 120 Hz: 83 ms apart, 117 ms apart when the glide before has
// nearly stopped, and 200 ms apart when it has.
fn notches_in_a_run_glide_on_at_an_even_pace_and_add_up() {
    var frame = (1.0 / 120.0) as f32
    [int; 3] aparts = [10, 14, 24]
    var k = 0
    for k < 3 {
        var apart = aparts[k]
        var inertia = core.inertia_new()
        [f32; 120] steps = []
        var n = 0
        var tick = 0
        for tick < 120 {
            if tick % apart == 0 && tick < 4 * apart {
                var now = ((tick * 1000000 / 120) as f64) / 1000000.0
                inertia.notch(1, 60.0, now, now, frame)
            }
            var g = inertia.glide_step(frame)
            steps[n] = 0.0
            if g[0] { steps[n] = g[2] }
            n += 1
            tick += 1
        }
        var sum = 0.0 as f32
        var jump = 0.0 as f32
        var i = 0
        for i < n {
            sum += steps[i]
            if i >= 2 && absf(steps[i] - steps[i - 1]) > jump { jump = absf(steps[i] - steps[i - 1]) }
            i += 1
        }
        check(absf(sum - 240.0) < 0.01, 'notches in a run add up')
        // The first notch moves at once, and so does the second; after the first, the speed never
        // jumps from frame to frame, and nothing stands still from the second to the last.
        var flows = true
        i = apart + 1
        for i <= 3 * apart {
            if !(steps[i] > 0.0) { flows = false }
            i += 1
        }
        var second = steps[apart + 1]
        check(steps[1] > 8.0 && jump < 1.5 && flows && second > 0.5, 'notches glide on at an even pace')
        // A fast run ends soon after its last notch: 167 ms here, instead of 208.
        var end = n - 1
        for end > 0 && !(steps[end] > 0.0) {
            end -= 1
        }
        check(apart > 10 || end - 3 * apart <= 22, 'a fast run ends soon after its last notch')
        k += 1
    }
}

fn a_snap_soon_after_a_notch_the_same_way_glides_at_full_speed() {
    var frame = (1.0 / 120.0) as f32
    var inertia = core.inertia_new()
    inertia.notch(1, 60.0, 0.0, 0.0, frame)
    var going = true
    for going {
        going = inertia.glide_step(frame)[0]
    }
    inertia.snap(1, 20.0, 0.15, frame)
    // Its first frame only starts it; the next moves as a notch's does, and it ends in 125 ms.
    [f32; 64] steps = []
    var n = 0
    for n < 64 {
        var g = inertia.glide_step(frame)
        if !g[0] { break }
        steps[n] = g[2]
        n += 1
    }
    check(n > 1 && steps[1] > 2.5 && n <= 17, 'a snap after a notch glides at full speed')
}

// Context::finish_glide: what a stopped glide had left, and the glide cleared.
fn finish_glide_returns_what_is_left() {
    var frame = (1.0 / 120.0) as f32
    var inertia = core.inertia_new()
    inertia.notch(3, 60.0, 0.0, 0.0, frame)
    inertia.glide_step(frame)
    inertia.glide_step(frame)
    var left = inertia.finish_glide()
    check(left[0] && left[1] == 3 && left[2] > 0.0 && left[2] < 60.0, 'finish_glide returns what the glide had left')
    check(!inertia.active() && !inertia.has_notched, 'finish_glide clears the glide')
    check(!inertia.finish_glide()[0], 'nothing left after finish_glide')
}

fn main() {
    var it = core.inertia_new()
    it.drag(7, 10.0, 0.0)
    it.drag(7, 10.0, 0.002)
    it.drag(7, 10.0, 0.004)
    it.release(0.005)
    check(it.has_fling && it.fling_id == 7 && it.fling_speed > 50.0, 'release creates fling')
    var st = it.step(0.01)
    check(st[0] && st[1] == 7 && st[2] > 0.0, 'fling step')
    check(it.catch_fling(), 'catch stops fling')
    check(!it.catch_fling(), 'catch second false')
    // stopped drags do not fling
    var slow = core.inertia_new()
    slow.drag(1, 1.0, 0.0)
    slow.drag(1, 1.0, 1.0)
    slow.release(1.0)
    check(!slow.has_fling, 'slow release no fling')
    // wheel glide
    var w = core.inertia_new()
    w.notch(9, 40.0, 0.0, 0.016, 0.016)
    check(w.has_glide && w.glide.id == 9 && w.glide.distance == 40.0, 'notch starts glide')
    var gs = w.glide_step(0.016)
    check(gs[0] && gs[1] == 9 && gs[2] > 0.0, 'glide step')
    w.snap(9, 30.0, 0.02, 0.016)
    check(w.has_glide && w.glide.id == 9, 'snap starts glide')
    w.settle()
    check(!w.has_glide && !w.has_notched, 'settle')
    var acc = core.inertia_new()
    acc.drag(5, 10.0, 0.0)
    var dr = acc.dragging()
    check(dr[0] && dr[1] == 5 && acc.target()[1] == 5, 'dragging/target')
    acc.release(0.0)
    var fl = acc.flinging()
    check(fl[0] == acc.has_fling, 'flinging mirrors has_fling')
    var gn = core.inertia_new()
    gn.notch(4, 30.0, 0.0, 0.016, 0.016)
    var gl = gn.gliding()
    check(gl[0] && gl[1] == 4 && gn.left_of(4)[0] && gn.left_of(4)[1] > 0.0, 'gliding/left_of')
    check(!gn.left_of(99)[0], 'left_of wrong id')
    release_speed_comes_from_recent_samples()
    pausing_before_release_does_not_fling()
    slow_drag_does_not_fling()
    fling_decelerates_and_stops()
    catching_stops_the_fling()
    notches_in_a_run_glide_on_at_an_even_pace_and_add_up()
    a_snap_soon_after_a_notch_the_same_way_glides_at_full_speed()
    finish_glide_returns_what_is_left()
    println('core_inertia tests:', g_pass, 'passed,', g_fail, 'failed')
}
