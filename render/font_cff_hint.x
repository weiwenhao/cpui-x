mod render

import allocator as ac

// The PostScript hinter: skrifa 0.50's outline/cff/hint.rs (FreeType's CFF hinter: blue zones,
// hint maps from stem hints and hint masks), HintedTransformingSink (outline/cff/mod.rs) and
// scaler/postscript.rs (PostScriptHinter, a hint state for each of the first eight subfonts).

const CFH_ICF_TOP = 57671680
const CFH_ICF_BOTTOM = -7864320
const CFH_MAX_BLUES = 7
const CFH_MAX_OTHER_BLUES = 5
const CFH_MAX_HINTS = 96
const CFH_MASK_SIZE = 12
const CFH_MIN_COUNTER = 0x8000
const CFH_EPSILON = 1
const CFH_FIXED_MAX = 0x7FFFFFFF

const CFH_GHOST_BOTTOM = 0x1
const CFH_GHOST_TOP = 0x2
const CFH_PAIR_BOTTOM = 0x4
const CFH_PAIR_TOP = 0x8
const CFH_LOCKED = 0x10
const CFH_SYNTHETIC = 0x20

fn cfh_round(int v):int { return cff_wrap(v + 0x8000) & ~0xFFFF }
fn cfh_fract(int v):int { return v & 0xFFFF }
fn cfh_trunc(int v):int { return v & ~0x3FF }
fn cfh_half(int v):int {
    if v < 0 { return -((-v) / 2) }
    return v / 2
}
fn cfh_twice(int v):int { return cff_wrap(v * 2) }
fn cfh_midpoint(int a, int b):int { return cff_wrap(a + cfh_half(cff_wrap(b - a))) }
fn cfh_abs(int v):int {
    if v < 0 { return cff_wrap(-v) }
    return v
}
fn cfh_min(int a, int b):int {
    if a < b { return a }
    return b
}
fn cfh_max(int a, int b):int {
    if a > b { return a }
    return b
}

// Blues: up to seven (bottom, top) pairs.
pub type cff_blues_t = struct {
    [int; 14] v
    int len
}

fn cff_blues_from(vec<int> values, vec<bool> fixed, int top):cff_blues_t {
    var b = cff_blues_t{}
    var stash = 0
    var i = 0
    for i < top && i < 14 {
        var value = values[i]
        if !fixed[i] { value = cff_fixed(value) }
        if (i & 1) == 0 {
            stash = value
        } else {
            b.v[i - 1] = stash
            b.v[i] = value
            b.len += 1
        }
        i += 1
    }
    return b
}

// HintParams, from the private dict.
pub type cff_hint_params_t = struct {
    cff_blues_t blues
    cff_blues_t family_blues
    cff_blues_t other_blues
    cff_blues_t family_other_blues
    int blue_scale
    int blue_shift
    int blue_fuzz
    int language_group
}

fn cff_hint_params_default():cff_hint_params_t {
    return cff_hint_params_t{blue_scale: 2597, blue_shift: 7 << 16, blue_fuzz: 65536}
}

// HintState: the blue zones at a scale.
pub type cff_hint_state_t = struct {
    int scale
    int blue_scale
    int blue_shift
    int blue_fuzz
    int language_group
    bool suppress_overshoot
    bool do_em_box_hints
    int boost
    int darken_y
    [bool; 12] z_bottom
    [int; 12] z_cs_bottom
    [int; 12] z_cs_top
    [int; 12] z_ds_flat
    int zone_count
}

pub fn cff_hint_state_new(cff_hint_params_t params, int scale):cff_hint_state_t {
    var state = cff_hint_state_t{
        scale: scale,
        blue_scale: params.blue_scale,
        blue_shift: params.blue_shift,
        blue_fuzz: params.blue_fuzz,
        language_group: params.language_group,
    }
    state.build_zones(params)
    return state
}

