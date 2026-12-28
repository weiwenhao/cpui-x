mod icons

import allocator as ac

// Port of crates/cpui-icons/src/place.rs: placing an icon on the physical
// pixel grid so straight strokes land on whole pixels. All result structs are
// written through out pointers (no large struct returns / Windows sret).

pub type icon_placement_t = struct {
    f32 side
    f32 offset_x
    f32 offset_y
}

pub type icon_place_pair_t = struct {
    f32 by
    f32 blur
}

pub type icon_fit_result_t = struct {
    f32 size
    f32 offset_x
    f32 offset_y
}

pub type icon_stem_t = struct {
    f32 at
    f32 length
}


fn icons_abs_f32(f32 v):f32 { if v < 0.0 as f32 { return -v }; return v }

// place.rs Pixels: truncating floor/ceil without std, halves away from zero.
pub fn icon_floor_px(f32 v):f32 {
    var whole = (v as i32) as f32
    if whole > v { return whole - 1.0 as f32 }
    return whole
}

pub fn icon_ceil_px(f32 v):f32 {
    var whole = (v as i32) as f32
    if whole < v { return whole + 1.0 as f32 }
    return whole
}

pub fn icon_round_px(f32 v):f32 {
    if v < 0.0 as f32 { return icon_ceil_px(v - 0.5 as f32) }
    return icon_floor_px(v + 0.5 as f32)
}

fn icon_size_at(int i):f32 {
    if i == 0 { return 1.0 as f32 }
    if i == 1 { return 0.99 as f32 }
    if i == 2 { return 1.01 as f32 }
    if i == 3 { return 0.98 as f32 }
    return 1.02 as f32
}

fn icons_stems_blur(vec<icon_stem_t> stems, f32 unit, f32 width, f32 by):f32 {
    var total = 0.0 as f32
    var i = 0
    for i < stems.len() {
        var at = stems[i].at * unit + by
        var a = at - width / 2.0 as f32
        var b = at + width / 2.0 as f32
        var part_a = (a - icon_floor_px(a)) * (icon_ceil_px(a) - a)
        var part_b = (b - icon_floor_px(b)) * (icon_ceil_px(b) - b)
        total = total + stems[i].length * (part_a + part_b)
        i += 1
    }
    return total
}

fn icons_stems_place(vec<icon_stem_t> stems, f32 unit, f32 width, f32 room0, f32 room1, ptr<icon_place_pair_t> out):void {
    var best_by = 0.0 as f32
    var best_blur = icons_stems_blur(stems, unit, width, 0.0 as f32)
    var i = 0
    for i < stems.len() {
        var base = stems[i].at * unit
        var e = 0
        for e < 2 {
            var edge = base - width / 2.0 as f32
            if e == 1 { edge = base + width / 2.0 as f32 }
            var by = icon_round_px(edge) - edge
            if by >= room0 && by <= room1 {
                var blurred = icons_stems_blur(stems, unit, width, by)
                var nearer = blurred < best_blur + 0.001 as f32 && icons_abs_f32(by) < icons_abs_f32(best_by)
                if blurred < best_blur - 0.001 as f32 || nearer {
                    best_by = by
                    best_blur = blurred
                }
            }
            e += 1
        }
        i += 1
    }
    out.by = best_by
    out.blur = best_blur
}

fn icons_reach_extend(ptr<f32> min_x, ptr<f32> max_x, ptr<f32> min_y, ptr<f32> max_y, f32 x, f32 y):void {
    if x < *min_x { *min_x = x }
    if x > *max_x { *max_x = x }
    if y < *min_y { *min_y = y }
    if y > *max_y { *max_y = y }
}

