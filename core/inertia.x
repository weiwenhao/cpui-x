mod core

import libc

// Port of crates/cpui/src/inertia.rs. Instant is f64 seconds (CPUI's platform
// Instant); Options are has_* flags. `Option<(Id, f32)>` returns are tuples with
// a leading bool for helpers that expose them.

const INERTIA_SAMPLES = 8
fn inertia_c_deceleration():f32 { return 0.998 }
fn inertia_c_horizon():f32 { return 0.1 }
fn inertia_c_stopped():f32 { return 0.04 }
fn inertia_c_min_speed():f32 { return 50.0 }
fn inertia_c_max_speed():f32 { return 8000.0 }
fn inertia_c_glide():f32 { return 0.125 }
fn inertia_c_start():f32 { return 2.5 }
fn inertia_c_run():f32 { return 0.4 }
fn inertia_c_resume():f32 { return 0.5 }
fn inertia_c_tail():f32 { return 0.15 }

pub type inertia_sample_t = struct {
    f64 at
    f32 distance
}
pub type inertia_drag_t = struct {
    u64 id
    [inertia_sample_t; 8] samples
    int count
    f32 total
}
pub type inertia_glide_t = struct {
    u64 id
    f32 distance
    f32 duration
    f32 elapsed
    bool has_since
    f32 since
    f32 carried
    f32 start
}
pub type inertia_t = struct {
    bool has_drag
    inertia_drag_t drag_state
    bool has_fling
    u64 fling_id
    f32 fling_speed
    bool aimed
    bool has_left
    f32 left
    bool has_glide
    inertia_glide_t glide
    bool has_notched
    u64 notch_id
    bool notch_way
    f64 notch_at
}

fn inertia_abs(f32 v):f32 { if v < 0.0 { return -v }; return v }
fn inertia_clamp(f32 v, f32 lo, f32 hi):f32 { if v < lo { return lo }; if v > hi { return hi }; return v }
fn inertia_secs(f64 now, f64 before):f32 { var d = now - before; if d < 0.0 { d = 0.0 }; return d as f32 }
fn inertia_ease_out(f32 t, f32 start):f32 {
    var x = inertia_clamp(t, 0.0, 1.0)
    var v = start
    return x * (v + x * x * ((10.0 - 6.0 * v) + x * ((8.0 * v - 15.0) + x * (6.0 - 3.0 * v))))
}
fn inertia_ease_out_slope(f32 t, f32 start):f32 {
    var x = inertia_clamp(t, 0.0, 1.0)
    var v = start
    return v + x * x * (3.0 * (10.0 - 6.0 * v) + x * (4.0 * (8.0 * v - 15.0) + x * 5.0 * (6.0 - 3.0 * v)))
}
fn inertia_decay():f32 { return 2.00200267 }

fn inertia_glide_left(inertia_glide_t g):f32 {
    return g.distance * (1.0 - inertia_ease_out(g.elapsed / g.duration, g.start))
}
fn inertia_glide_speed(inertia_glide_t g):f32 {
    return g.distance * inertia_ease_out_slope(g.elapsed / g.duration, g.start) / g.duration
}

pub fn inertia_new():inertia_t { return inertia_t{} }

pub fn inertia_t.drag(*self, u64 id, f32 delta, f64 now) {
    self.has_fling = false
    if !self.has_drag || self.drag_state.id != id {
        var d = inertia_drag_t{}
        d.id = id
        self.drag_state = d
        self.has_drag = true
    }
    self.drag_state.total += delta
    self.drag_state.samples[self.drag_state.count % INERTIA_SAMPLES] = inertia_sample_t{at: now, distance: self.drag_state.total}
    self.drag_state.count += 1
}

