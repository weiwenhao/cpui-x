mod render

import allocator as ac

// skrifa 0.50's outline/autohint/metrics/blues.rs: the blue zones of a
// style, measured on the glyphs of its blue strings.

const AH_MAX_BLUES = 8
const AH_BLUE_STRING_MAX_LEN = 51

// BlueZones.
pub const AH_BLUE_TOP = 2
pub const AH_BLUE_SUB_TOP = 4
pub const AH_BLUE_NEUTRAL = 8
pub const AH_BLUE_ADJUSTMENT = 16
pub const AH_BLUE_X_HEIGHT = 32
pub const AH_BLUE_LONG = 64
pub const AH_BLUE_HORIZONTAL = 4
pub const AH_BLUE_RIGHT = 2

fn ah_zones_top_like(int z):bool { return (z & (AH_BLUE_TOP | AH_BLUE_SUB_TOP)) != 0 }

// compute_unscaled_blues: the horizontal and vertical blues of a style.
pub fn ah_compute_unscaled_blues(ptr<ah_shaper_t> shaper, int style, ptr<vec<ah_blue_t>> hblues, ptr<vec<ah_blue_t>> vblues) {
    var group = ah_script_group[ah_style_script[style] as int] as int
    if group == AH_GROUP_DEFAULT {
        ah_compute_default_blues(shaper, style, vblues)
    } else if group == AH_GROUP_CJK {
        ah_compute_cjk_blues(shaper, style, hblues, vblues)
    }
}

// sort_unstable over the first n.
fn ah_sort_ints(ptr<[int; 51]> a, int n) {
    var i = 1
    for i < n {
        var x = (*a)[i]
        var j = i
        for j > 0 && (*a)[j - 1] > x {
            (*a)[j] = (*a)[j - 1]
            j -= 1
        }
        (*a)[j] = x
        i += 1
    }
}

fn ah_wrap_next(int ix, int len):int {
    if ix < len - 1 { return ix + 1 }
    return 0
}

