mod core

import libc
import cpui.render as render

// Port of the theme and spring parts of cpui/src/ui.rs and context.rs: Ui::set_theme(s),
// set_appearance, set_text_scale and with_theme, whose scoped part paints with its own theme
// (Context::theme_scopes, scope_nodes, theme_of, ink), and the keyed springs and transitions
// (Ui::spring, spring_with, snap_spring, animate, animate_with; motion.rs Spring, SpringValue).

// ---------------------------------------------------------------------------
// Themes
// ---------------------------------------------------------------------------

// The Ui's theme follows the app's, unless within a scope.
fn ui_core_t.follow_app_theme(*self):void {
    if self.theme_depth == 0 { self.theme = self.ctx.settings.theme }
}

// Ui::set_theme: both light and dark themes, effective immediately.
pub fn ui_core_t.set_theme(*self, theme_t theme):void {
    self.ctx.set_theme(theme)
    self.follow_app_theme()
}

// Ui::set_themes: the light and dark themes, effective immediately.
pub fn ui_core_t.set_themes(*self, theme_t light, theme_t dark):void {
    self.ctx.set_themes(light, dark)
    self.follow_app_theme()
}

// Ui::set_appearance: light, dark or system appearance, effective immediately.
pub fn ui_core_t.set_appearance(*self, int appearance):void {
    self.ctx.set_appearance(appearance)
    self.follow_app_theme()
}

// Ui::set_text_scale: the text size of every window, effective immediately.
pub fn ui_core_t.set_text_scale(*self, text_scale_t scale):void {
    self.ctx.set_text_scale(scale)
    self.follow_app_theme()
}

// Ui::with_theme: builds and paints what `body` adds with `theme`, shown at the window's text
// size, while the rest of the window keeps the app's theme. The app's theme may be set within;
// it applies once the outermost scope ends.
pub fn ui_core_t.with_theme(*self, theme_t theme, fn(ptr<ui_core_t>):void body):void {
    var scope = self.with_theme_begin(theme)
    body(self)
    self.with_theme_end(scope)
}

// What Ui::with_theme keeps across its body.
pub type ui_theme_scope_t = struct {
    int k
    theme_t outer
    u32 changes
}

// Ui::with_theme up to its body, for builders that cannot pass a closure (Tooltip::children,
// the touch handles, the text menu): what is declared until with_theme_end paints with `theme`.
pub fn ui_core_t.with_theme_begin(*self, theme_t theme):ui_theme_scope_t {
    var scoped = theme.with_text_scale(self.ctx.text_scale_now())
    var start = self.tree.nodes.len() as u32
    var k = self.theme_scopes.len()
    self.theme_scopes.push(context_theme_scope_t{node_start: start, node_end: start, theme: scoped, ink: paint_ink_of(scoped)})
    var scope = ui_theme_scope_t{k: k, outer: self.theme, changes: self.ctx.settings.changes}
    self.theme = scoped
    self.theme_depth += 1
    return scope
}

// Ui::with_theme after its body.
pub fn ui_core_t.with_theme_end(*self, ui_theme_scope_t scope):void {
    self.theme_scopes[scope.k].node_end = self.tree.nodes.len() as u32
    self.theme_depth -= 1
    if self.theme_depth == 0 && self.ctx.settings.changes != scope.changes {
        self.theme = self.ctx.settings.theme
    } else {
        self.theme = scope.outer
    }
}

// Context::scope_nodes: gives each node the innermost scoped theme it was built under.
fn ui_core_t.scope_nodes(*self):void {
    frame_vec_clear(&self.node_scopes)
    if self.theme_scopes.len() == 0 { return }
    var n = self.tree.nodes.len()
    for self.node_scopes.len() < n {
        self.node_scopes.push(0 as u32)
    }
    var k = 0
    for k < self.theme_scopes.len() {
        var scope = &self.theme_scopes[k]
        var i = scope.node_start as int
        var end = scope.node_end as int
        if end > n { end = n }
        for i < end {
            self.node_scopes[i] = (k + 1) as u32
            i += 1
        }
        k += 1
    }
}