fn cff_hint_state_t.build_zones(*self, cff_hint_params_t params) {
    self.do_em_box_hints = false
    if self.language_group == 1 {
        if params.blues.len == 2 {
            var b = params.blues.v
            if b[0] < CFH_ICF_BOTTOM && b[1] < CFH_ICF_BOTTOM && b[2] > CFH_ICF_TOP && b[3] > CFH_ICF_TOP {
                self.do_em_box_hints = true
                return
            }
        } else if params.blues.len == 0 {
            self.do_em_box_hints = true
            return
        }
    }
    [bool; 12] zb = [false, false, false, false, false, false, false, false, false, false, false, false]
    [int; 12] zlo = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    [int; 12] zhi = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    [int; 12] zflat = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    [int; 12] zds = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var max_zone_height = 0
    var n = 0
    var i = 0
    for i < params.blues.len && i < CFH_MAX_BLUES {
        var bottom = params.blues.v[2 * i]
        var top = params.blues.v[2 * i + 1]
        var height = cff_wrap(top - bottom)
        if height >= 0 {
            max_zone_height = cfh_max(max_zone_height, height)
            zlo[n] = bottom
            zhi[n] = top
            if n == 0 {
                zb[n] = true
                zflat[n] = top
            } else {
                zb[n] = false
                zhi[n] = cff_wrap(zhi[n] + cfh_twice(self.darken_y))
                zlo[n] = cff_wrap(zlo[n] + cfh_twice(self.darken_y))
                zflat[n] = zlo[n]
            }
            n += 1
        }
        i += 1
    }
    i = 0
    for i < params.other_blues.len && i < CFH_MAX_OTHER_BLUES {
        var bottom = params.other_blues.v[2 * i]
        var top = params.other_blues.v[2 * i + 1]
        var height = cff_wrap(top - bottom)
        if height >= 0 {
            max_zone_height = cfh_max(max_zone_height, height)
            zb[n] = true
            zlo[n] = bottom
            zhi[n] = top
            zflat[n] = top
            n += 1
        }
        i += 1
    }
    var units_per_pixel = cff_div(65536, self.scale)
    var z = 0
    for z < n {
        var flat = zflat[z]
        var min_diff = CFH_FIXED_MAX
        if zb[z] {
            var k = 0
            for k < params.family_other_blues.len {
                var family_flat = params.family_other_blues.v[2 * k + 1]
                var diff = cfh_abs(cff_wrap(flat - family_flat))
                if diff < min_diff && diff < units_per_pixel {
                    zflat[z] = family_flat
                    min_diff = diff
                    if diff == 0 { break }
                }
                k += 1
            }
            if params.family_blues.len > 0 {
                var family_flat = params.family_blues.v[1]
                var diff = cfh_abs(cff_wrap(flat - family_flat))
                if diff < min_diff && diff < units_per_pixel { zflat[z] = family_flat }
            }
        } else {
            var k = 1
            for k < params.family_blues.len {
                var family_flat = cff_wrap(params.family_blues.v[2 * k] + cfh_twice(self.darken_y))
                var diff = cfh_abs(cff_wrap(flat - family_flat))
                if diff < min_diff && diff < units_per_pixel {
                    zflat[z] = family_flat
                    min_diff = diff
                    if diff == 0 { break }
                }
                k += 1
            }
        }
        z += 1
    }
    if max_zone_height > 0 && self.blue_scale > cff_div(65536, max_zone_height) { self.blue_scale = cff_div(65536, max_zone_height) }
    if self.scale < self.blue_scale {
        self.suppress_overshoot = true
        self.boost = cff_wrap(39322 - cff_mul_div(39322, self.scale, self.blue_scale))
        self.boost = cfh_min(self.boost, 0x7FFF)
    }
    if self.darken_y != 0 { self.boost = 0 }
    z = 0
    for z < n {
        var boost = self.boost
        if zb[z] { boost = cff_wrap(-boost) }
        zds[z] = cfh_round(cff_wrap(cff_mul(zflat[z], self.scale) + boost))
        z += 1
    }
    self.z_bottom = zb
    self.z_cs_bottom = zlo
    self.z_cs_top = zhi
    self.z_ds_flat = zds
    self.zone_count = n
}

// Hint: an edge of a stem, in charstring space (cs) and device space (ds).
type cfh_hint_t = struct {
    int flags
    int index
    int cs
    int ds
    int scale
}

fn cfh_hint_t.is_valid(self):bool { return self.flags != 0 }
fn cfh_hint_t.is_bottom(self):bool { return (self.flags & (CFH_GHOST_BOTTOM | CFH_PAIR_BOTTOM)) != 0 }
fn cfh_hint_t.is_top(self):bool { return (self.flags & (CFH_GHOST_TOP | CFH_PAIR_TOP)) != 0 }
fn cfh_hint_t.is_pair(self):bool { return (self.flags & (CFH_PAIR_BOTTOM | CFH_PAIR_TOP)) != 0 }
fn cfh_hint_t.is_pair_top(self):bool { return (self.flags & CFH_PAIR_TOP) != 0 }
fn cfh_hint_t.is_locked(self):bool { return (self.flags & CFH_LOCKED) != 0 }
fn cfh_hint_t.is_synthetic(self):bool { return (self.flags & CFH_SYNTHETIC) != 0 }