fn ah_compute_default_blues(ptr<ah_shaper_t> shaper, int style, ptr<vec<ah_blue_t>> blues) {
    var buf = ah_unscaled_buf_new()
    [int; 51] flats = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    [int; 51] rounds = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var ctx = shaper.ctx
    var units_per_em = ctx.units_per_em
    var flat_threshold = units_per_em / 14
    var cluster_shaper = shaper.cluster_shaper(style)
    var shaped = vec<int>.alloc(&ac.heap, 0, 0)
    var script = ah_style_script[style] as int
    var first_blue = ah_script_blue_first[script] as int
    var blue_count = ah_script_blue_count[script] as int
    var bi = 0
    for bi < blue_count {
        var blue_zones = ah_blue_zones[first_blue + bi] as int
        var str_at = ah_blue_off[first_blue + bi] as int
        var str_end = str_at + (ah_blue_len[first_blue + bi] as int)
        var ascender = -2147483648
        var descender = 2147483647
        var n_flats = 0
        var n_rounds = 0
        var is_top = (blue_zones & AH_BLUE_TOP) != 0
        var top_like = ah_zones_top_like(blue_zones)
        if (*blues).len() < AH_MAX_BLUES {
            var cstart = str_at
            var ci = str_at
            for ci <= str_end {
                if ci == str_end || ah_chars[ci] == 32 {
                    var best_y_extremum = 2147483647
                    if is_top { best_y_extremum = -2147483648 }
                    var best_is_round = false
                    cluster_shaper.shape(cstart, ci - cstart, &shaped)
                    var gi = 0
                    for gi < shaped.len() {
                        var glyph = shaped[gi]
                        var y_offset = 0
                        gi += 1
                        if glyph == 0 { continue }
                        buf.clear()
                        if !ctx.draw_unscaled(glyph, &buf) { continue }
                        if buf.len() <= 2 { continue }
                        var scan = ah_blue_scan_t{ascender: ascender, descender: descender, y_offset: y_offset}
                        var found = buf.find_last_contour(top_like, &scan)
                        ascender = scan.ascender
                        descender = scan.descender
                        if !found[0] { continue }
                        if !scan.has_best { continue }
                        var c0 = found[1]
                        var clen = found[2] - found[1]
                        var best_point_ix = found[3]
                        var best_y = scan.best_y
                        var xs = buf.xs
                        var ys = buf.ys
                        var fl = buf.flags
                        var best_x = xs[c0 + best_point_ix]
                        var on_point_first = -1
                        var on_point_last = -1
                        if ((fl[c0 + best_point_ix] as int) & 1) != 0 {
                            on_point_first = best_point_ix
                            on_point_last = best_point_ix
                        }
                        var segment_first = best_point_ix
                        var segment_last = best_point_ix
                        // cycle_backward.
                        var k = clen - 1
                        for k >= 0 {
                            var ix = (k + best_point_ix) % clen
                            var dist = ah_abs(ys[c0 + ix] - best_y)
                            if dist > 5 && (ah_abs(xs[c0 + ix] - best_x) <= 20 * dist) { break }
                            segment_first = ix
                            if ((fl[c0 + ix] as int) & 1) != 0 {
                                on_point_first = ix
                                if on_point_last < 0 { on_point_last = ix }
                            }
                            k -= 1
                        }
                        // cycle_forward.
                        var next_ix = 0
                        k = 0
                        for k < clen {
                            var ix = (k + best_point_ix + 1) % clen
                            next_ix = ix
                            var dist = ah_abs(ys[c0 + ix] - best_y)
                            if dist > 5 && (ah_abs(xs[c0 + ix] - best_x) <= 20 * dist) { break }
                            segment_last = ix
                            if ((fl[c0 + ix] as int) & 1) != 0 {
                                on_point_last = ix
                                if on_point_first < 0 { on_point_first = ix }
                            }
                            k += 1
                        }
                        var skip_glyph = false
                        if (blue_zones & AH_BLUE_LONG) != 0 {
                            var length_threshold = units_per_em / 25
                            var dist = ah_abs(xs[c0 + segment_last] - xs[c0 + segment_first])
                            if dist < length_threshold && ah_satisfies_min_long_segment_len(segment_first, segment_last, clen - 1) {
                                var height_threshold = units_per_em / 4
                                var prev_ix = best_point_ix
                                k = clen - 1
                                for k >= 0 {
                                    var ix = (k + best_point_ix) % clen
                                    if xs[c0 + ix] != best_x {
                                        prev_ix = ix
                                        break
                                    }
                                    k -= 1
                                }
                                if prev_ix == best_point_ix {
                                    skip_glyph = true
                                } else {
                                    var is_ltr = xs[c0 + prev_ix] < best_x
                                    var first = segment_last
                                    var last = first
                                    var p_first = -1
                                    var p_last = -1
                                    var hit = false
                                    for true {
                                        if !hit {
                                            first = last
                                            if ((fl[c0 + first] as int) & 1) != 0 {
                                                p_first = first
                                                p_last = first
                                            } else {
                                                p_first = -1
                                                p_last = -1
                                            }
                                            hit = true
                                        }
                                        last = ah_wrap_next(last, clen)
                                        if ah_abs(best_y - ys[c0 + first]) > height_threshold {
                                            hit = false
                                            if last == segment_first { break }
                                            continue
                                        }
                                        var d2 = ah_abs(ys[c0 + last] - ys[c0 + first])
                                        if d2 > 5 && ah_abs(xs[c0 + last] - xs[c0 + first]) <= 20 * d2 {
                                            hit = false
                                            if last == segment_first { break }
                                            continue
                                        }
                                        if ((fl[c0 + last] as int) & 1) != 0 {
                                            p_last = last
                                            if p_first < 0 { p_first = last }
                                        }
                                        var first_x = xs[c0 + first]
                                        var last_x = xs[c0 + last]
                                        var is_cur_ltr = first_x < last_x
                                        var dx = ah_abs(last_x - first_x)
                                        if is_cur_ltr == is_ltr && dx >= length_threshold {
                                            for true {
                                                last = ah_wrap_next(last, clen)
                                                var dy = ah_abs(ys[c0 + last] - ys[c0 + first])
                                                if dy > 5 && ah_abs(xs[c0 + next_ix] - xs[c0 + first]) <= 20 * d2 {
                                                    if last > 0 { last -= 1 } else { last = clen - 1 }
                                                    break
                                                }
                                                p_last = last
                                                if ((fl[c0 + last] as int) & 1) != 0 {
                                                    p_last = last
                                                    if p_first < 0 { p_first = last }
                                                }
                                                if last == segment_first { break }
                                            }
                                            best_y = ys[c0 + first]
                                            segment_first = first
                                            segment_last = last
                                            on_point_first = p_first
                                            on_point_last = p_last
                                            break
                                        }
                                        if last == segment_first { break }
                                    }
                                }
                            }
                        }
                        if !skip_glyph {
                            best_y += y_offset
                            var is_round = false
                            if on_point_first >= 0 && on_point_last >= 0 && ah_abs(xs[c0 + on_point_last] - xs[c0 + on_point_first]) > flat_threshold {
                                is_round = false
                            } else {
                                is_round = ((fl[c0 + segment_first] as int) & 1) == 0 || ((fl[c0 + segment_last] as int) & 1) == 0
                            }
                            if !(is_round && (blue_zones & AH_BLUE_NEUTRAL) != 0) {
                                if is_top {
                                    if best_y > best_y_extremum {
                                        best_y_extremum = best_y
                                        best_is_round = is_round
                                    }
                                } else if best_y < best_y_extremum {
                                    best_y_extremum = best_y
                                    best_is_round = is_round
                                }
                            }
                        }
                    }
                    if best_y_extremum != -2147483648 && best_y_extremum != 2147483647 {
                        if best_is_round {
                            if n_rounds < AH_BLUE_STRING_MAX_LEN {
                                rounds[n_rounds] = best_y_extremum
                                n_rounds += 1
                            }
                        } else if n_flats < AH_BLUE_STRING_MAX_LEN {
                            flats[n_flats] = best_y_extremum
                            n_flats += 1
                        }
                    }
                    cstart = ci + 1
                }
                ci += 1
            }
            if n_flats != 0 || n_rounds != 0 {
                ah_sort_ints(&rounds, n_rounds)
                ah_sort_ints(&flats, n_flats)
                var blue_ref = 0
                var blue_shoot = 0
                if n_flats == 0 {
                    blue_ref = rounds[n_rounds / 2]
                    blue_shoot = blue_ref
                } else if n_rounds == 0 {
                    blue_ref = flats[n_flats / 2]
                    blue_shoot = blue_ref
                } else {
                    blue_ref = flats[n_flats / 2]
                    blue_shoot = rounds[n_rounds / 2]
                }
                if blue_shoot != blue_ref {
                    var over_ref = blue_shoot > blue_ref
                    if top_like != over_ref {
                        var val = (blue_shoot + blue_ref) / 2
                        blue_ref = val
                        blue_shoot = val
                    }
                }
                var blue = ah_blue_t{position: blue_ref, overshoot: blue_shoot, ascender: ascender, descender: descender, zones: blue_zones & (AH_BLUE_TOP | AH_BLUE_SUB_TOP | AH_BLUE_NEUTRAL)}
                if (blue_zones & AH_BLUE_X_HEIGHT) != 0 { blue.zones = blue.zones | AH_BLUE_ADJUSTMENT }
                (*blues).push(blue)
            }
        }
        bi += 1
    }
    shaped.deinit()
    cluster_shaper.release()
    buf.release()
    var blue_values = *blues
    var len = blue_values.len()
    if len == 0 { return }
    [int; 8] sorted = [0, 1, 2, 3, 4, 5, 6, 7]
    var i = 1
    for i < len {
        var j = i
        for j >= 1 {
            var first = blue_values[sorted[j - 1]]
            var second = blue_values[sorted[j]]
            var a = first.overshoot
            if ah_zones_top_like(first.zones) { a = first.position }
            var b = second.overshoot
            if ah_zones_top_like(second.zones) { b = second.position }
            if b >= a { break }
            var t = sorted[j]
            sorted[j] = sorted[j - 1]
            sorted[j - 1] = t
            j -= 1
        }
        i += 1
    }
    i = 0
    for i < len - 1 {
        var index1 = sorted[i]
        var index2 = sorted[i + 1]
        var first = blue_values[index1]
        var second = blue_values[index2]
        var a = first.position
        if ah_zones_top_like(first.zones) { a = first.overshoot }
        var b = second.position
        if ah_zones_top_like(second.zones) { b = second.overshoot }
        if a > b {
            if ah_zones_top_like(first.zones) {
                blue_values[index1].overshoot = b
            } else {
                blue_values[index1].position = b
            }
        }
        i += 1
    }
}