// Context::scope_of: the scope + 1 node `i` was built under, 0 for none.
pub fn ui_core_t.scope_at(*self, int i):u32 {
    if i < 0 || i >= self.node_scopes.len() { return 0 }
    return self.node_scopes[i]
}

// Context::theme_of: the theme node `i` was built under.
pub fn ui_core_t.theme_of(*self, int i):theme_t {
    var k = self.scope_at(i)
    if k == 0 { return self.theme }
    return self.theme_scopes[(k - 1) as int].theme
}

// ---------------------------------------------------------------------------
// Springs
// ---------------------------------------------------------------------------

// Spring: how a value follows its target. Critically damped by default: as fast as it can
// without going past.
pub type spring_t = struct {
    f32 frequency
    f32 damping
}

pub fn spring_critically_damped():spring_t {
    return spring_t{frequency: 25.0, damping: 1.0}
}

// Spring::frequency: how fast it moves, in radians per second.
pub fn spring_t.with_frequency(self, f32 frequency):spring_t {
    var s = self
    s.frequency = frequency
    return s
}

// Spring::damping: 1 to stop at the target, less to go past it and come back, more to get there
// more slowly.
pub fn spring_t.with_damping(self, f32 damping):spring_t {
    var s = self
    s.damping = damping
    return s
}

pub fn spring_t.settles(self):bool {
    return float_finite(self.frequency) && self.frequency > 0.0 && float_finite(self.damping) && self.damping > 0.0
}

// Spring::step: the value and velocity `dt` seconds on, solved exactly.
pub fn spring_t.step(self, f32 value, f32 velocity, f32 target, f32 dt):(f32, f32) {
    if dt <= 0.0 || !float_finite(dt) { return (value, velocity) }
    var omega = self.frequency
    var zeta = self.damping
    var d0 = value - target
    var v0 = velocity
    var d = 0.0 as f32
    var v = 0.0 as f32
    if libc.fabsf(zeta - 1.0) < 0.001 {
        // (A + Bt) e^-ωt
        var decay = libc.expf(-omega * dt)
        var b = v0 + omega * d0
        d = (d0 + b * dt) * decay
        v = (v0 - omega * b * dt) * decay
    } else if zeta < 1.0 {
        // e^-ζωt (A cos(ωd t) + B sin(ωd t))
        var wobble = omega * libc.sqrtf(1.0 - zeta * zeta)
        var decay = libc.expf(-zeta * omega * dt)
        var sc = render.sin_cos(wobble * dt)
        var sn = sc[0]
        var cs = sc[1]
        var b = (v0 + zeta * omega * d0) / wobble
        d = decay * (d0 * cs + b * sn)
        v = decay * (v0 * cs - ((zeta * omega * v0 + omega * omega * d0) / wobble) * sn)
    } else {
        // C1 e^r1 t + C2 e^r2 t
        var root = omega * libc.sqrtf(zeta * zeta - 1.0)
        var r1 = -zeta * omega + root
        var r2 = -zeta * omega - root
        var c1 = (v0 - r2 * d0) / (r1 - r2)
        var c2 = d0 - c1
        var e1 = libc.expf(r1 * dt)
        var e2 = libc.expf(r2 * dt)
        d = c1 * e1 + c2 * e2
        v = c1 * r1 * e1 + c2 * r2 * e2
    }
    var next = target + d
    if float_finite(next) && float_finite(v) { return (next, v) }
    return (target, 0.0 as f32)
}

// Context::springs entry: SpringValue under `id`, last declared in pass `seen`.
pub type ui_spring_value_t = struct {
    u64 id
    f32 value
    f32 velocity
    u64 seen
}