// HintState::capture: snaps a stem's edges to a blue zone they fall in.
fn cff_hint_state_t.capture(*self, ptr<cfh_hint_t> bottom, ptr<cfh_hint_t> top):bool {
    var fuzz = self.blue_fuzz
    var captured = false
    var adjustment = 0
    var z = 0
    for z < self.zone_count {
        var lo = self.z_cs_bottom[z]
        var hi = self.z_cs_top[z]
        var ds_flat = self.z_ds_flat[z]
        if self.z_bottom[z] && bottom.is_bottom() && cff_wrap(lo - fuzz) <= bottom.cs && bottom.cs <= cff_wrap(hi + fuzz) {
            if self.suppress_overshoot {
                adjustment = ds_flat
            } else if cff_wrap(hi - bottom.cs) >= self.blue_shift {
                adjustment = cfh_min(cfh_round(bottom.ds), cff_wrap(ds_flat - 65536))
            } else {
                adjustment = cfh_round(bottom.ds)
            }
            adjustment = cff_wrap(adjustment - bottom.ds)
            captured = true
            break
        }
        if !self.z_bottom[z] && top.is_top() && cff_wrap(lo - fuzz) <= top.cs && top.cs <= cff_wrap(hi + fuzz) {
            if self.suppress_overshoot {
                adjustment = ds_flat
            } else if cff_wrap(top.cs - lo) >= self.blue_shift {
                adjustment = cfh_max(cfh_round(top.ds), cff_wrap(ds_flat + 65536))
            } else {
                adjustment = cfh_round(top.ds)
            }
            adjustment = cff_wrap(adjustment - top.ds)
            captured = true
            break
        }
        z += 1
    }
    if captured {
        if bottom.is_valid() {
            bottom.ds = cff_wrap(bottom.ds + adjustment)
            bottom.flags = bottom.flags | CFH_LOCKED
        }
        if top.is_valid() {
            top.ds = cff_wrap(top.ds + adjustment)
            top.flags = top.flags | CFH_LOCKED
        }
    }
    return captured
}

type cfh_stem_t = struct {
    bool is_used
    int min
    int max
    int ds_min
    int ds_max
}

// Hint::setup: the bottom or top edge of `stem`.
fn cfh_hint_setup(cfh_stem_t stem, int index, int origin, int scale, int darken_y, bool is_bottom):cfh_hint_t {
    var h = cfh_hint_t{}
    var width = cff_wrap(stem.max - stem.min)
    if width == -21 * 65536 {
        if is_bottom {
            h.cs = stem.max
            h.flags = CFH_GHOST_BOTTOM
        }
    } else if width == -20 * 65536 {
        if !is_bottom {
            h.cs = stem.min
            h.flags = CFH_GHOST_TOP
        }
    } else if width < 0 {
        if is_bottom {
            h.cs = stem.max
            h.flags = CFH_PAIR_BOTTOM
        } else {
            h.cs = stem.min
            h.flags = CFH_PAIR_TOP
        }
    } else {
        if is_bottom {
            h.cs = stem.min
            h.flags = CFH_PAIR_BOTTOM
        } else {
            h.cs = stem.max
            h.flags = CFH_PAIR_TOP
        }
    }
    if h.is_top() { h.cs = cff_wrap(h.cs + cfh_twice(darken_y)) }
    h.cs = cff_wrap(h.cs + origin)
    h.scale = scale
    h.index = index
    if h.flags != 0 && stem.is_used {
        if h.is_top() { h.ds = stem.ds_max } else { h.ds = stem.ds_min }
        h.flags = h.flags | CFH_LOCKED
    } else {
        h.ds = cff_mul(h.cs, scale)
    }
    return h
}

// HintMap: the edges in force, sorted, each with the scale to the next.
type cfh_map_t = struct {
    vec<cfh_hint_t> edges
    int len
    bool is_valid
    int scale
}

fn cfh_map_new(int scale):cfh_map_t {
    return cfh_map_t{edges: vec<cfh_hint_t>.alloc(&ac.heap, cfh_hint_t{}, CFH_MAX_HINTS), scale: scale}
}

fn cfh_map_t.reset(*self, int scale) {
    self.len = 0
    self.is_valid = false
    self.scale = scale
}

fn cfh_map_t.transform(*self, int coord):int {
    if self.len == 0 { return cff_mul(coord, self.scale) }
    var limit = self.len - 1
    var i = 0
    for i < limit && coord >= self.edges[i + 1].cs {
        i += 1
    }
    for i > 0 && coord < self.edges[i].cs {
        i -= 1
    }
    var first = self.edges[0]
    if i == 0 && coord < first.cs { return cff_wrap(cff_mul(cff_wrap(coord - first.cs), self.scale) + first.ds) }
    var edge = self.edges[i]
    return cff_wrap(cff_mul(cff_wrap(coord - edge.cs), edge.scale) + edge.ds)
}

