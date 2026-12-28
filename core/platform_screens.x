mod core

import cpui.render as render
import allocator as ac
import libc

// Port of crates/cpui/src/platform/screens.rs (pure screen layout math).
// Where the screens are in logical pixels, the coordinates windows are placed in.
// On macOS the system's own coordinates are logical, and a screen's physical
// pixels are them times its scale. Elsewhere screens sit side by side in physical
// pixels, and with different scales, dividing each by its own would leave gaps
// between them or make them overlap. So they are laid out from the main screen
// outward, each next to a screen it touches, as browsers do.

// A screen in physical and logical pixels (Rust: screens::Screen).
pub type platform_screen_t = struct {
    render.rect_t physical
    render.rect_t logical
    f32 scale
    bool primary
}

pub fn platform_screen_new(render.rect_t physical, f32 scale, bool primary):platform_screen_t {
    var logical = render.rect_new(physical.x / scale, physical.y / scale, physical.w / scale, physical.h / scale)
    return platform_screen_t{physical: physical, logical: logical, scale: scale, primary: primary}
}

// A point of the screen in physical pixels, in logical ones.
pub fn platform_screen_logical_point(platform_screen_t s, f32 x, f32 y):(f32, f32) {
    var lx = s.logical.x + (x - s.physical.x) / s.scale
    var ly = s.logical.y + (y - s.physical.y) / s.scale
    return (lx, ly)
}

// A point of the screen in logical pixels, in physical ones.
pub fn platform_screen_physical_point(platform_screen_t s, f32 x, f32 y):(f32, f32) {
    var px = s.physical.x + (x - s.logical.x) * s.scale
    var py = s.physical.y + (y - s.logical.y) * s.scale
    return (px, py)
}

// `area`, a part of the screen in physical pixels, in logical ones.
pub fn platform_screen_logical_area(platform_screen_t s, render.rect_t area):render.rect_t {
    var p = platform_screen_logical_point(s, area.x, area.y)
    return render.rect_new(p[0], p[1], area.w / s.scale, area.h / s.scale)
}

// Where `child` goes in logical pixels if it touches `parent` along an edge: against
// the same edge, offset along it as far as it is in `parent`'s pixels.
// Returns (false, 0, 0) when they do not touch along an edge.
pub fn platform_screens_beside(platform_screen_t parent, platform_screen_t child):(bool, f32, f32) {
    var pw = parent.physical.w
    var ph = parent.physical.h
    var cw = child.physical.w
    var ch = child.physical.h
    var cw_logical = cw / child.scale
    var ch_logical = ch / child.scale
    var at = platform_screen_logical_point(parent, child.physical.x, child.physical.y)
    var x = at[0]
    var y = at[1]
    var p_right = parent.physical.x + pw
    var p_bottom = parent.physical.y + ph
    var c_right = child.physical.x + cw
    var c_bottom = child.physical.y + ch
    if child.physical.y < p_bottom && parent.physical.y < c_bottom {
        if child.physical.x == p_right {
            return (true, parent.logical.x + parent.logical.w, y)
        }
        if c_right == parent.physical.x {
            return (true, parent.logical.x - cw_logical, y)
        }
    }
    if child.physical.x < p_right && parent.physical.x < c_right {
        if child.physical.y == p_bottom {
            return (true, x, parent.logical.y + parent.logical.h)
        }
        if c_bottom == parent.physical.y {
            return (true, x, parent.logical.y - ch_logical)
        }
    }
    return (false, 0.0, 0.0)
}

// Places screens that share one physical space side by side in logical pixels: from the
// main one, each next to a screen it touches. Others keep their physical place divided
// by their scale. Mutates `screens` in place (Rust: screens::lay_out).
pub fn platform_screens_lay_out(vec<platform_screen_t> screens):void {
    if screens.len() == 0 { return }
    var root = 0
    var i = 0
    for i < screens.len() {
        if screens[i].primary {
            root = i
            break
        }
        i += 1
    }
    var placed = vec<bool>.alloc(&ac.heap, false, screens.len())
    placed[root] = true
    var queue = vec<int>.alloc(&ac.heap, 0, 0)
    queue.push(root)
    var head = 0
    for head < queue.len() {
        var parent = queue[head]
        head += 1
        var child = 0
        for child < screens.len() {
            if !placed[child] {
                var at = platform_screens_beside(screens[parent], screens[child])
                if at[0] {
                    screens[child].logical.x = at[1]
                    screens[child].logical.y = at[2]
                    placed[child] = true
                    queue.push(child)
                }
            }
            child += 1
        }
    }
}