// SpringValue::step: moves on toward `target`; true once there, at rest.
pub fn ui_spring_value_t.step(*self, f32 target, f32 dt, spring_t spring):bool {
    var moved = spring.step(self.value, self.velocity, target, dt)
    self.value = moved[0]
    self.velocity = moved[1]
    // Close enough that the rest of the way cannot be seen.
    if libc.fabsf(self.value - target) <= 0.001 && libc.fabsf(self.velocity) <= 0.01 {
        self.value = target
        self.velocity = 0.0
        return true
    }
    return false
}

fn ui_core_t.spring_find(*self, u64 id):int {
    var i = 0
    for i < self.springs.len() {
        if self.springs[i].id == id { return i }
        i += 1
    }
    return -1
}

// Context::spring_with: moves a keyed value toward `target` under `spring`, keeping its velocity
// across target changes. A new key starts at `target`. With motion off or a spring that does not
// settle, it snaps to `target` and stops asking for frames.
pub fn ui_core_t.spring_id(*self, u64 id, f32 target, spring_t spring):f32 {
    var at = self.spring_find(id)
    if at < 0 {
        self.springs.push(ui_spring_value_t{id: id, value: target, velocity: 0.0, seen: self.frame})
        at = self.springs.len() - 1
    }
    var entry = &self.springs[at]
    entry.seen = self.frame
    var settled = true
    if self.theme.motion > 0.0 && spring.settles() {
        settled = entry.step(target, self.ctx.dt, spring)
    } else {
        entry.value = target
        entry.velocity = 0.0
    }
    if !settled { self.ctx.repaint = true }
    return entry.value
}

// Context::snap_spring: places a keyed spring at `value`, at rest; its next move starts there.
pub fn ui_core_t.snap_spring_id(*self, u64 id, f32 value):void {
    var at = self.spring_find(id)
    if at < 0 {
        self.springs.push(ui_spring_value_t{id: id, value: value, velocity: 0.0, seen: self.frame})
        return
    }
    self.springs[at] = ui_spring_value_t{id: id, value: value, velocity: 0.0, seen: self.frame}
}

fn ui_core_spring_key(u64 parent, string key):u64 {
    return ui_core_with_str(ui_core_with_str(parent, 'spring'), key)
}

// Ui::spring: a value under `key` moving toward `target` with a critically damped spring,
// keeping its velocity when the target changes. A new key starts at `target`.
pub fn ui_core_t.spring(*self, string key, f32 target):f32 {
    return self.spring_id(ui_core_spring_key(self.parent, key), target, spring_critically_damped())
}

// Ui::spring_with: like spring, with its own Spring.
pub fn ui_core_t.spring_with(*self, string key, f32 target, spring_t spring):f32 {
    return self.spring_id(ui_core_spring_key(self.parent, key), target, spring)
}

// Ui::snap_spring: places the spring under `key` at `value`, at rest, clearing its velocity.
pub fn ui_core_t.snap_spring(*self, string key, f32 value):f32 {
    self.snap_spring_id(ui_core_spring_key(self.parent, key), value)
    return value
}

// Context::springs.retain(seen == frame).
fn ui_core_t.prune_springs(*self):void {
    var kept = 0
    var i = 0
    for i < self.springs.len() {
        if self.springs[i].seen == self.frame {
            if kept != i { self.springs[kept] = self.springs[i] }
            kept += 1
        }
        i += 1
    }
    if kept == self.springs.len() { return }
    frame_vec_truncate(&self.springs, kept)
}

// ---------------------------------------------------------------------------
// Keyed transitions
// ---------------------------------------------------------------------------

fn ui_core_animate_key(u64 parent, string key):u64 {
    return ui_core_with_str(ui_core_with_str(parent, 'animate'), key)
}

// Ui::animate: a value under `key` easing toward `target` over the theme's motion.
pub fn ui_core_t.animate_key(*self, string key, f32 target):f32 {
    return self.animate(ui_core_animate_key(self.parent, key), 0, target)
}

// Ui::animate_with: like animate_key, with its own duration and curve.
pub fn ui_core_t.animate_key_with(*self, string key, f32 target, motion_t motion):f32 {
    return self.animate_with(ui_core_animate_key(self.parent, key), 0, target, motion)
}
