import allocator as ac
import cpui.src.render as r

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.0001
}

fn main() {
    var verbs = vec<u8>.alloc(&ac.heap, 0, 0)
    var points = vec<r.vpoint_t>.alloc(&ac.heap, r.vpoint_t{}, 0)
    f32 tau = 6.2831855
    f32 half_pi = 1.5707964

    // --- write_stroke: line ------------------------------------------------
    r.renderer_stroke_write(r.stroke_line(10.0, 10.0, 50.0, 10.0), 1.0, &verbs, &points)
    check(verbs.len() == 2 && points.len() == 2, 'line produces MoveTo + LineTo')
    check(verbs[0] == r.PATH_VERB_MOVE_TO && verbs[1] == r.PATH_VERB_LINE_TO, 'line verb kinds')
    check(points[0].x == 10.0 && points[0].y == 10.0 && points[1].x == 50.0 && points[1].y == 10.0, 'line endpoints')

    // --- write_stroke: circle ----------------------------------------------
    r.renderer_stroke_write(r.stroke_circle(30.0, 40.0, 12.0), 1.0, &verbs, &points)
    check(verbs.len() == 6 && points.len() == 13, 'full circle is 4 Cubic segments closed')
    check(verbs[0] == r.PATH_VERB_MOVE_TO && verbs[5] == r.PATH_VERB_CLOSE, 'circle starts MoveTo and closes')
    var curves = 0
    var i = 1
    for i < 5 {
        if verbs[i] == r.PATH_VERB_CURVE_TO { curves += 1 }
        i += 1
    }
    check(curves == 4, 'circle has 4 CurveTo verbs')
    check(near(points[0].x, 42.0) && near(points[0].y, 40.0), 'circle starts at angle 0')
    check(near(points[12].x, 42.0) && near(points[12].y, 40.0), 'full circle closes back on its start')
    // The first control point is tangent: (cx + r - k*r*sin0, cy + k*r*cos0) with quarter spacing.
    f32 k = (4.0 / 3.0) * 0.41421356
    check(near(points[1].x, 42.0) && near(points[1].y, 40.0 + k * 12.0), 'first circle control point uses the bezier constant')

    // --- write_stroke: arc --------------------------------------------------
    r.renderer_stroke_write(r.stroke_arc(80.0, 40.0, 12.0, -3.1415927, 0.0), 1.0, &verbs, &points)
    check(verbs.len() == 3 && verbs[0] == r.PATH_VERB_MOVE_TO && verbs[1] == r.PATH_VERB_CURVE_TO && verbs[2] == r.PATH_VERB_CURVE_TO, 'half arc is two cubics, open')
    check(points.len() == 7, 'half arc has start + 6 control/end points')
    check(near(points[0].x, 68.0) && near(points[0].y, 40.0), 'arc starts at from angle')
    check(near(points[6].x, 92.0) && near(points[6].y, 40.0), 'arc ends at to angle')
    // Arcs with to < from draw nothing.
    r.renderer_stroke_write(r.stroke_arc(10.0, 10.0, 5.0, 1.0, 0.0), 1.0, &verbs, &points)
    check(verbs.len() == 0 && points.len() == 0, 'reversed arc draws nothing')

    // --- dots (subpaths with no length) ------------------------------------
    var dot = r.renderer_stroke_dot(r.stroke_line(5.0, 5.0, 5.01, 5.0), 0.05)
    check(dot[0] && dot[1].x == 5.0 && dot[1].y == 5.0, 'short line is a dot at its start')
    dot = r.renderer_stroke_dot(r.stroke_line(5.0, 5.0, 5.2, 5.0), 0.05)
    check(!dot[0], 'longer line is not a dot')
    dot = r.renderer_stroke_dot(r.stroke_circle(30.0, 40.0, 0.04), 0.05)
    check(dot[0] && dot[1].x == 30.0 && dot[1].y == 40.0, 'tiny circle is a dot at its center')
    dot = r.renderer_stroke_dot(r.stroke_circle(30.0, 40.0, 12.0), 0.05)
    check(!dot[0], 'normal circle is not a dot')
    dot = r.renderer_stroke_dot(r.stroke_arc(20.0, 30.0, 10.0, 0.0, 0.004), 0.05)
    check(dot[0] && near(dot[1].x, 30.0) && near(dot[1].y, 30.0), 'tiny arc is a dot at its start point')
    dot = r.renderer_stroke_dot(r.stroke_arc(20.0, 30.0, 10.0, 0.0, 1.0), 0.05)
    check(!dot[0], 'normal arc is not a dot')
    dot = r.renderer_stroke_dot(r.stroke_arc(20.0, 30.0, 10.0, 1.0, 0.0), 0.05)
    check(!dot[0], 'reversed tiny arc is never a dot')
    dot = r.renderer_stroke_dot(r.stroke_arc(20.0, 30.0, -1.0, 0.0, 0.001), 0.05)
    check(!dot[0], 'negative radius arc is never a dot')

    r.renderer_stroke_write(r.stroke_line(5.0, 5.0, 5.01, 5.0), 1.0, &verbs, &points)
    check(verbs.len() == 2 && verbs[0] == r.PATH_VERB_MOVE_TO && verbs[1] == r.PATH_VERB_CLOSE && points.len() == 1, 'dot line becomes MoveTo+Close at its start')
    // Scale shrinks the dot reach: 0.02 apart is a dot at scale 1 but not at scale 4.
    r.renderer_stroke_write(r.stroke_line(0.0, 0.0, 0.02, 0.0), 1.0, &verbs, &points)
    check(verbs.len() == 2 && verbs[1] == r.PATH_VERB_CLOSE, '0.02 line is a dot at scale 1')
    r.renderer_stroke_write(r.stroke_line(0.0, 0.0, 0.02, 0.0), 4.0, &verbs, &points)
    check(verbs.len() == 2 && verbs[1] == r.PATH_VERB_LINE_TO, '0.02 line is not a dot at scale 4')
    // write_stroke replaces previous contents.
    r.renderer_stroke_write(r.stroke_line(0.0, 0.0, 100.0, 100.0), 1.0, &verbs, &points)
    check(verbs.len() == 2 && points.len() == 2, 'write_stroke clears old path contents')

    // --- push_arc edge cases ------------------------------------------------
    var av = vec<u8>.alloc(&ac.heap, 0, 0)
    var ap = vec<r.vpoint_t>.alloc(&ac.heap, r.vpoint_t{}, 0)
    r.renderer_stroke_push_arc(&av, &ap, 10.0, 20.0, 0.0, 0.0, 1.0, false, true)
    check(av.len() == 2 && ap.len() == 2, 'zero radius arc makes a degenerate line')
    av.deinit(); ap.deinit()
    av = vec<u8>.alloc(&ac.heap, 0, 0)
    ap = vec<r.vpoint_t>.alloc(&ac.heap, r.vpoint_t{}, 0)
    r.renderer_stroke_push_arc(&av, &ap, 0.0, 0.0, -3.0, 0.0, 1.0, false, false)
    check(av.len() == 0 && ap.len() == 0, 'negative radius draws nothing')
    // A full turn closes; connecting arcs start with LineTo instead of MoveTo.
    av.deinit(); ap.deinit()
    av = vec<u8>.alloc(&ac.heap, 0, 0)
    ap = vec<r.vpoint_t>.alloc(&ac.heap, r.vpoint_t{}, 0)
    r.renderer_stroke_push_arc(&av, &ap, 0.0, 0.0, 5.0, 0.0, tau, true, true)
    check(av[0] == r.PATH_VERB_LINE_TO && av[av.len() - 1] == r.PATH_VERB_CLOSE, 'connected full arc is LineTo .. Close')
    check(ap.len() == 13, 'connected full arc point count')
    av.deinit(); ap.deinit()

    // --- stroke_area / cache key -------------------------------------------
    [r.stroke_t; 1] shapes = [r.stroke_line(10.0, 10.0, 50.0, 10.0)]
    var area = r.irect_t{}
    var key = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var res = r.renderer_stroke_cache_key(&shapes[0], 1, 2.0, 1.0, &area, &key)
    check(res[0], 'line stroke is cacheable')
    check(area.x0 == 8 && area.y0 == 8 && area.x1 == 52 && area.y1 == 12, 'stroke_area covers half width plus one pixel')
    check(key.len() == 6, 'line key has width + 5 entries')
    check(key[0] == 128 && key[1] == 0 && key[2] == 128 && key[3] == 128 && key[4] == 2688 && key[5] == 128, 'line cache key quantization')
    check((res[1] >> 32) == 0x964a16b6 as u64 && (res[1] & 0xffffffff) == 0xcad68679 as u64, 'line cache key FxHash matches cache.rs')

    [r.stroke_t; 1] circ = [r.stroke_circle(30.0, 40.0, 12.0)]
    var carea = r.irect_t{}
    var ckey = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var cres = r.renderer_stroke_cache_key(&circ[0], 1, 2.0, 1.0, &carea, &ckey)
    check(cres[0], 'circle stroke is cacheable')
    check(carea.x0 == 16 && carea.y0 == 26 && carea.x1 == 44 && carea.y1 == 54, 'circle stroke area')
    check(ckey.len() == 5 && ckey[0] == 128 && ckey[1] == 1 && ckey[2] == 896 && ckey[3] == 896 && ckey[4] == 768, 'circle cache key quantization')
    check((cres[1] >> 32) == 0xe0de6118 as u64 && (cres[1] & 0xffffffff) == 0x6dd6594d as u64, 'circle cache key FxHash matches cache.rs')

    // Empty shape list: stroke_area false -> not cacheable.
    var noarea = r.irect_t{}
    var nokey = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var nres = r.renderer_stroke_cache_key(&shapes[0], 0, 2.0, 1.0, &noarea, &nokey)
    check(!nres[0] && nres[1] == 0 as u64, 'empty stroke list is not cacheable')

    // Too large masks are not cached (area > 64x64 pixels).
    [r.stroke_t; 1] big = [r.stroke_line(0.0, 0.0, 200.0, 100.0)]
    var barea = r.irect_t{}
    var bkey = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var bres = r.renderer_stroke_cache_key(&big[0], 1, 1.0, 1.0, &barea, &bkey)
    check(!bres[0] && bres[1] == 0 as u64, 'mask over 64x64 pixels is not cached')

    // Arc keys quantize start and span; a wrapped arc (one extra turn) hashes the same.
    [r.stroke_t; 1] arc1 = [r.stroke_arc(30.0, 40.0, 12.0, 0.1, 0.1 + tau)]
    var aarea = r.irect_t{}
    var akey = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var ares = r.renderer_stroke_cache_key(&arc1[0], 1, 2.0, 1.0, &aarea, &akey)
    check(ares[0] && akey.len() == 7 && akey[0] == 128 && akey[1] == 2, 'arc key shape')
    check(akey[2] == 896 && akey[3] == 896 && akey[4] == 768, 'arc key center and radius')
    check(akey[5] == 410 && akey[6] == 25736, 'arc start and clamped span are quantized')
    [r.stroke_t; 1] arc2 = [r.stroke_arc(30.0, 40.0, 12.0, 0.1 + tau, 0.1 + 2.0 * tau)]
    var aarea2 = r.irect_t{}
    var akey2 = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var ares2 = r.renderer_stroke_cache_key(&arc2[0], 1, 2.0, 1.0, &aarea2, &akey2)
    check(ares2[0] && ares2[1] == ares[1], 'wrapped arc hashes the same hash')
    check(akey2[6] == akey[6] && akey2[5] == akey[5], 'wrapped arc quantized start and span match')
    check(r.RENDERER_STROKE_CACHE_MAX_PIXELS == 4096 && r.RENDERER_STROKE_CACHE_BYTES == 524288, 'cache constants')

    // Scale is applied to keys relative to the mask origin: a width-2 stroke at scale 2
    // is quantized as width 4 and doubled coordinates.
    [r.stroke_t; 1] scaled = [r.stroke_line(10.0, 10.0, 50.0, 10.0)]
    var sarea = r.irect_t{}
    var skey = vec<i32>.alloc(&ac.heap, 0 as i32, 0)
    var sres = r.renderer_stroke_cache_key(&scaled[0], 1, 2.0, 2.0, &sarea, &skey)
    check(sres[0] && skey[0] == 256, 'scaled width quantized as width*scale')
    check(sarea.x0 == 17 && sarea.y0 == 17 && sarea.x1 == 103 && sarea.y1 == 23, 'scaled stroke area')
    check(skey[2] == 192 && skey[3] == 192 && skey[4] == 5312 && skey[5] == 192, 'scaled coordinates quantized relative to area origin')

    println('renderer_stroke tests:', g_pass, 'passed,', g_fail, 'failed')
}