fn ah_satisfies_min_long_segment_len(int first_ix, int last_ix, int contour_last):bool {
    var inclusive_diff = 0
    if first_ix <= last_ix {
        inclusive_diff = last_ix - first_ix
    } else {
        inclusive_diff = contour_last - first_ix + 1 + last_ix
    }
    return inclusive_diff + 2 <= contour_last
}

fn ah_compute_cjk_blues(ptr<ah_shaper_t> shaper, int style, ptr<vec<ah_blue_t>> hblues, ptr<vec<ah_blue_t>> vblues) {
    var buf = ah_unscaled_buf_new()
    [int; 51] flats = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    [int; 51] fills = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    var ctx = shaper.ctx
    var cluster_shaper = shaper.cluster_shaper(style)
    var shaped = vec<int>.alloc(&ac.heap, 0, 0)
    var script = ah_style_script[style] as int
    var first_blue = ah_script_blue_first[script] as int
    var blue_count = ah_script_blue_count[script] as int
    var bi = 0
    for bi < blue_count {
        var blue_zones = ah_blue_zones[first_blue + bi] as int
        var is_horizontal = (blue_zones & AH_BLUE_HORIZONTAL) != 0
        if !is_horizontal {
            var is_right = (blue_zones & AH_BLUE_RIGHT) != 0
            var is_top = (blue_zones & AH_BLUE_TOP) != 0
            var blues = vblues
            if (*blues).len() < AH_MAX_BLUES {
                var n_flats = 0
                var n_fills = 0
                var is_fill = true
                var str_at = ah_blue_off[first_blue + bi] as int
                var str_end = str_at + (ah_blue_len[first_blue + bi] as int)
                var cstart = str_at
                var ci = str_at
                for ci <= str_end {
                    if ci == str_end || ah_chars[ci] == 32 {
                        if ci - cstart == 1 && ah_chars[cstart] == 124 {
                            is_fill = false
                        } else {
                            cluster_shaper.shape(cstart, ci - cstart, &shaped)
                            var gi = 0
                            for gi < shaped.len() {
                                var glyph = shaped[gi]
                                gi += 1
                                if glyph == 0 { continue }
                                buf.clear()
                                if !ctx.draw_unscaled(glyph, &buf) { continue }
                                if buf.len() <= 2 { continue }
                                var best_pos = 0
                                var p = 0
                                for p < buf.len() {
                                    var val = buf.ys[p]
                                    if is_horizontal { val = buf.xs[p] }
                                    if p == 0 {
                                        best_pos = val
                                    } else if (is_horizontal && is_right) || (!is_horizontal && is_top) {
                                        if val > best_pos { best_pos = val }
                                    } else {
                                        if val < best_pos { best_pos = val }
                                    }
                                    p += 1
                                }
                                if is_fill {
                                    if n_fills < AH_BLUE_STRING_MAX_LEN {
                                        fills[n_fills] = best_pos
                                        n_fills += 1
                                    }
                                } else if n_flats < AH_BLUE_STRING_MAX_LEN {
                                    flats[n_flats] = best_pos
                                    n_flats += 1
                                }
                            }
                        }
                        cstart = ci + 1
                    }
                    ci += 1
                }
                if n_flats != 0 || n_fills != 0 {
                    ah_sort_ints(&fills, n_fills)
                    ah_sort_ints(&flats, n_flats)
                    var blue_ref = 0
                    var blue_shoot = 0
                    if n_flats == 0 {
                        blue_ref = fills[n_fills / 2]
                        blue_shoot = blue_ref
                    } else if n_fills == 0 {
                        blue_ref = flats[n_flats / 2]
                        blue_shoot = blue_ref
                    } else {
                        blue_ref = fills[n_fills / 2]
                        blue_shoot = flats[n_flats / 2]
                    }
                    if blue_shoot != blue_ref {
                        var under_ref = blue_shoot < blue_ref
                        if is_top != under_ref {
                            blue_ref = (blue_shoot + blue_ref) / 2
                            blue_shoot = blue_ref
                        }
                    }
                    (*blues).push(ah_blue_t{position: blue_ref, overshoot: blue_shoot, zones: blue_zones & AH_BLUE_TOP})
                }
            }
        }
        bi += 1
    }
    shaped.deinit()
    cluster_shaper.release()
    buf.release()
}
