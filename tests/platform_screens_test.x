import cpui.core as core
import cpui.render as render
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.001
}

fn main() {
    // Screen::new divides physical bounds by the scale.
    var primary = core.platform_screen_new(render.rect_new(0.0, 0.0, 2880.0, 1800.0), 2.0, true)
    check(near(primary.logical.w, 1440.0) && near(primary.logical.h, 900.0) && near(primary.logical.x, 0.0), 'screen logical bounds')
    check(primary.scale == 2.0 && primary.primary, 'screen fields')
    var lp = core.platform_screen_logical_point(primary, 200.0, 100.0)
    check(near(lp[0], 100.0) && near(lp[1], 50.0), 'logical point')
    var pp = core.platform_screen_physical_point(primary, 100.0, 50.0)
    check(near(pp[0], 200.0) && near(pp[1], 100.0), 'physical point')
    var area = core.platform_screen_logical_area(primary, render.rect_new(200.0, 100.0, 400.0, 200.0))
    check(near(area.x, 100.0) && near(area.y, 50.0) && near(area.w, 200.0) && near(area.h, 100.0), 'logical area')

    // beside: right neighbour of the same physical space, laid out from the root.
    var a = core.platform_screen_new(render.rect_new(0.0, 0.0, 1920.0, 1080.0), 1.0, false)
    var b = core.platform_screen_new(render.rect_new(1920.0, 0.0, 2560.0, 1440.0), 2.0, false)
    var side = core.platform_screens_beside(a, b)
    check(side[0] && near(side[1], 1920.0) && near(side[2], 0.0), 'beside right edge logical x')
    var left_side = core.platform_screens_beside(b, a)
    check(left_side[0] && near(left_side[1], -960.0) && near(left_side[2], 0.0), 'beside left edge logical x')
    var far = core.platform_screen_new(render.rect_new(5000.0, 5000.0, 100.0, 100.0), 1.0, false)
    var no_side = core.platform_screens_beside(a, far)
    check(!no_side[0], 'beside rejects non-touching screens')

    // Screen touching the top of the root: y runs up from the parent's logical top.
    var top = core.platform_screen_new(render.rect_new(0.0, -2160.0, 3840.0, 2160.0), 2.0, false)
    var sh = core.platform_screens_beside(a, top)
    check(sh[0] && near(sh[1], 0.0) && near(sh[2], -1080.0), 'beside top edge')

    var raw = vec<core.platform_raw_monitor_t>.alloc(&ac.heap, core.platform_raw_monitor_t{}, 0)
    raw.push(core.platform_raw_monitor_t{physical: render.rect_new(0.0, 0.0, 1920.0, 1080.0), scale: 1.0, primary: true})
    raw.push(core.platform_raw_monitor_t{physical: render.rect_new(1920.0, 0.0, 2560.0, 1440.0), scale: 2.0, primary: false})
    raw.push(core.platform_raw_monitor_t{physical: render.rect_new(0.0, -2160.0, 3840.0, 2160.0), scale: 2.0, primary: false})
    var laid = core.platform_screens_read(raw, false)
    check(laid.len() == 3, 'screens read count')
    check(near(laid[1].logical.x, 1920.0) && near(laid[1].logical.w, 1280.0) && near(laid[1].logical.h, 720.0), 'lay_out right neighbour placed')
    check(near(laid[2].logical.y, -1080.0) && near(laid[2].logical.h, 1080.0), 'lay_out top neighbour placed')

    // macOS keeps the system's logical layout; elsewhere lay_out applies.
    var mac_screens = core.platform_screens_read(raw, true)
    check(near(mac_screens[1].logical.x, 960.0) && near(mac_screens[1].logical.y, 0.0), 'macOS read keeps physical logical place')

    // nearest / conversions.
    var p = core.platform_screens_to_logical(laid, 2000.0, 800.0)
    check(p[0] && near(p[1], 1960.0) && near(p[2], 400.0), 'to_logical picks second screen')
    var q = core.platform_screens_to_physical(laid, 1960.0, 400.0)
    check(q[0] && near(q[1], 2000.0) && near(q[2], 800.0), 'to_physical picks second screen')
    var empty = vec<core.platform_screen_t>.alloc(&ac.heap, core.platform_screen_t{}, 0)
    var e1 = core.platform_screens_to_logical(empty, 1.0, 2.0)
    check(!e1[0], 'to_logical empty screens')
    var e2 = core.platform_screens_to_physical(empty, 1.0, 2.0)
    check(!e2[0], 'to_physical empty screens')

    // position_at: physical rounding off macOS, logical on macOS and with no screens.
    var at = core.platform_screens_position_at(laid, 1960.3, 400.6, false)
    check(!at.logical && near(at.x, 2001.0) && near(at.y, 801.0), 'position_at physical rounded')
    var at_mac = core.platform_screens_position_at(laid, 1960.3, 400.6, true)
    check(at_mac.logical && near(at_mac.x, 1960.3) && near(at_mac.y, 400.6), 'position_at macOS logical')
    var at_none = core.platform_screens_position_at(empty, 5.0, 6.0, false)
    check(at_none.logical && near(at_none.x, 5.0) && near(at_none.y, 6.0), 'position_at no screens logical')

    // position_of: non-macOS maps through screens; macOS uses the window's scale.
    var pos = core.platform_screens_position_of(laid, true, 2000.0, 800.0, 1.0, false)
    check(pos[0] && near(pos[1], 1960.0) && near(pos[2], 400.0), 'position_of non-macOS logical')
    var pos_mac = core.platform_screens_position_of(laid, true, 2000.0, 800.0, 2.0, true)
    check(pos_mac[0] && near(pos_mac[1], 1000.0) && near(pos_mac[2], 400.0), 'position_of macOS scales')
    var pos_none = core.platform_screens_position_of(laid, false, 0.0, 0.0, 1.0, false)
    check(!pos_none[0], 'position_of missing')
    var pos_empty = core.platform_screens_position_of(empty, true, 500.0, 300.0, 2.0, false)
    check(pos_empty[0] && near(pos_empty[1], 250.0) && near(pos_empty[2], 150.0), 'position_of fallback window scale')

    // lay_out with only non-primary screens uses index 0 as root.
    var lonely = vec<core.platform_screen_t>.alloc(&ac.heap, core.platform_screen_t{}, 0)
    lonely.push(core.platform_screen_new(render.rect_new(10.0, 20.0, 100.0, 80.0), 1.0, false))
    lonely.push(core.platform_screen_new(render.rect_new(110.0, 20.0, 200.0, 80.0), 1.0, false))
    core.platform_screens_lay_out(lonely)
    check(near(lonely[1].logical.x, 110.0) && near(lonely[1].logical.y, 20.0), 'lay_out root fallback index 0')

    println('platform_screens tests:', g_pass, 'passed,', g_fail, 'failed')
}
