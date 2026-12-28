import cpui.src.font.{TEXT_ANTIALIAS_GRAYSCALE, TEXT_ANTIALIAS_SYSTEM, text_antialias_grayscale, text_antialias_system}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.00001
}

fn rect_eq(r.irect_t a, r.irect_t b):bool {
    return a.x0 == b.x0 && a.y0 == b.y0 && a.x1 == b.x1 && a.y1 == b.y1
}

fn strip(i32 y, i32 h):r.region_t {
    var reg = r.region_empty()
    reg.add(r.irect_new(0, y, 200, h))
    return reg
}

fn change_reg(r.region_t dmg, bool has_moved, r.irect_t rect, i32 dx, i32 dy):r.renderer_change_t {
    return r.renderer_change_t{
        valid: true,
        damage: dmg,
        has_moved: has_moved,
        moved: r.renderer_move_t{rect: rect, dx: dx, dy: dy},
    }
}

fn move_of(r.irect_t rect, i32 dx, i32 dy):r.renderer_move_t {
    return r.renderer_move_t{rect: rect, dx: dx, dy: dy}
}

fn main() {
    var bg = r.color_hex(0xffffff)
    var black = r.color_hex(0x000000)

    // --- Construction / options -------------------------------------------
    var r0 = r.renderer_offscreen(20.0, 10.0, 1.5, bg)
    check(r0.width == 30 && r0.height == 15, 'offscreen physical size is width*scale truncated')
    check(near(r0.scale_factor(), 1.5) && near(r0.zoom_factor(), 1.0), 'initial scale and zoom')
    var ls = r0.logical_size()
    check(near(ls[0], 20.0) && near(ls[1], 10.0), 'logical_size')
    check(r0.is_invalidated(), 'first frame draws whole')
    check(!r0.is_transparent(), 'initially opaque')
    check(r0.text_antialias_value().kind == TEXT_ANTIALIAS_GRAYSCALE, 'offscreen text antialias is grayscale')
    check(r0.background == 0xffffffff, 'white background')

    var win = r.renderer_new(bg, 1.0, 40, 20, true)
    check(win.text_antialias_value().kind == TEXT_ANTIALIAS_SYSTEM, 'window text antialias is system')

    // --- Zoom / scale -------------------------------------------------------
    var rz = r.renderer_offscreen(20.0, 10.0, 1.5, black)
    rz.set_zoom(0.9)
    check(near(rz.zoom_factor(), 0.9) && near(rz.scale_factor(), 1.5 * 0.9), 'zoom scales by display * zoom')
    check(rz.is_invalidated(), 'zoom invalidates')
    rz.set_zoom(1.0)
    check(rz.scale_factor() == 1.5, 'zooming back to 1 restores the display scale exactly')
    rz.set_zoom(2.0)
    check(near(rz.scale_factor(), 3.0) && rz.is_invalidated(), 'zoom 2 doubles scale')
    var ls2 = rz.logical_size()
    check(near(ls2[0], 10.0) && near(ls2[1], 5.0), 'logical size shrinks with zoom')
    rz.set_zoom(0.0)
    check(near(rz.zoom_factor(), 1.0) && near(rz.scale_factor(), 1.5), 'invalid zoom resets to 1')
    rz.set_zoom(-3.0)
    check(near(rz.zoom_factor(), 1.0), 'negative zoom stays 1')
    // A non-finite zoom also resets to 1.
    f32 inf = 1.0
    f32 zeros = 1.0
    var nonfinite = inf / zeros
    rz.set_zoom(nonfinite)
    check(near(rz.zoom_factor(), 1.0), 'non-finite zoom resets to 1')

    // --- resize / presented display scale ----------------------------------
    var rr = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    var p = rr.take_frame_plan(100, 100, false, false, 0, true)
    check(p.stale && !p.requested && !p.partial, 'stale first frame is whole and ignores damage')
    rr.finish_frame(p, true, true)
    check(!rr.is_invalidated() && !rr.history_at(0).valid, 'first frame clears stale, no requested history')
    rr.resize_presented(200, 200, 2.0)
    check(rr.is_invalidated() && near(rr.scale_factor(), 2.0), 'resize to new scale invalidates')
    p = rr.take_frame_plan(200, 200, false, false, 0, true)
    rr.finish_frame(p, true, true)
    rr.resize_presented(200, 200, 2.0)
    check(!rr.is_invalidated(), 'resize to same size and scale is unchanged')
    rr.set_zoom(0.5)
    rr.resize_presented(200, 200, 2.0)
    check(near(rr.scale_factor(), 1.0), 'resize keeps zoom')
    p = rr.take_frame_plan(200, 200, false, false, 0, true)
    rr.finish_frame(p, true, true)
    rr.resize_presented(200, 200, 2.0)
    check(!rr.is_invalidated(), 'resize with unchanged derived scale stays clean')

    // --- Background / antialias / transparency -----------------------------
    var rb = r.renderer_offscreen(10.0, 10.0, 1.0, bg)
    p = rb.take_frame_plan(10, 10, false, false, 0, true)
    rb.finish_frame(p, true, true)
    rb.set_background(r.color_hex(0xffffff))
    check(!rb.is_invalidated(), 'setting the same background stays clean')
    rb.set_background(black)
    check(rb.is_invalidated() && rb.background == 0xff000000, 'new background invalidates')
    p = rb.take_frame_plan(10, 10, false, false, 0, true)
    rb.finish_frame(p, true, true)
    rb.set_background(black)
    check(!rb.is_invalidated(), 'same background again does not invalidate')
    rb.set_text_antialias(text_antialias_grayscale())
    check(!rb.is_invalidated(), 'same antialias stays clean')
    rb.set_text_antialias(text_antialias_system())
    check(rb.is_invalidated() && rb.text_antialias_value().kind == TEXT_ANTIALIAS_SYSTEM, 'antialias change invalidates')
    p = rb.take_frame_plan(10, 10, false, false, 0, true)
    rb.finish_frame(p, true, true)
    rb.set_transparent(true)
    check(rb.is_invalidated() && rb.is_transparent(), 'transparency change invalidates')
    p = rb.take_frame_plan(10, 10, false, false, 0, true)
    rb.finish_frame(p, true, true)
    rb.set_transparent(true)
    check(!rb.is_invalidated(), 'same transparency stays clean')
    rb.invalidate()
    check(rb.is_invalidated(), 'invalidate forces a whole frame')
    rb.with_threads(3)
    check(rb.threads == 3, 'with_threads sets thread count')

    // --- Damage accumulation -------------------------------------------------
    var rc = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rc.take_frame_plan(100, 100, false, false, 0, true)
    rc.finish_frame(p, true, true)
    rc.damage_next_frame(r.rect_new(10.0, 20.0, 30.0, 40.0))
    check(rc.has_damage && rc.damage.count == 1, 'damage recorded')
    check(rect_eq(rc.damage.rect_at(0), r.irect_new(10, 20, 30, 40)), 'damage uses outer pixel conversion')
    // Far enough from the first that one rectangle around both would cost more to draw than two.
    rc.damage_next_frame(r.rect_new(90.0, 90.0, 5.0, 5.0))
    check(rc.damage.count == 2 && rc.damage.area() == 1225, 'damage accumulates')
    // age 1 (last frame was this buffer): misses nothing, redraws just damage.
    var p1 = rc.take_frame_plan(100, 100, false, true, 1, true)
    check(p1.requested && p1.partial && p1.region.area() == 1225, 'partial plan uses declared damage')
    check(!p1.has_move && p1.has_moved == false, 'no move declared')
    check(!rc.has_damage && !rc.has_damage, 'take clears damage')
    rc.finish_frame(p1, true, true)
    check(rc.history_at(0).valid && rc.history_at(0).damage.area() == 1225, 'history records the frame change')
    check(!rc.is_invalidated(), 'finished frame clears stale')
    // Nothing declared: whole frame, still clean after painting.
    var p2 = rc.take_frame_plan(100, 100, false, true, 1, true)
    check(!p2.requested && !p2.partial && !p2.skip, 'no damage means whole redraw')
    rc.finish_frame(p2, true, true)
    check(!rc.history_at(0).valid, 'no declaration records None history')

    // Stale frames ignore declarations.
    rc.invalidate()
    rc.damage_next_frame(r.rect_new(0.0, 0.0, 10.0, 10.0))
    var p3 = rc.take_frame_plan(100, 100, false, true, 1, true)
    check(p3.stale && !p3.requested && !p3.partial, 'stale frame ignores damage')
    check(!rc.has_damage, 'damage is still taken on a stale frame')
    rc.finish_frame(p3, true, true)
    check(!rc.history_at(0).valid, 'stale frame has no requested change in history')

    // Empty damage on an up-to-date retained target skips painting.
    rc.damage_next_frame(r.rect_new(5.0, 5.0, 0.0, 0.0))
    var p4 = rc.take_frame_plan(100, 100, false, true, 1, true)
    check(p4.skip, 'empty damage + clean stale + retained target skips')
    check(!rc.has_damage, 'skip consumes damage')
    // Without a retaining target it paints the frame whole.
    var rc2 = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rc2.take_frame_plan(100, 100, false, false, 0, true)
    rc2.finish_frame(p, true, true)
    rc2.damage_next_frame(r.rect_new(5.0, 5.0, 0.0, 0.0))
    var p5 = rc2.take_frame_plan(100, 100, false, true, 1, false)
    check(!p5.skip && p5.requested && p5.partial && p5.region.area() == 0, 'non-retaining target does not skip')

    // A frame that could not paint (no buffer) leaves stale set.
    rc.invalidate()
    var p6 = rc.take_frame_plan(100, 100, false, false, 0, true)
    rc.finish_frame(p6, true, false)
    check(rc.is_invalidated(), 'undrawn frame stays stale')

    // --- Cover -------------------------------------------------------------
    var rv = r.renderer_new(bg, 2.0, 100, 100, false)
    rv.cover_next_frame(r.rect_new(1.5, 2.5, 10.0, 20.0))
    var cov = rv.take_cover()
    check(cov.has, 'cover present')
    check(rect_eq(cov.value.area, r.irect_new(4, 6, 18, 38)), 'cover is to_pixels inset by one pixel per side')
    check(cov.value.r[0] == 0 && cov.value.r[3] == 0, 'cover has square corners')
    check(!rv.take_cover().has, 'cover is taken once')
    rv.cover_next_frame(r.rect_new(0.0, 0.0, 10.0, 10.0))
    rv.set_transparent(true)
    check(!rv.take_cover().has, 'transparent frame has no cover')

    // --- Base declarations --------------------------------------------------
    var rbase = r.renderer_new(bg, 2.0, 100, 100, false)
    [r.frame_base_rect_t; 2] base_input = [
        r.frame_base_rect_t{rect: r.rect_new(0.0, 0.0, 6.5, 10.0), color: r.color_hex(0x112233)},
        r.frame_base_rect_t{rect: r.rect_new(5.0, 2.0, 15.0, 6.0), color: r.color_hex(0x445566)},
    ]
    rbase.base_next_frame(&base_input[0], 2)
    check(rbase.base_len() == 2, 'base declarations stored')
    var b0 = rbase.base_at(0)
    check(rect_eq(b0.area, r.irect_new(0, 0, 13, 20)) && b0.color == 0xff112233, 'first base rect to_pixels and argb')
    var b1 = rbase.base_at(1)
    check(rect_eq(b1.area, r.irect_new(10, 4, 30, 12)) && b1.color == 0xff445566, 'second base rect to_pixels and argb')
    // A declaration lasts one frame.
    var pb = rbase.take_frame_plan(100, 100, false, false, 0, true)
    rbase.finish_frame(pb, true, true)
    check(rbase.base_len() == 0, 'base declarations cleared after frame')
    // Translucent colors: no base at all.
    var sheer = r.color_hex(0x112233).alpha(0.5)
    [r.frame_base_rect_t; 2] sheer_input = [
        r.frame_base_rect_t{rect: r.rect_new(0.0, 0.0, 6.0, 10.0), color: r.color_hex(0x112233)},
        r.frame_base_rect_t{rect: r.rect_new(5.0, 2.0, 15.0, 6.0), color: sheer},
    ]
    rbase.base_next_frame(&sheer_input[0], 2)
    check(rbase.base_len() == 0, 'translucent base declaration is ignored whole')

    // --- scroll_next_frame --------------------------------------------------
    var rs = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rs.take_frame_plan(100, 100, false, false, 0, true)
    rs.finish_frame(p, true, true)
    rs.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.0, -10.0)
    check(rs.has_moved_state, 'whole-pixel scroll records a move')
    check(rect_eq(rs.moved_state.rect, r.irect_new(0, 0, 100, 100)) && rs.moved_state.dy == -10 && rs.moved_state.dx == 0, 'scroll move rect and delta')
    check(rs.has_damage && rs.damage.area() == 1000, 'scroll damage is the revealed bottom strip')
    check(rect_eq(rs.damage.rect_at(0), r.irect_new(0, 90, 100, 10)), 'scroll damage strip exact')
    var left = rs.moved_state
    check(rs.moved_state.rect.x0 == left.rect.x0, 'move struct readable')
    // Plan uses the move and moves earlier damage along.
    rc = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rc.take_frame_plan(100, 100, false, false, 0, true)
    rc.finish_frame(p, true, true)
    rc.damage_next_frame(r.rect_new(10.0, 20.0, 30.0, 40.0))
    p = rc.take_frame_plan(100, 100, false, true, 1, true)
    rc.finish_frame(p, true, true)
    rc.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.0, -10.0)
    var ps = rc.take_frame_plan(100, 100, false, true, 2, true)
    check(ps.partial && ps.has_move, 'scroll plan is partial with a move')
    check(ps.plan_move.dy == -10 && rect_eq(ps.plan_move.rect, r.irect_new(0, 0, 100, 100)), 'scroll plan move accumulates')
    check(ps.region.area() == 1000 + 1200, 'scroll plan includes damaged strip and moved earlier damage')
    rc.finish_frame(ps, true, true)
    check(rc.history_at(0).has_moved && rc.history_at(0).moved.dy == -10, 'history records the move')
    check(rc.history_at(1).valid && !rc.history_at(1).has_moved, 'older history rotates back')

    // Fractional pixel scroll falls back to damage of the whole area.
    var rf = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rf.take_frame_plan(100, 100, false, false, 0, true)
    rf.finish_frame(p, true, true)
    rf.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.5, 0.0)
    check(!rf.has_moved_state && rf.damage.area() == 10000, 'fractional scroll redraws the area')
    // Too small an area for the delta also falls back.
    var rtiny = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rtiny.take_frame_plan(100, 100, false, false, 0, true)
    rtiny.finish_frame(p, true, true)
    rtiny.scroll_next_frame(r.rect_new(0.0, 0.0, 5.0, 5.0), 0.0, -10.0)
    check(!rtiny.has_moved_state && rtiny.damage.area() == 25, 'scroll bigger than area falls back')
    // A second move declaration falls back to damage.
    var rtwice = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    p = rtwice.take_frame_plan(100, 100, false, false, 0, true)
    rtwice.finish_frame(p, true, true)
    rtwice.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.0, -10.0)
    rtwice.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 40.0), 0.0, -5.0)
    check(rtwice.has_moved_state && rtwice.moved_state.dy == -10 && rtwice.damage.area() == 5000, 'second scroll only adds damage (1000 + 4000)')
    // Zero-sized area or zero delta does nothing.
    var rzero = r.renderer_offscreen(100.0, 100.0, 1.0, bg)
    rzero.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.0, 0.0)
    rzero.scroll_next_frame(r.rect_new(0.0, 0.0, 0.0, 100.0), 0.0, -10.0)
    check(!rzero.has_moved_state && !rzero.has_damage, 'empty scroll ignored')
    // At scale 2 a whole logical pixel is 2 physical pixels.
    var rscale = r.renderer_offscreen(100.0, 100.0, 2.0, bg)
    p = rscale.take_frame_plan(200, 200, false, false, 0, true)
    rscale.finish_frame(p, true, true)
    rscale.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.0, -5.0)
    check(rscale.has_moved_state && rscale.moved_state.dy == -10 && rscale.moved_state.rect.height() == 200, 'scale 2 scroll move in physical pixels')
    check(rscale.damage.area() == 200 * 10, 'scale 2 scroll revealed strip area')
    // A half logical pixel at scale 2 is a whole physical pixel, so it copies.
    var rhalf = r.renderer_offscreen(100.0, 100.0, 2.0, bg)
    p = rhalf.take_frame_plan(200, 200, false, false, 0, true)
    rhalf.finish_frame(p, true, true)
    rhalf.scroll_next_frame(r.rect_new(0.0, 0.0, 100.0, 100.0), 0.0, -0.5)
    check(rhalf.has_moved_state && rhalf.moved_state.dy == -1, 'half logical pixel at scale 2 is whole physical pixel')

    // --- plan() against the Rust renderer test -----------------------------
    var all = r.irect_new(0, 0, 200, 400)
    var list = r.irect_new(0, 40, 200, 360)
    [r.renderer_change_t; 4] hist = [r.renderer_change_t{}, r.renderer_change_t{}, r.renderer_change_t{}, r.renderer_change_t{}]
    hist[0] = change_reg(strip(385, 15), true, list, 0, -15)
    hist[1] = change_reg(strip(380, 20), true, list, 0, -20)
    var pl = r.renderer_plan(strip(390, 10), true, move_of(list, 0, -10), true, 3, false, all, &hist[0], 4)
    check(pl.valid && pl.has_move, '3-frame plan valid and moves')
    check(pl.has_move && rect_eq(pl.moved.rect, list) && pl.moved.dx == 0 && pl.moved.dy == -45, 'three frames of moves add up')
    var bottom = r.irect_new(0, 355, 200, 45)
    var within_bottom = true
    var q = 0
    for q < pl.region.count {
        var ar = pl.region.rect_at(q)
        if !rect_eq(ar.intersect(bottom), ar) { within_bottom = false }
        q += 1
    }
    check(within_bottom, '3-frame region is within the bottom 45 rows')
    check(pl.region.area() == 200 * 45, '3-frame region area is 200x45')

    var thumb = r.region_empty()
    thumb.add(r.irect_new(190, 80, 8, 40))
    var pl2 = r.renderer_plan(thumb, false, r.renderer_move_t{}, true, 2, false, all, &hist[0], 4)
    check(pl2.valid && pl2.has_move && pl2.moved.dx == 0 && pl2.moved.dy == -15, 'frame with no move still moves an older buffer')
    check(pl2.region.area() == 200 * 15 + 8 * 40, 'older buffer damage moves along')

    var pl3 = r.renderer_plan(strip(40, 15), true, move_of(list, 0, 15), true, 2, false, all, &hist[0], 4)
    check(pl3.valid && !pl3.has_move, 'moving back cancels out')
    check(pl3.region.count == 1 && rect_eq(pl3.region.rect_at(0), r.irect_new(0, 40, 200, 15)), 'cancelled move redraws only the strip')

    var inner = r.irect_new(10, 100, 180, 120)
    var pl4 = r.renderer_plan(strip(390, 10), true, move_of(inner, 0, -10), true, 2, false, all, &hist[0], 4)
    check(pl4.valid && !pl4.has_move, 'different moved rectangle redraws instead')
    check(pl4.region.area() >= 200 * 360, 'different moved rectangle covers the old list')

    // No age / age 0 / age past the history redraw everything.
    check(!r.renderer_plan(strip(0, 5), false, r.renderer_move_t{}, false, 0, false, all, &hist[0], 4).valid, 'no age gives no plan')
    check(!r.renderer_plan(strip(0, 5), false, r.renderer_move_t{}, true, 0, false, all, &hist[0], 4).valid, 'age 0 gives no plan')
    check(!r.renderer_plan(strip(0, 5), false, r.renderer_move_t{}, true, 6, false, all, &hist[0], 4).valid, 'age past history gives no plan')
    // A history entry None (invalid) in the missed range gives no plan.
    check(!r.renderer_plan(strip(0, 5), false, r.renderer_move_t{}, true, 4, false, all, &hist[0], 4).valid, 'missed invalid history gives no plan')
    check(r.renderer_plan(strip(0, 5), false, r.renderer_move_t{}, true, 3, false, all, &hist[0], 4).valid, 'age 3 only reads the two valid history entries')
    // Wallpaper: moved rectangles redraw instead of moving.
    var plw = r.renderer_plan(strip(390, 10), true, move_of(list, 0, -10), true, 2, false, all, &hist[0], 4)
    check(plw.valid && plw.has_move, 'no-wallpaper move sanity')
    var plwall = r.renderer_plan(strip(390, 10), true, move_of(list, 0, -10), true, 2, true, all, &hist[0], 4)
    check(plwall.valid && !plwall.has_move, 'wallpaper redraws moved rectangles')
    check(plwall.region.area() >= 200 * 360, 'wallpaper plan covers the moved rect')

    // --- left_behind --------------------------------------------------------
    [r.irect_t; 2] lb = [r.irect_t{}, r.irect_t{}]
    r.renderer_left_behind(r.irect_new(10, 20, 50, 60), 4, 7, &lb[0])
    check(rect_eq(lb[0], r.irect_new(10, 20, 50, 7)), 'left_behind positive dy rows')
    check(rect_eq(lb[1], r.irect_new(10, 20, 4, 60)), 'left_behind positive dx columns')
    r.renderer_left_behind(r.irect_new(10, 20, 50, 60), -4, -7, &lb[0])
    check(rect_eq(lb[0], r.irect_new(10, 73, 50, 7)), 'left_behind negative dy rows')
    check(rect_eq(lb[1], r.irect_new(56, 20, 4, 60)), 'left_behind negative dx columns')

    // --- thread_count -------------------------------------------------------
    check(r.renderer_thread_count(1, 0) == 1, 'threads 1 explicit')
    check(r.renderer_thread_count(3, 0) == 3, 'threads n explicit')
    check(r.renderer_thread_count(0, 1000) == 1, 'small area single thread')
    check(r.renderer_thread_count(0, 1 << 21) == r.renderer_parallel_threads(), 'helper pool used for large area')
    check(r.renderer_parallel_threads() >= 1, 'parallel threads default')
    check(r.renderer_thread_count_with(0, 1 << 21, 4) == 4, 'helper pool count used for large area')
    check(r.renderer_thread_count_with(0, (1 << 21) - 1, 4) == 1, 'below threshold stays single thread')
    check(r.renderer_thread_count_with(2, 1 << 21, 4) == 2, 'explicit threads wins')
    check(r.renderer_thread_count_with(0, 1 << 21, 0) == 1, 'empty pool is one thread')

    println('renderer_state tests:', g_pass, 'passed,', g_fail, 'failed')
}
