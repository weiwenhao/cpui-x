import cpui.core as core
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var kinds_files = core.platform_drop_kinds_new(true, false)
    var kinds_text = core.platform_drop_kinds_new(false, true)
    check(core.platform_drop_kinds_any(kinds_files), 'kinds files any')
    check(core.platform_drop_kinds_any(kinds_text), 'kinds text any')
    check(!core.platform_drop_kinds_any(core.platform_drop_kinds_new(false, false)), 'kinds none not any')

    // Empty state: nothing changed yet.
    var state = core.platform_drop_state_new()
    var t0 = state.take()
    check(!t0[0], 'new state take reports no change')

    // Hover over: stored until taken once.
    state.over(kinds_files, 12.0, 34.0)
    var t1 = state.take()
    check(t1[0], 'over changes state')
    var d1 = t1[1]
    check(d1.has_hover && d1.hover.kinds.files && !d1.hover.kinds.text, 'hover kinds')
    check(d1.hover.at_x == 12.0 && d1.hover.at_y == 34.0, 'hover position')
    check(d1.files.len() == 0 && !d1.has_text && !d1.has_at, 'hover has no drop payload')
    var t1b = state.take()
    check(!t1b[0], 'second take without change reports none')

    // Moving over replaces the hover; left clears it.
    state.over(kinds_text, 1.0, 2.0)
    state.left()
    var t2 = state.take()
    check(t2[0] && !t2[1].has_hover, 'left clears hover')

    // Dropping files and text: hover ends, files accumulate, text kept with position.
    var files = vec<string>.alloc(&ac.heap, '', 0)
    files.push('a.txt')
    files.push('b.txt')
    state.over(kinds_files, 5.0, 6.0)
    state.dropped(files, true, 'hello', 7.0, 8.0)
    var t3 = state.take()
    check(t3[0], 'dropped changes state')
    var d3 = t3[1]
    check(!d3.has_hover, 'dropped clears hover')
    check(d3.files.len() == 2 && d3.files[0] == 'a.txt' && d3.files[1] == 'b.txt', 'dropped files kept in order')
    check(d3.has_text && d3.text == 'hello', 'dropped text')
    check(d3.has_at && d3.at_x == 7.0 && d3.at_y == 8.0, 'dropped position')

    // Files without text keep text already waiting; files accumulate across drops.
    var more = vec<string>.alloc(&ac.heap, '', 0)
    more.push('c.txt')
    state.dropped(more, false, '', 9.0, 10.0)
    var t4 = state.take()
    var d4 = t4[1]
    check(t4[0] && d4.files.len() == 1 && d4.files[0] == 'c.txt', 'files accumulate after take')
    check(!d4.has_text && d4.has_at && d4.at_x == 9.0 && d4.at_y == 10.0, 'empty text not kept, position kept')
    state.dropped(more, true, 'new', 3.0, 4.0)
    state.dropped(more, false, '', 5.0, 6.0)
    var t5 = state.take()
    check(t5[1].files.len() == 2 && t5[1].has_text && t5[1].text == 'new', 'files extend and text survives without new text')
    check(t5[1].at_x == 5.0 && t5[1].at_y == 6.0, 'latest drop position wins')

    var t6 = state.take()
    check(!t6[0], 'state clear after take')

    println('platform_drops tests:', g_pass, 'passed,', g_fail, 'failed')
}
