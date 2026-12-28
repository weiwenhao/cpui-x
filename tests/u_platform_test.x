import cpui.core as core
import cpui.render as render
import cpui.testkit as tk
import allocator as ac

// Unit tests of crates/cpui/src/platform (tests.rs): clipboard newline conversion, shortcut keys
// and screen layout.
//
// Left out, as they test other platforms than macOS: only_whole_notches_of_a_wheel_glide (Windows
// and Linux), a_touchpad_viewport_reports_pans_and_pinches and
// a_wheel_message_with_control_reads_as_control_held (Windows), and
// an_x11_screen_takes_its_own_work_area_or_else_the_desktops (X11). platform/badge_icon's tests
// are tests/badge_icon_test.x.

fn pasted_text_uses_unix_newlines() {
    tk.check(core.platform_unix_newlines('a\r\nb\rc\nd') == 'a\nb\nc\nd', 'pasted: CRLF and CR become LF')
    tk.check(core.platform_unix_newlines('plain') == 'plain', 'pasted: plain text stays')
}

fn copied_text_uses_windows_newlines_without_doubling() {
    tk.check(core.platform_windows_newlines('a\nb') == 'a\r\nb', 'copied: LF becomes CRLF')
    tk.check(core.platform_windows_newlines('a\r\nb\rc') == 'a\r\nb\r\nc', 'copied: without doubling')
}

fn rect_is(render.rect_t r, f32 x, f32 y, f32 w, f32 h):bool {
    return r.x == x && r.y == y && r.w == w && r.h == h
}

fn screens_of_different_scales_sit_side_by_side_in_logical_pixels() {
    // A main screen at 100%, and to its right, 200 pixels lower, a laptop's at 150%.
    var screens = vec<core.platform_screen_t>.alloc(&ac.heap, core.platform_screen_t{}, 0)
    screens.push(core.platform_screen_new(render.rect_new(0.0, 0.0, 1920.0, 1080.0), 1.0, true))
    screens.push(core.platform_screen_new(render.rect_new(1920.0, 200.0, 2880.0, 1800.0), 1.5, false))
    core.platform_screens_lay_out(screens)
    // Each its own size, the laptop's against the main screen's right edge: no overlap.
    tk.check(rect_is(screens[1].logical, 1920.0, 200.0, 1920.0, 1200.0), 'screens: the laptop against the right edge')
    var logical = core.platform_screens_to_logical(screens, 2400.0, 500.0)
    tk.check(logical[0] && logical[1] == 2240.0 && logical[2] == 400.0, 'screens: to logical')
    var physical = core.platform_screens_to_physical(screens, 2240.0, 400.0)
    tk.check(physical[0] && physical[1] == 2400.0 && physical[2] == 500.0, 'screens: to physical')
}

fn main() {
    pasted_text_uses_unix_newlines()
    copied_text_uses_windows_newlines_without_doubling()
    screens_of_different_scales_sit_side_by_side_in_logical_pixels()
    tk.report('u_platform')
}
