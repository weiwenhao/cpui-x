import cpui.icons as icons
import cpui.testkit as tk
import allocator as ac
import libc

// Port of cpui-icons/src/tests.rs, one function per Rust test.

const GRID = 24.0

fn in_grid(f32 x, f32 y):bool {
    return x >= 0.0 && x <= GRID && y >= 0.0 && y <= GRID
}

// f32::to_radians.
fn radians(f32 degrees):f32 {
    return degrees * (3.141592653589793 as f32 / 180.0 as f32)
}

fn every_icon_has_shapes_inside_the_grid() {
    var empty = 0
    var outside = 0
    var i = 0
    for i < icons.icon_count() {
        var shapes = icons.icon_shapes(i)
        if shapes.len() == 0 { empty += 1 }
        var k = 0
        for k < shapes.len() {
            var s = shapes[k]
            if s.kind == icons.ICON_SHAPE_LINE {
                if !in_grid(s.ax, s.ay) || !in_grid(s.bx, s.by) { outside += 1 }
            } else if s.kind == icons.ICON_SHAPE_CIRCLE {
                if !in_grid(s.ax - s.radius, s.ay - s.radius) || !in_grid(s.ax + s.radius, s.ay + s.radius) || !in_grid(s.ax, s.ay) { outside += 1 }
            } else {
                // The ends, the middle and the quarter points of the arc as drawn.
                var t = 0
                for t < 5 {
                    var angle = radians(s.start + (s.end - s.start) * ((t as f32) * 0.25))
                    if !in_grid(s.ax + s.radius * libc.cosf(angle), s.ay + s.radius * libc.sinf(angle)) { outside += 1 }
                    t += 1
                }
            }
            k += 1
        }
        i += 1
    }
    tk.check(empty == 0, 'every icon has shapes')
    tk.check(outside == 0, tk.cat('every icon has shapes inside the grid; outside: ', tk.itoa(outside)))
}

fn arcs_run_clockwise() {
    var bad = 0
    var i = 0
    for i < icons.icon_count() {
        var shapes = icons.icon_shapes(i)
        var k = 0
        for k < shapes.len() {
            if shapes[k].kind == icons.ICON_SHAPE_ARC && !(shapes[k].end > shapes[k].start) { bad += 1 }
            k += 1
        }
        i += 1
    }
    tk.check(bad == 0, 'arcs run clockwise')
}

fn names_and_keywords_are_unique_and_present() {
    var no_keywords = 0
    var twice = 0
    var i = 0
    for i < icons.icon_count() {
        var keywords = vec<string>.alloc(&ac.heap, '', 0)
        if icons.icon_keywords_into(i, &keywords) == 0 { no_keywords += 1 }
        var name = icons.icon_name(i)
        var j = 0
        for j < i {
            if icons.icon_name(j) == name { twice += 1 }
            j += 1
        }
        i += 1
    }
    tk.check(no_keywords == 0, 'every icon has keywords')
    tk.check(twice == 0, 'no icon is listed twice')
}

fn count(string hay, string needle):int {
    var n = 0
    var i = 0
    for i + needle.len() <= hay.len() {
        var j = 0
        for j < needle.len() && hay[i + j] == needle[j] {
            j += 1
        }
        if j == needle.len() { n += 1 }
        i += 1
    }
    return n
}

fn ends_with(string hay, string tail):bool {
    if tail.len() > hay.len() { return false }
    var at = hay.len() - tail.len()
    var i = 0
    for i < tail.len() {
        if hay[at + i] != tail[i] { return false }
        i += 1
    }
    return true
}

fn svg_has_one_element_per_shape() {
    var bad = 0
    var i = 0
    for i < icons.icon_count() {
        var svg = icons.icon_svg(i)
        var elements = count(svg, '<line') + count(svg, '<circle') + count(svg, '<path')
        if elements != icons.icon_shapes(i).len() || !ends_with(svg, '</svg>') { bad += 1 }
        i += 1
    }
    tk.check(bad == 0, 'svg has one element per shape')
}

fn whole(f32 edge):bool {
    var d = edge - icons.icon_round_px(edge)
    if d < 0.0 { d = 0.0 - d }
    return d < 0.001
}