fn cfh_map_t.insert(*self, cfh_hint_t bottom, cfh_hint_t top, ptr<cfh_map_t> initial) {
    var is_pair = true
    var first = bottom
    if !bottom.is_valid() {
        is_pair = false
        first = top
    } else if !top.is_valid() {
        is_pair = false
    }
    var second = top
    if is_pair && top.cs < bottom.cs { return }
    var edge_count = 1
    if is_pair { edge_count = 2 }
    if self.len + edge_count > CFH_MAX_HINTS { return }
    var at = 0
    for at < self.len {
        if self.edges[at].cs >= first.cs { break }
        at += 1
    }
    if at < self.len {
        var current = self.edges[at]
        if current.cs == first.cs || (is_pair && current.cs <= second.cs) || current.is_pair_top() { return }
    }
    if !first.is_locked() && initial != null {
        if is_pair {
            var mid = initial.transform(cfh_midpoint(first.cs, second.cs))
            var half_width = cff_mul(cfh_half(cff_wrap(second.cs - first.cs)), self.scale)
            first.ds = cff_wrap(mid - half_width)
            second.ds = cff_wrap(mid + half_width)
        } else {
            first.ds = initial.transform(first.cs)
        }
    }
    if at > 0 && first.ds < self.edges[at - 1].ds { return }
    if at < self.len && ((is_pair && second.ds > self.edges[at].ds) || first.ds > self.edges[at].ds) { return }
    if at != self.len {
        var src = self.len - 1
        var dst = self.len + edge_count - 1
        for true {
            self.edges[dst] = self.edges[src]
            if src == at { break }
            src -= 1
            dst -= 1
        }
    }
    self.edges[at] = first
    if is_pair { self.edges[at + 1] = second }
    self.len += edge_count
}

// HintMap::adjust: edges moved to whole pixels where counters allow.
fn cfh_map_t.adjust(*self) {
    [int; 96] saved_j = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    [int; 96] saved_v = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var saved_count = 0
    var i = 0
    var limit = self.len
    for i < limit {
        var is_pair = self.edges[i].is_pair()
        var j = i
        if is_pair { j = i + 1 }
        if !self.edges[i].is_locked() {
            var frac_down = cfh_fract(self.edges[i].ds)
            var frac_up = cfh_fract(self.edges[j].ds)
            var down_move_down = cff_wrap(-frac_down)
            var up_move_down = cff_wrap(-frac_up)
            var down_move_up = 0
            if frac_down != 0 { down_move_up = 65536 - frac_down }
            var up_move_up = 0
            if frac_up != 0 { up_move_up = 65536 - frac_up }
            var move_up = cfh_min(down_move_up, up_move_up)
            var move_down = cfh_max(down_move_down, up_move_down)
            var save_edge = false
            var adjustment = 0
            if j >= self.len - 1 || self.edges[j + 1].ds >= cff_wrap(cff_wrap(self.edges[j].ds + move_up) + CFH_MIN_COUNTER) {
                if i == 0 || self.edges[i - 1].ds <= cff_wrap(cff_wrap(self.edges[i].ds + move_down) - CFH_MIN_COUNTER) {
                    if cff_wrap(-move_down) < move_up { adjustment = move_down } else { adjustment = move_up }
                } else {
                    adjustment = move_up
                }
            } else if i == 0 || self.edges[i - 1].ds <= cff_wrap(cff_wrap(self.edges[i].ds + move_down) - CFH_MIN_COUNTER) {
                adjustment = move_down
                save_edge = move_up < cff_wrap(-move_down)
            } else {
                adjustment = 0
                save_edge = true
            }
            if save_edge && j < self.len - 1 && !self.edges[j + 1].is_locked() {
                saved_j[saved_count] = j
                saved_v[saved_count] = cff_wrap(move_up - adjustment)
                saved_count += 1
            }
            var ei = self.edges[i]
            ei.ds = cff_wrap(ei.ds + adjustment)
            self.edges[i] = ei
            if is_pair {
                var ej = self.edges[j]
                ej.ds = cff_wrap(ej.ds + adjustment)
                self.edges[j] = ej
            }
        }
        if i > 0 && self.edges[i].cs != self.edges[i - 1].cs {
            var a = self.edges[i]
            var b = self.edges[i - 1]
            b.scale = cff_div(cff_wrap(a.ds - b.ds), cff_wrap(a.cs - b.cs))
            self.edges[i - 1] = b
        }
        if is_pair {
            if self.edges[j].cs != self.edges[j - 1].cs {
                var a2 = self.edges[j]
                var b2 = self.edges[j - 1]
                b2.scale = cff_div(cff_wrap(a2.ds - b2.ds), cff_wrap(a2.cs - b2.cs))
                self.edges[j - 1] = b2
            }
            i += 1
        }
        i += 1
    }
    var k = saved_count - 1
    for k >= 0 {
        var j = saved_j[k]
        var adjustment = saved_v[k]
        if self.edges[j + 1].ds >= cff_wrap(cff_wrap(self.edges[j].ds + adjustment) + CFH_MIN_COUNTER) {
            var ej = self.edges[j]
            ej.ds = cff_wrap(ej.ds + adjustment)
            self.edges[j] = ej
            if ej.is_pair() {
                var ep = self.edges[j - 1]
                ep.ds = cff_wrap(ep.ds + adjustment)
                self.edges[j - 1] = ep
            }
        }
        k -= 1
    }
}