// Squared distance from (x, y) to a rect, zero inside it.
fn platform_screens_gap(f32 lo, f32 hi, f32 v):f32 {
    var d = lo - v
    if v - hi > d { d = v - hi }
    if d < 0.0 { d = 0.0 }
    return d * d
}

fn platform_screens_distance(platform_screen_t s, f32 x, f32 y, bool physical):f32 {
    var r = s.logical
    if physical { r = s.physical }
    return platform_screens_gap(r.x, r.x + r.w, x) + platform_screens_gap(r.y, r.y + r.h, y)
}

// The screen whose rect holds (x, y), or else the nearest. -1 when there are none.
// Ties keep the first screen in the list (Rust Iterator::min_by).
pub fn platform_screens_nearest_index(vec<platform_screen_t> screens, f32 x, f32 y, bool physical):int {
    var best = -1
    f32 best_d = 0.0
    var i = 0
    for i < screens.len() {
        var d = platform_screens_distance(screens[i], x, y, physical)
        if best < 0 || d < best_d {
            best = i
            best_d = d
        }
        i += 1
    }
    return best
}

// A point in physical pixels, in logical ones: (found, x, y).
pub fn platform_screens_to_logical(vec<platform_screen_t> screens, f32 x, f32 y):(bool, f32, f32) {
    var idx = platform_screens_nearest_index(screens, x, y, true)
    if idx < 0 { return (false, 0.0, 0.0) }
    var p = platform_screen_logical_point(screens[idx], x, y)
    return (true, p[0], p[1])
}

// A point in logical pixels, in physical ones: (found, x, y).
pub fn platform_screens_to_physical(vec<platform_screen_t> screens, f32 x, f32 y):(bool, f32, f32) {
    var idx = platform_screens_nearest_index(screens, x, y, false)
    if idx < 0 { return (false, 0.0, 0.0) }
    var p = platform_screen_physical_point(screens[idx], x, y)
    return (true, p[0], p[1])
}

// What the OS reports for one monitor: bounds in physical pixels, scale, primary flag.
pub type platform_raw_monitor_t = struct {
    render.rect_t physical
    f32 scale
    bool primary
}

// The screens of `monitors`, laid out, in the same order (Rust: screens::read).
// On macOS each screen's physical place is already its logical one times its scale.
pub fn platform_screens_read(vec<platform_raw_monitor_t> monitors, bool is_macos):vec<platform_screen_t> {
    var out = vec<platform_screen_t>.alloc(&ac.heap, platform_screen_t{}, 0)
    var i = 0
    for i < monitors.len() {
        var s = platform_screen_new(monitors[i].physical, monitors[i].scale, monitors[i].primary)
        out.push(s)
        i += 1
    }
    if !is_macos { platform_screens_lay_out(out) }
    return out
}

// Where a window is on the screen: its top left corner in logical pixels, where the
// system tells (Rust: screens::position_of, without the winit calls).
pub fn platform_screens_position_of(vec<platform_screen_t> screens, bool has_position, f32 px, f32 py, f32 window_scale, bool is_macos):(bool, f32, f32) {
    if !has_position { return (false, 0.0, 0.0) }
    if is_macos { return (true, px / window_scale, py / window_scale) }
    var point = platform_screens_to_logical(screens, px, py)
    if point[0] { return (true, point[1], point[2]) }
    return (true, px / window_scale, py / window_scale)
}

// A window position: `logical` is true when the system takes logical position (macOS,
// or no screen known); otherwise x/y are physical pixels already rounded (Rust:
// winit::dpi::Position returned by screens::position_at).
pub type platform_position_t = struct {
    bool logical
    f32 x
    f32 y
}

// Where a window's top left corner at (x, y) in logical pixels goes.
pub fn platform_screens_position_at(vec<platform_screen_t> screens, f32 x, f32 y, bool is_macos):platform_position_t {
    if is_macos { return platform_position_t{logical: true, x: x, y: y} }
    var p = platform_screens_to_physical(screens, x, y)
    if p[0] {
        return platform_position_t{logical: false, x: libc.roundf(p[1]), y: libc.roundf(p[2])}
    }
    return platform_position_t{logical: true, x: x, y: y}
}
