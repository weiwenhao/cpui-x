import cpui.core as core
import cpui.render as render
import cpui.testkit as tk
import allocator as ac

// Unit tests of crates/cpui/src/drag_out.rs: the picture beside the pointer, and files made only
// when a program asks for them.

fn the_picture_is_a_panel_that_fits_its_label_up_to_a_limit() {
    var short = core.drag_out_image('a.txt', tk.theme_light(), render.font_set_default(), 2.0, 1.0)
    var w = vec<u8>.alloc(&ac.heap, 119 as u8, 200)
    var long_label = string.alloc(&ac.heap, &w[0] as anyptr, 200)
    var long = core.drag_out_image(long_label, tk.theme_light(), render.font_set_default(), 2.0, 1.0)
    tk.check(short[0] && long[0], 'picture: drawn')
    if !short[0] || !long[0] { return }
    var s = short[1]
    var l = long[1]
    tk.check(s.width < l.width, 'picture: a longer label is wider')
    tk.check((l.width as f32) <= core.DRAG_OUT_IMAGE_MAX_WIDTH * 2.0, 'picture: up to the limit')
    tk.check(s.pixels.len() == (s.width * s.height) as int, 'picture: every pixel')
    // Rounded corners are clear and the panel is opaque inside.
    tk.check((s.pixels[0] >> 24) == 0, 'picture: a clear corner')
    var middle = s.pixels[((s.height / 2) * s.width) as int + 2]
    tk.check((middle >> 24) == 0xff, 'picture: opaque inside')
}

int g_made = 0

fn two_files():vec<string> {
    g_made += 1
    var paths = vec<string>.alloc(&ac.heap, '', 0)
    paths.push('/tmp/a.txt')
    paths.push('/tmp/b.txt')
    return paths
}

fn no_files():vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

fn same_paths(vec<string> a, vec<string> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn deferred_files_are_counted_at_once_and_made_once_when_asked_for() {
    g_made = 0
    var drag = core.drag_out_files_later(2, two_files)
    tk.check(!drag.is_empty(), 'deferred: not empty')
    tk.check(drag.label() == '2 files', 'deferred: counted at once')
    tk.check(g_made == 0, 'deferred: not made before a program asks')

    // drag.clone().later: a copy shares the paths, as the Arc does.
    var copy = drag
    tk.check(copy.has_later, 'deferred: later')
    var later = copy.later
    var first = later.paths()
    var second = later.paths()
    tk.check(same_paths(first, second) && first.len() == 2, 'deferred: the same paths')
    tk.check(g_made == 1, 'deferred: made once, and kept')

    tk.check(core.drag_out_files_later(1, no_files).label() == '1 file', 'deferred: one file')
    tk.check(core.drag_out_files_later(0, no_files).is_empty(), 'deferred: none is empty')
}

fn main() {
    the_picture_is_a_panel_that_fits_its_label_up_to_a_limit()
    deferred_files_are_counted_at_once_and_made_once_when_asked_for()
    tk.report('u_drag_out')
}
