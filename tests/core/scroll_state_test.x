import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var st = core.scroll_state_new()
    st.viewport = 100.0; st.extent = 250.0; st.offset = 40.0; st.seen = 1
    var m = st.metrics()
    check(m.max_offset() == 150.0 && m.progress() == 40.0 / 150.0, 'ScrollMetrics max/progress')
    check(st.overflows(), 'ScrollState overflows')
    check(st.room(3.0) == 110.0 && st.room(-3.0) == 40.0 && st.room(0.0) == 0.0, 'ScrollState room both directions')
    st.offset = 150.0
    check(st.at_end(), 'ScrollState at_end at max')
    st.offset = 149.5
    check(st.at_end(), 'ScrollState at_end within END_SLACK')
    st.shift(10.0)
    check(st.offset == 159.5 && st.extent == 260.0 && st.laid == 10.0, 'ScrollState shift moves offset/laid/extent')
    var vf = st.viewport_for(7, 7)
    check(vf[0], 'viewport_for own area when laid out')
    var v0 = core.scroll_state_t{}
    check(!v0.laid_out() && v0.at_end(), 'unlaid ScrollState not laid and considered at end')
    var clamped = core.scroll_state_t{offset: 500.0, viewport: 100.0, extent: 250.0}
    check(clamped.metrics().offset == 150.0, 'metrics clamps offset to max')
    var ss = core.scroll_setup_t{show: core.SCROLLBAR_AUTO, gutter: true}
    var st0 = core.style_column().p(4.0)
    var st1 = ss.make_room(st0, true, true)
    check(st1.padding.right == 18.0 && st1.padding.bottom == 18.0 && st0.padding.right == 4.0, 'ScrollSetup make_room gutter')
    var ssno = core.scroll_setup_t{show: core.SCROLLBAR_NEVER, gutter: true}
    check(ssno.make_room(st0, true, true).padding.right == 4.0, 'Scrollbar::Never makes no room')
    var tst = core.scroll_state_t{viewport: 100.0, extent: 250.0, offset: 75.0, frame: r.rect_new(0.0, 0.0, 100.0, 100.0)}
    var th = core.scroll_thumb_of(tst, false)
    check(th[0] && th[3] == 96.0 && th[1] == 28.8 && th[2] == 38.4, 'scroll thumb offset/length/track')
    tst.horizontal = true; tst.frame = r.rect_new(0.0, 0.0, 0.0, 100.0)
    check(!core.scroll_thumb_of(tst, false)[0], 'scroll thumb none when track empty')
    var tiny = core.scroll_state_t{viewport: 100.0, extent: 250.0, frame: r.rect_new(0.0,0.0,0.0,30.0)}
    check(core.scroll_thumb_of(tiny, false)[2] == 24.0, 'scroll thumb min length 24')
    println('core_scroll_state tests:', g_pass, 'passed,', g_fail, 'failed')
}