// HintMask: which stems are in force; bit 0 is the high bit of the first byte.
type cfh_mask_t = struct {
    [int; 12] m
    bool is_valid
}

fn cfh_mask_all():cfh_mask_t {
    return cfh_mask_t{m: [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255], is_valid: true}
}

fn cfh_mask_t.get(self, int bit):bool { return (self.m[bit >> 3] & (1 << (7 - (bit & 7)))) != 0 }

fn cfh_mask_t.clear(*self, int bit) {
    self.m[bit >> 3] = self.m[bit >> 3] & ~(1 << (7 - (bit & 7)))
}

fn cfh_mask_eq(cfh_mask_t a, cfh_mask_t b):bool {
    if a.is_valid != b.is_valid { return false }
    var i = 0
    for i < CFH_MASK_SIZE {
        if a.m[i] != b.m[i] { return false }
        i += 1
    }
    return true
}

// HintMask::new: none when the mask is longer than 96 stems.
fn cfh_mask_from(anyptr data, int len, int at, int n):cfh_mask_t {
    if n > CFH_MASK_SIZE { return cfh_mask_all() }
    var mask = cfh_mask_t{is_valid: true}
    var i = 0
    for i < n {
        mask.m[i] = cff_u8(data, len, at + i)
        i += 1
    }
    return mask
}

// HintMap::build: the edges of the stems `mask` turns on, captured by blue zones, then adjusted.
fn cfh_map_t.build(*self, ptr<cff_hint_state_t> state, cfh_mask_t mask_in, ptr<cfh_map_t> initial, vec<cfh_stem_t> stems, int stem_count, int origin, bool is_initial) {
    var scale = state.scale
    var darken_y = 0
    if !is_initial && initial != null && !initial.is_valid {
        initial.build(state, cfh_mask_all(), null, stems, stem_count, origin, true)
    }
    self.len = 0
    self.is_valid = false
    var mask = mask_in
    if !mask.is_valid { mask = cfh_mask_all() }
    if state.do_em_box_hints {
        var bottom = cfh_hint_t{cs: CFH_ICF_BOTTOM - CFH_EPSILON, scale: scale, flags: CFH_GHOST_BOTTOM | CFH_LOCKED | CFH_SYNTHETIC}
        bottom.ds = cff_wrap(cfh_round(cff_mul(bottom.cs, scale)) - CFH_MIN_COUNTER)
        var top = cfh_hint_t{cs: cff_wrap(cff_wrap(CFH_ICF_TOP + CFH_EPSILON) + cfh_twice(state.darken_y)), scale: scale, flags: CFH_GHOST_TOP | CFH_LOCKED | CFH_SYNTHETIC}
        top.ds = cff_wrap(cfh_round(cff_mul(top.cs, scale)) + CFH_MIN_COUNTER)
        self.insert(bottom, cfh_hint_t{}, initial)
        self.insert(cfh_hint_t{}, top, initial)
    }
    var tmp = mask
    var i = 0
    for i < stem_count {
        if tmp.get(i) {
            var bottom = cfh_hint_setup(stems[i], i, origin, scale, darken_y, true)
            var top = cfh_hint_setup(stems[i], i, origin, scale, darken_y, false)
            if bottom.is_locked() || top.is_locked() || state.capture(&bottom, &top) {
                if is_initial { self.insert(bottom, top, null) } else { self.insert(bottom, top, initial) }
                tmp.clear(i)
            }
        }
        i += 1
    }
    if is_initial {
        if self.len == 0 || self.edges[0].cs > 0 || self.edges[self.len - 1].cs < 0 {
            var edge = cfh_hint_t{flags: CFH_GHOST_BOTTOM | CFH_LOCKED | CFH_SYNTHETIC, scale: scale}
            self.insert(edge, cfh_hint_t{}, null)
        }
    } else {
        i = 0
        for i < stem_count {
            if tmp.get(i) {
                var bottom2 = cfh_hint_setup(stems[i], i, origin, scale, darken_y, true)
                var top2 = cfh_hint_setup(stems[i], i, origin, scale, darken_y, false)
                self.insert(bottom2, top2, initial)
            }
            i += 1
        }
    }
    self.adjust()
    if !is_initial {
        var k = 0
        for k < self.len {
            var edge = self.edges[k]
            if !edge.is_synthetic() {
                var stem = stems[edge.index]
                if edge.is_top() { stem.ds_max = edge.ds } else { stem.ds_min = edge.ds }
                stem.is_used = true
                stems[edge.index] = stem
            }
            k += 1
        }
    }
    self.is_valid = true
}