fn inertia_speed(inertia_drag_t drag, f64 now):f32 {
    var n = drag.count
    if n > INERTIA_SAMPLES { n = INERTIA_SAMPLES }
    if n < 2 { return 0.0 }
    var newest = drag.samples[(drag.count - 1) % INERTIA_SAMPLES]
    if inertia_secs(now, newest.at) > inertia_c_stopped() { return 0.0 }
    var back = 1
    var found = false
    var oldest = inertia_sample_t{}
    for back < n {
        var s = drag.samples[(drag.count - 1 - back) % INERTIA_SAMPLES]
        if inertia_secs(now, s.at) <= inertia_c_horizon() { found = true; oldest = s; break }
        back += 1
    }
    if !found { return 0.0 }
    var elapsed = inertia_secs(newest.at, oldest.at)
    if elapsed <= 0.0 { return 0.0 }
    return (newest.distance - oldest.distance) / elapsed
}

pub fn inertia_t.release(*self, f64 now) {
    if !self.has_drag { return }
    var drag = self.drag_state
    self.has_drag = false
    var speed = inertia_speed(drag, now)
    if inertia_abs(speed) >= inertia_c_min_speed() {
        self.has_fling = true
        self.fling_id = drag.id
        self.fling_speed = inertia_clamp(speed, -inertia_c_max_speed(), inertia_c_max_speed())
        self.aimed = false
        self.has_left = false
    }
}

pub fn inertia_t.catch_fling(*self):bool {
    self.has_drag = false
    var stopped = self.has_fling
    self.has_fling = false
    return stopped
}

pub fn inertia_t.notch(*self, u64 id, f32 delta, f64 at, f64 now, f32 dt) {
    var since = inertia_secs(now, at)
    if since > dt { since = dt }
    var way = delta > 0.0
    var has_pause = false
    f32 pause = 0.0
    if self.has_notched && self.notch_id == id && self.notch_way == way {
        var p = inertia_secs(at, self.notch_at)
        if p <= inertia_c_run() { has_pause = true; pause = p }
    }
    self.has_notched = true
    self.notch_id = id
    self.notch_way = way
    self.notch_at = at

    f32 left = 0.0
    f32 ran = 0.0
    f32 carried = 0.0
    var has_speed = false
    f32 speed = 0.0
    if self.has_glide && self.glide.id == id && self.glide.distance * delta > 0.0 {
        var g = self.glide
        var before = inertia_glide_left(g)
        var step = dt
        if g.has_since { step = g.since; g.has_since = false }
        step = step - since
        if step < 0.0 { step = 0.0 }
        g.elapsed += step
        if g.elapsed > g.duration { g.elapsed = g.duration }
        var moved = before - inertia_glide_left(g) + g.carried
        if g.elapsed < g.duration {
            left = inertia_glide_left(g); ran = g.elapsed; carried = moved
            has_speed = true; speed = inertia_glide_speed(g)
        } else {
            if has_pause { ran = pause; has_speed = true; speed = 0.0 }
        }
        self.glide = g
    } else {
        if has_pause { ran = pause; has_speed = true; speed = 0.0 }
    }
    f32 longest = 3.4028235e38
    if has_pause {
        longest = pause * 2.0
        if longest < inertia_c_tail() { longest = inertia_c_tail() }
    }
    var distance = left + delta
    var duration = inertia_c_glide() + ran
    if duration > longest { duration = longest }
    var start = inertia_c_start()
    if has_speed {
        var ratio = speed * duration / distance
        start = inertia_clamp(ratio, inertia_c_resume(), inertia_c_start())
    }
    var g2 = inertia_glide_t{}
    g2.id = id
    g2.distance = distance
    g2.duration = duration
    g2.elapsed = 0.0
    g2.has_since = true
    g2.since = since
    g2.carried = carried
    g2.start = start
    self.glide = g2
    self.has_glide = true
}

pub fn inertia_t.snap(*self, u64 id, f32 delta, f64 now, f32 dt) {
    self.has_notched = false
    self.notch(id, delta, now, now, dt)
    self.has_notched = false
}