fn placement_puts_an_edge_of_a_straight_line_on_a_whole_pixel() {
    var bad = 0
    var n = 12
    for n <= 32 {
        var side = n as f32
        // The width of the icon's size, and one that is not.
        [f32; 2] widths = [icons.ICON_STROKE_WIDTH * side / GRID, 1.25]
        var w = 0
        for w < 2 {
            var width = widths[w]
            var place = icons.icon_placement_t{}
            icons.icon_placement(icons.ICON_MINUS, side, width, &place)
            var y = place.offset_y + 12.0 * place.side / GRID
            if !(whole(y - width / 2.0) || whole(y + width / 2.0)) { bad += 1 }
            w += 1
        }
        n += 1
    }
    tk.check(bad == 0, 'placement puts an edge of a straight line on a whole pixel')
}

fn inside(f32 edge, f32 side):bool {
    return edge >= -0.001 && edge <= side + 0.001
}

fn placement_changes_size_by_at_most_a_pixel_and_does_not_move_a_line_out_of_the_square() {
    var resized = 0
    var moved_out = 0
    var i = 0
    for i < icons.icon_count() {
        var shapes = icons.icon_shapes(i)
        var n = 24
        for n <= 80 {
            var side = (n as f32) / 2.0
            // The width of the icon's size, and strokes thick enough to reach its edge.
            [f32; 2] widths = [icons.ICON_STROKE_WIDTH * side / GRID, side / 4.0]
            var w = 0
            for w < 2 {
                var width = widths[w]
                var place = icons.icon_placement_t{}
                icons.icon_placement(i, side, width, &place)
                var ratio = place.side / side - 1.0
                if ratio < 0.0 { ratio = 0.0 - ratio }
                var diff = place.side - side
                if diff < 0.0 { diff = 0.0 - diff }
                if !(ratio <= 0.02 + 0.0001 && diff <= 1.0 + 0.001) { resized += 1 }
                var unit = place.side / GRID
                var k = 0
                for k < shapes.len() {
                    var s = shapes[k]
                    var lx = 0.0 as f32
                    var ly = 0.0 as f32
                    var hx = 0.0 as f32
                    var hy = 0.0 as f32
                    var skip = false
                    if s.kind == icons.ICON_SHAPE_LINE {
                        lx = s.ax
                        if s.bx < lx { lx = s.bx }
                        ly = s.ay
                        if s.by < ly { ly = s.by }
                        hx = s.ax
                        if s.bx > hx { hx = s.bx }
                        hy = s.ay
                        if s.by > hy { hy = s.by }
                    } else if s.kind == icons.ICON_SHAPE_CIRCLE {
                        lx = s.ax - s.radius
                        ly = s.ay - s.radius
                        hx = s.ax + s.radius
                        hy = s.ay + s.radius
                    } else {
                        // An arc may be a part of a circle larger than the icon.
                        skip = true
                    }
                    if !skip {
                        [f32; 4] vs = [lx, ly, hx, hy]
                        [f32; 4] os = [place.offset_x, place.offset_y, place.offset_x, place.offset_y]
                        [f32; 4] signs = [-1.0, -1.0, 1.0, 1.0]
                        var e = 0
                        for e < 4 {
                            // Where the edge is at the size taken, centered, and after the move.
                            var half = width * place.side / side / 2.0
                            var kept = (side - place.side) / 2.0 + vs[e] * unit + signs[e] * half
                            var moved = os[e] + vs[e] * unit + signs[e] * half
                            if inside(kept, side) && !inside(moved, side) { moved_out += 1 }
                            e += 1
                        }
                    }
                    k += 1
                }
                w += 1
            }
            n += 1
        }
        i += 1
    }
    tk.check(resized == 0, tk.cat('placement changes size by at most a pixel; off: ', tk.itoa(resized)))
    tk.check(moved_out == 0, tk.cat('placement does not move a line out of the square; out: ', tk.itoa(moved_out)))
}

fn rounding_without_std_agrees_with_std() {
    var bad = 0
    var n = -400
    for n <= 400 {
        var v = (n as f32) / 8.0
        if icons.icon_floor_px(v) != libc.floorf(v) { bad += 1 }
        if icons.icon_ceil_px(v) != libc.ceilf(v) { bad += 1 }
        if icons.icon_round_px(v) != libc.roundf(v) { bad += 1 }
        n += 1
    }
    tk.check(bad == 0, 'rounding without std agrees with std')
}

fn main() {
    every_icon_has_shapes_inside_the_grid()
    arcs_run_clockwise()
    names_and_keywords_are_unique_and_present()
    svg_has_one_element_per_shape()
    placement_puts_an_edge_of_a_straight_line_on_a_whole_pixel()
    placement_changes_size_by_at_most_a_pixel_and_does_not_move_a_line_out_of_the_square()
    rounding_without_std_agrees_with_std()
    tk.report('icons_rust')
}