// HintingSink's state between the charstring and the filter.
pub type cff_hint_sink_t = struct {
    ptr<cff_hint_state_t> state
    vec<cfh_stem_t> stems
    int stem_count
    cfh_mask_t mask
    cfh_map_t initial_map
    cfh_map_t map
    // A scratch map for counter masks.
    cfh_map_t counter_map
    bool has_start
    int start_x
    int start_y
    bool has_pending
    [int; 4] pending
    // HintedTransformingSink: the font matrix, applied in 26.6.
    bool has_matrix
    [int; 6] m
}

fn cff_hint_sink_new(ptr<cff_hint_state_t> state):cff_hint_sink_t {
    return cff_hint_sink_t{
        state: state,
        stems: vec<cfh_stem_t>.alloc(&ac.heap, cfh_stem_t{}, CFH_MAX_HINTS),
        mask: cfh_mask_all(),
        initial_map: cfh_map_new(state.scale),
        map: cfh_map_new(state.scale),
        counter_map: cfh_map_new(state.scale),
    }
}

fn cff_hint_sink_t.release(*self) {
    self.stems.deinit()
    self.initial_map.edges.deinit()
    self.map.edges.deinit()
    self.counter_map.edges.deinit()
}

fn cff_hint_sink_t.add_stem(*self, int min, int max) {
    var index = self.stem_count
    if index >= CFH_MAX_HINTS || self.map.is_valid { return }
    self.stems[index] = cfh_stem_t{min: min, max: max}
    self.stem_count = index + 1
}

pub fn cff_hint_sink_t.clear_hints(*self) {
    self.stem_count = 0
    var hm = &self.map
    hm.reset(self.state.scale)
    var initial = &self.initial_map
    initial.reset(self.state.scale)
    self.mask = cfh_mask_all()
}

fn cff_hint_sink_t.hint(*self, int coord):int {
    var hm = &self.map
    if !hm.is_valid { hm.build(self.state, self.mask, &self.initial_map, self.stems, self.stem_count, 0, false) }
    return cfh_trunc(hm.transform(coord))
}

fn cff_hint_sink_t.scale(*self, int coord):int { return cfh_trunc(cff_mul(coord, self.state.scale)) }

// The charstring's hstem pairs to the hinter (Evaluator's HStem loop).
fn cff_eval_t.hint_stems(*self) {
    var i = 0
    if (self.top & 1) != 0 && !self.seen_width { i = 1 }
    var u = 0
    for i < self.top {
        var p = self.pair(i)
        u = cff_wrap(u + p[0])
        var v = cff_wrap(u + p[1])
        self.hint.add_stem(u, v)
        u = v
        i += 2
    }
}

// hint_mask and counter_mask: the mask bytes at `at`.
fn cff_eval_t.hint_mask_at(*self, bool is_hint, int at, int n) {
    var h = self.hint
    var mask = cfh_mask_from(self.data, self.len, at, n)
    if is_hint {
        if !cfh_mask_eq(mask, h.mask) {
            h.mask = mask
            var hm = &h.map
            hm.is_valid = false
        }
        return
    }
    // A counter mask builds a map only for what it leaves in the stems.
    var counter = &h.counter_map
    counter.reset(h.state.scale)
    counter.build(h.state, mask, &h.initial_map, h.stems, h.stem_count, 0, false)
}

// Downstream of the hinter: the font matrix in 26.6, then the filter.
fn cff_eval_t.hint_xy(*self, int x, int y):(int, int) {
    var h = self.hint
    if !h.has_matrix { return (x, y) }
    var bx = x >> 10
    var by = y >> 10
    var cx = cff_wrap(cff_wrap(cff_mul(h.m[0], bx) + cff_mul(h.m[2], by)) + h.m[4])
    var cy = cff_wrap(cff_wrap(cff_mul(h.m[1], bx) + cff_mul(h.m[3], by)) + h.m[5])
    return (cff_wrap(cx << 10), cff_wrap(cy << 10))
}

fn cff_eval_t.hint_emit_line(*self, int x, int y) {
    var p = self.hint_xy(x, y)
    self.nop_line(p[0], p[1])
}

// HintingSink::maybe_close_subpath.
fn cff_eval_t.hint_close_subpath(*self) {
    var h = self.hint
    var had_start = h.has_start
    var had_pending = h.has_pending
    h.has_start = false
    h.has_pending = false
    if had_start && had_pending {
        if h.start_x != h.pending[0] || h.start_y != h.pending[1] { self.hint_emit_line(h.pending[2], h.pending[3]) }
        self.nop_close()
    } else if had_start {
        self.nop_close()
    }
}

fn cff_eval_t.hint_flush_line(*self) {
    var h = self.hint
    if h.has_pending {
        h.has_pending = false
        self.hint_emit_line(h.pending[2], h.pending[3])
    }
}

fn cff_eval_t.hint_move(*self, int x, int y) {
    self.hint_close_subpath()
    var h = self.hint
    h.has_start = true
    h.start_x = x
    h.start_y = y
    var dx = h.scale(x)
    var dy = h.hint(y)
    var p = self.hint_xy(dx, dy)
    self.nop_move(p[0], p[1])
}