pub fn inertia_t.settle(*self):void { self.has_glide = false; self.has_notched = false }
pub fn inertia_t.stop(*self, u64 id):void {
    if self.has_fling && self.fling_id == id { self.has_fling = false }
    if self.has_glide && self.glide.id == id { self.has_glide = false; self.has_notched = false }
}
// Inertia::finish_glide: finishes a wheel or snap glide at once, returning where its area ends up.
pub fn inertia_t.finish_glide(*self):(bool, u64, f32) {
    if !self.has_glide { return (false, 0, 0.0) }
    var g = self.glide
    self.has_glide = false
    self.has_notched = false
    return (true, g.id, inertia_glide_left(g) + g.carried)
}
pub fn inertia_t.active(self):bool { return self.has_fling || self.has_glide }

pub fn inertia_t.unaimed_fling(self):(bool, u64, f32) {
    if !self.has_fling || self.aimed { return (false, 0, 0.0) }
    var s = self.fling_speed
    f32 sign = 1.0
    if s < 0.0 { sign = -1.0 }
    return (true, self.fling_id, sign * (inertia_abs(s) - inertia_c_min_speed()) / inertia_decay())
}

pub fn inertia_t.aim(*self, f32 distance):void {
    self.aimed = true
    self.has_left = true
    self.left = distance
    if !self.has_fling { return }
    if inertia_abs(distance) < 1.0 || distance * self.fling_speed < 0.0 {
        self.has_fling = false
        self.has_left = false
        return
    }
    var wanted = inertia_abs(distance) * inertia_decay() + inertia_c_min_speed()
    if wanted > inertia_c_max_speed() { wanted = inertia_c_max_speed() }
    if distance < 0.0 { self.fling_speed = -wanted } else { self.fling_speed = wanted }
}

pub fn inertia_t.step(*self, f32 dt):(bool, u64, f32) {
    if !self.has_fling { return (false, 0, 0.0) }
    var delta = self.fling_speed * dt
    self.fling_speed = self.fling_speed * libc.powf(inertia_c_deceleration(), dt * 1000.0)
    var done = inertia_abs(self.fling_speed) < inertia_c_min_speed()
    if self.has_left {
        if inertia_abs(delta) >= inertia_abs(self.left) { delta = self.left; done = true }
        self.left -= delta
    }
    var id = self.fling_id
    if done { self.has_fling = false; self.has_left = false }
    return (true, id, delta)
}

pub fn inertia_t.glide_step(*self, f32 dt):(bool, u64, f32) {
    if !self.has_glide { return (false, 0, 0.0) }
    var g = self.glide
    var before = inertia_glide_left(g)
    var step = dt
    if g.has_since { step = g.since; g.has_since = false }
    g.elapsed += step
    if g.elapsed > g.duration { g.elapsed = g.duration }
    var moved = before - inertia_glide_left(g) + g.carried
    g.carried = 0.0
    var id = g.id
    self.glide = g
    if g.elapsed >= g.duration { self.has_glide = false }
    return (true, id, moved)
}

pub fn inertia_t.dragging(self):(bool, u64) {
    if self.has_drag { return (true, self.drag_state.id) }
    return (false, 0)
}
pub fn inertia_t.gliding(self):(bool, u64) {
    if self.has_glide { return (true, self.glide.id) }
    return (false, 0)
}
pub fn inertia_t.flinging(self):(bool, u64) {
    if self.has_fling { return (true, self.fling_id) }
    return (false, 0)
}
pub fn inertia_t.target(self):(bool, u64) {
    if self.has_fling { return (true, self.fling_id) }
    if self.has_drag { return (true, self.drag_state.id) }
    return (false, 0)
}
pub fn inertia_t.left_of(self, u64 id):(bool, f32) {
    if self.has_glide && self.glide.id == id { return (true, inertia_glide_left(self.glide)) }
    return (false, 0.0)
}