pub fn icon_fit_shapes(vec<icon_shape_t> shapes, f32 side, f32 width, ptr<icon_fit_result_t> out):void {
    var across = vec<icon_stem_t>.alloc(&ac.heap, icon_stem_t{}, 0)
    var down = vec<icon_stem_t>.alloc(&ac.heap, icon_stem_t{}, 0)
    var dots_x = vec<icon_stem_t>.alloc(&ac.heap, icon_stem_t{}, 0)
    var dots_y = vec<icon_stem_t>.alloc(&ac.heap, icon_stem_t{}, 0)
    var min_x = (3.4028235e38 as f32)
    var max_x = (-3.4028235e38 as f32)
    var min_y = (3.4028235e38 as f32)
    var max_y = (-3.4028235e38 as f32)
    var i = 0
    for i < shapes.len() {
        var s = shapes[i]
        if s.kind == ICON_SHAPE_LINE {
            icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.ax, s.ay)
            icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.bx, s.by)
            if s.ax == s.bx {
                across.push(icon_stem_t{at: s.ax, length: icons_abs_f32(s.by - s.ay)})
            }
            if s.ay == s.by {
                down.push(icon_stem_t{at: s.ay, length: icons_abs_f32(s.bx - s.ax)})
            }
        } else {
            if s.kind == ICON_SHAPE_CIRCLE {
                var r = s.radius
                if (width * ICON_GRID / side + 2.0 as f32 * r) * side <= 1.5 as f32 * ICON_GRID {
                    icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.ax, s.ay)
                    dots_x.push(icon_stem_t{at: s.ax, length: 1.0 as f32})
                    dots_y.push(icon_stem_t{at: s.ay, length: 1.0 as f32})
                } else {
                    icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.ax - r, s.ay - r)
                    icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.ax + r, s.ay + r)
                }
            } else {
                var r = s.radius
                icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.ax - r, s.ay - r)
                icons_reach_extend(&min_x, &max_x, &min_y, &max_y, s.ax + r, s.ay + r)
            }
        }
        i += 1
    }
    var width_x = width
    var width_y = width
    if across.len() == 0 && dots_x.len() > 0 {
        var j = 0
        for j < dots_x.len() {
            across.push(dots_x[j])
            j += 1
        }
        width_x = 1.0 as f32
    }
    if down.len() == 0 && dots_y.len() > 0 {
        var j = 0
        for j < dots_y.len() {
            down.push(dots_y[j])
            j += 1
        }
        width_y = 1.0 as f32
    }
    var best_size = 1.0 as f32
    var best_ox = 0.0 as f32
    var best_oy = 0.0 as f32
    var best_blur = (3.4028235e38 as f32)
    var si = 0
    for si < 5 {
        var size = icon_size_at(si)
        if icons_abs_f32(size - 1.0 as f32) * side <= 1.0 as f32 {
            var unit = size * side / ICON_GRID
            var inset = (1.0 as f32 - size) * side / 2.0 as f32
            var shift = inset / unit
            var half = width * ICON_GRID / side / 2.0 as f32
            var moved_a = vec<icon_stem_t>.alloc(&ac.heap, icon_stem_t{}, 0)
            var j = 0
            for j < across.len() {
                moved_a.push(icon_stem_t{at: across[j].at + shift, length: across[j].length})
                j += 1
            }
            var low_a = -((min_x - half) * unit + inset)
            var high_a = side - ((max_x + half) * unit + inset)
            var room0_a = low_a
            if room0_a > 0.0 as f32 { room0_a = 0.0 as f32 }
            var room1_a = high_a
            if room1_a < 0.0 as f32 { room1_a = 0.0 as f32 }
            var pa = icon_place_pair_t{}
            icons_stems_place(moved_a, unit, width_x, room0_a, room1_a, &pa)
            moved_a.deinit()
            var moved_d = vec<icon_stem_t>.alloc(&ac.heap, icon_stem_t{}, 0)
            j = 0
            for j < down.len() {
                moved_d.push(icon_stem_t{at: down[j].at + shift, length: down[j].length})
                j += 1
            }
            var low_d = -((min_y - half) * unit + inset)
            var high_d = side - ((max_y + half) * unit + inset)
            var room0_d = low_d
            if room0_d > 0.0 as f32 { room0_d = 0.0 as f32 }
            var room1_d = high_d
            if room1_d < 0.0 as f32 { room1_d = 0.0 as f32 }
            var pd = icon_place_pair_t{}
            icons_stems_place(moved_d, unit, width_y, room0_d, room1_d, &pd)
            moved_d.deinit()
            var total = pa.blur + pd.blur
            if total < best_blur * 0.9 as f32 {
                best_size = size
                best_ox = pa.by + inset
                best_oy = pd.by + inset
                best_blur = total
            }
        }
        si += 1
    }
    across.deinit()
    down.deinit()
    dots_x.deinit()
    dots_y.deinit()
    out.size = best_size
    out.offset_x = best_ox
    out.offset_y = best_oy
}

// IconName::placement in place.rs; returns false for an unknown icon id.
pub fn icon_placement(int id, f32 side, f32 width, ptr<icon_placement_t> out):bool {
    if !icon_valid(id) { return false }
    var shapes = vec<icon_shape_t>.alloc(&ac.heap, icon_shape_t{}, 0)
    var count = icon_shapes_into(id, &shapes)
    if count <= 0 {
        shapes.deinit()
        return false
    }
    var fit = icon_fit_result_t{}
    icon_fit_shapes(shapes, side, width, &fit)
    out.side = fit.size * side
    out.offset_x = fit.offset_x
    out.offset_y = fit.offset_y
    shapes.deinit()
    return true
}