fn cff_eval_t.hint_line(*self, int x, int y) {
    self.hint_flush_line()
    var h = self.hint
    var dx = h.scale(x)
    var dy = h.hint(y)
    h.has_pending = true
    h.pending[0] = x
    h.pending[1] = y
    h.pending[2] = dx
    h.pending[3] = dy
}

fn cff_eval_t.hint_curve(*self, int x0, int y0, int x1, int y1, int x, int y) {
    self.hint_flush_line()
    var h = self.hint
    var ax = h.scale(x0)
    var ay = h.hint(y0)
    var bx = h.scale(x1)
    var by = h.hint(y1)
    var ex = h.scale(x)
    var ey = h.hint(y)
    var a = self.hint_xy(ax, ay)
    var b = self.hint_xy(bx, by)
    var e = self.hint_xy(ex, ey)
    self.nop_curve(a[0], a[1], b[0], b[1], e[0], e[1])
}

// ---------------------------------------------------------------------------
// PostScriptHinter (scaler/postscript.rs)
// ---------------------------------------------------------------------------

// Subfonts hinted ahead.
const CFF_CACHED_SUBFONTS = 8

// HintedSubfont: a subfont with its hint state at the scaler's size.
type cff_hinted_subfont_t = struct {
    bool ok
    cff_sub_t sub
    cff_transform_t transform
    cff_hint_state_t state
}

pub type cff_ps_hinter_t = struct {
    f32 ppem
    font_coords_t coords
    vec<cff_hinted_subfont_t> subfonts
}

pub fn cff_ps_hinter_t.release(*self) {
    self.subfonts.deinit()
}

// CffFontRef::subfont_hinted: the subfont and its private dict's hinting parameters.
fn cff_subfont_hinted(font_sfnt_t f, cff_font_t c, int index, font_coords_t coords, vec<int> values, vec<bool> fixed, ptr<cff_hint_params_t> params):cff_sub_t {
    var data = f.data
    var len = f.len
    var table_len = c.limit - c.table
    var sub = cff_sub_t{}
    var start = c.private_start
    var end = c.private_end
    if c.kind != 0 {
        var dict = cff_index_get(data, len, c.fdarray, index)
        if dict[0] < 0 { return cff_sub_t{} }
        var has_range = false
        var pstart = 0
        var psize = 0
        var d = cff_dict_open(data, len, dict[0], dict[1] - dict[0], values, fixed, false)
        for true {
            var op = d.next()
            if op == CFF_DICT_DONE { break }
            if op == CFF_DICT_ERR { return cff_sub_t{} }
            if op == 18 {
                has_range = true
                pstart = d.b
                psize = d.a
            } else if op == 1207 {
                sub.has_matrix = true
                sub.matrix = d.matrix
            }
        }
        if !has_range || pstart < 0 || psize < 0 || pstart + psize > table_len { return cff_sub_t{} }
        start = c.table + pstart
        end = start + psize
    }
    if start < c.table || end > c.limit || end < start { return cff_sub_t{} }
    var p = cff_dict_open(data, len, start, end - start, values, fixed, false)
    p.blend = cff_blend_state(f, c, 0, coords)
    p.has_blend = p.blend.ok
    var rel = start - c.table
    for true {
        var op = p.next()
        if op == CFF_DICT_DONE { break }
        if op == 19 {
            if p.a < 0 && rel + p.a >= 0 { return cff_sub_t{} }
            sub.subrs = (rel + p.a) & 0xFFFFFFFF
        } else if op == 22 {
            sub.vs_index = p.a
        } else if op == 6 {
            params.blues = cff_blues_from(p.values, p.fixed, p.argc)
        } else if op == 8 {
            params.family_blues = cff_blues_from(p.values, p.fixed, p.argc)
        } else if op == 7 {
            params.other_blues = cff_blues_from(p.values, p.fixed, p.argc)
        } else if op == 9 {
            params.family_other_blues = cff_blues_from(p.values, p.fixed, p.argc)
        } else if op == 1209 || op == 1210 || op == 1211 {
            var v = p.a
            if op == 1209 { params.blue_scale = v } else if op == 1210 { params.blue_shift = v } else { params.blue_fuzz = v }
        } else if op == 1217 {
            params.language_group = p.a
        }
    }
    sub.ok = true
    return sub
}

// HintedSubfont::new.
fn cff_hinted_subfont(font_sfnt_t f, cff_font_t c, int index, font_coords_t coords, f32 ppem, vec<int> values, vec<bool> fixed):cff_hinted_subfont_t {
    var params = cff_hint_params_default()
    var sub = cff_subfont_hinted(f, c, index, coords, values, fixed, &params)
    if !sub.ok { return cff_hinted_subfont_t{} }
    var t = cff_transform(c, sub, ppem)
    // scale_for_hinting: the 26.6 scale as 16.16 pixels.
    var scale = 65536
    if t.scaled { scale = t.scale }
    var hint_scale = (scale + 32) / 64
    if scale > 0x7FFFFFFF - 32 { hint_scale = 0x7FFFFFFF / 64 }
    return cff_hinted_subfont_t{ok: true, sub: sub, transform: t, state: cff_hint_state_new(params, hint_scale)}
}

// PostScriptHinter::reconfigure.
pub fn cff_ps_hinter_t.reconfigure(*self, font_sfnt_t f, font_coords_t coords, f32 ppem) {
    self.ppem = ppem
    self.coords = coords
    self.subfonts.deinit()
    self.subfonts = vec<cff_hinted_subfont_t>.alloc(&ac.heap, cff_hinted_subfont_t{}, 0)
    var values = vec<int>.alloc(&ac.heap, 0, CFF_MAX_STACK)
    var fixed = vec<bool>.alloc(&ac.heap, false, CFF_MAX_STACK)
    var c = cff_open(f, values, fixed)
    if c.ok {
        var count = 1
        if c.kind != 0 && c.fdarray.count > 1 { count = c.fdarray.count }
        if count > CFF_CACHED_SUBFONTS { count = CFF_CACHED_SUBFONTS }
        var i = 0
        for i < count {
            self.subfonts.push(cff_hinted_subfont(f, c, i, coords, ppem, values, fixed))
            i += 1
        }
    }
    values.deinit()
    fixed.deinit()
}

// PostScriptHinter::draw: the hinted outline of `glyph` in pixels, y down.
pub fn cff_ps_hinter_t.outline_px(*self, font_sfnt_t f, u16 glyph):outline_glyph_option_t {
    var gid = glyph as int
    if !f.ok || gid >= f.num_glyphs || f.units_per_em <= 0 { return outline_glyph_option_t{} }
    var values = vec<int>.alloc(&ac.heap, 0, CFF_MAX_STACK)
    var fixed = vec<bool>.alloc(&ac.heap, false, CFF_MAX_STACK)
    var out = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    var e = cff_eval_t{data: f.data, len: f.len, values: values, fixed: fixed, out: out}
    var drawn = e.draw_hinted(f, gid, self)
    values.deinit()
    fixed.deinit()
    if !drawn {
        e.out.deinit()
        return outline_glyph_option_t{}
    }
    var cmds = e.out
    var i = 0
    for i < cmds.len() {
        var cmd = cmds[i]
        cmd.y0 = -cmd.y0
        cmd.y1 = -cmd.y1
        cmd.y2 = -cmd.y2
        cmds[i] = cmd
        i += 1
    }
    var advance = font_var_advance(f, glyph, self.coords) / (f.units_per_em as f32)
    return outline_glyph_option_t{ok: true, value: outline_glyph_t{outline: cmds, advance: advance, pixels: true}}
}

// The charstring of `gid` through the hinter (PostScriptHinter::draw's evaluate_charstring).
fn cff_eval_t.draw_hinted(*self, font_sfnt_t f, int gid, ptr<cff_ps_hinter_t> hinter):bool {
    var c = cff_open(f, self.values, self.fixed)
    if !c.ok { return false }
    var fd = cff_subfont_index(f, c, gid)
    if fd < 0 { return false }
    var hs = cff_hinted_subfont_t{}
    if fd < hinter.subfonts.len() {
        hs = hinter.subfonts[fd]
        if !hs.ok { return false }
    } else {
        hs = cff_hinted_subfont(f, c, fd, hinter.coords, hinter.ppem, self.values, self.fixed)
        if !hs.ok { return false }
    }
    var sub = hs.sub
    self.font = c
    self.blend = cff_blend_state(f, c, sub.vs_index, hinter.coords)
    self.has_blend = self.blend.ok
    if sub.subrs != 0 {
        if sub.subrs > c.limit - c.table { return false }
        self.subrs = cff_index_new(f.data, f.len, c.table + sub.subrs, c.limit, c.is_cff2)
        if !self.subrs.ok { return false }
    }
    self.subr_bias = cff_subr_bias(self.subrs.count)
    self.gsubrs = c.gsubrs
    self.gsubr_bias = cff_subr_bias(c.gsubrs.count)
    var cs = cff_index_get(f.data, f.len, c.charstrings, gid)
    if cs[0] < 0 { return false }
    var state = hs.state
    var sink = cff_hint_sink_new(&state)
    sink.has_matrix = hs.transform.has_matrix
    sink.m = hs.transform.m
    self.hint = &sink
    cff_zero(self.values, self.fixed)
    var seen = self.run(cs[0], cs[1], 0)
    if !self.failed && !seen {
        var none = 0
        self.operator(14, &none, 0, 0)
    }
    var ok = self.finish()
    self.hint = null
    sink.release()
    return ok
}
