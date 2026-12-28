import cpui.core as core
import cpui.render as render

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    // Platform tags: the cfg! decisions of platform.rs.
    check(core.platform_wheel_whole_notches(core.PLATFORM_WINDOWS) && core.platform_wheel_whole_notches(core.PLATFORM_LINUX) && !core.platform_wheel_whole_notches(core.PLATFORM_MACOS), 'whole wheel notches per platform')

    // Native handles and the FFI boundary result codes.
    var none = core.platform_native_handle_none()
    check(!core.platform_native_handle_valid(none), 'empty handle invalid')
    var zero = core.platform_native_handle_t{kind: core.PLATFORM_HANDLE_WIN32_HWND, id: 0}
    check(!core.platform_native_handle_valid(zero), 'zero id invalid')
    var wrong = core.platform_native_handle_t{kind: core.PLATFORM_HANDLE_NONE, id: 42}
    check(!core.platform_native_handle_valid(wrong), 'none kind invalid')

    // macOS work-area conversion from AppKit points to physical pixels.
    var wa = core.platform_apple_work_area(core.platform_work_area_args_t{frame: render.rect_new(0.0, 0.0, 1440.0, 900.0), visible: render.rect_new(0.0, 0.0, 1440.0, 860.0), monitor: render.rect_new(0.0, 0.0, 2880.0, 1800.0), scale: 2.0})
    check(wa.x == 0.0 && wa.y == 80.0 && wa.w == 2880.0 && wa.h == 1720.0, 'macOS work area menu bar top')
    var wl = core.platform_apple_work_area(core.platform_work_area_args_t{frame: render.rect_new(0.0, 0.0, 1440.0, 900.0), visible: render.rect_new(80.0, 0.0, 1360.0, 860.0), monitor: render.rect_new(0.0, 0.0, 2880.0, 1800.0), scale: 2.0})
    check(wl.x == 160.0 && wl.y == 80.0 && wl.w == 2720.0 && wl.h == 1720.0, 'macOS work area dock left')
    var wo = core.platform_apple_work_area(core.platform_work_area_args_t{frame: render.rect_new(0.0, 0.0, 1440.0, 900.0), visible: render.rect_new(0.0, 0.0, 1440.0, 860.0), monitor: render.rect_new(1440.0, 0.0, 3840.0, 2160.0), scale: 3.0})
    check(wo.x == 1440.0 && wo.y == 120.0 && wo.w == 3840.0 && wo.h == 2040.0, 'macOS work area off-origin monitor')

    // Wheel notch classification and step.
    check(core.platform_wheel_notches(core.PLATFORM_MACOS, 0.5, 0.25), 'macOS fractional wheel glides')
    check(core.platform_wheel_notches(core.PLATFORM_WINDOWS, 1.0, 2.0), 'Windows whole notches')
    check(!core.platform_wheel_notches(core.PLATFORM_WINDOWS, 1.5, 2.0), 'Windows fractional wheel does not glide')
    check(core.platform_wheel_notches(core.PLATFORM_WINDOWS, -1.0, 0.0), 'Windows negative whole notch')
    check(core.platform_wheel_notches(core.PLATFORM_LINUX, 1.0, -2.0), 'Linux whole notches')
    check(!core.platform_wheel_notches(core.PLATFORM_LINUX, 0.1, 0.0), 'Linux fractional wheel')
    check(core.platform_wheel_notches(core.PLATFORM_WEB, 0.2, 0.5), 'web fractional wheel glides')
    var ws1 = core.platform_wheel_step(core.PLATFORM_WINDOWS, 8.0, 20.0, 400.0, 500.0, true, 2.0, false, 3.0, false, 0.0)
    check(ws1[0] == 16.0 && ws1[1] == 500.0, 'wheel step Windows custom across, page down')
    var ws2 = core.platform_wheel_step(core.PLATFORM_WINDOWS, 8.0, 20.0, 400.0, 500.0, false, 2.0, true, 3.0, false, 0.0)
    check(ws2[0] == 400.0 && ws2[1] == 60.0, 'wheel step Windows page across, lines down')
    var ws3 = core.platform_wheel_step(core.PLATFORM_MACOS, 8.0, 20.0, 400.0, 500.0, false, 0.0, false, 0.0, true, 12.5)
    check(ws3[0] == 12.5 && ws3[1] == 12.5, 'wheel step macOS system line')
    var ws4 = core.platform_wheel_step(core.PLATFORM_MACOS, 8.0, 20.0, 400.0, 500.0, false, 0.0, false, 0.0, false, 0.0)
    check(ws4[0] == 10.0 && ws4[1] == 10.0, 'wheel step macOS default line')
    var ws5 = core.platform_wheel_step(core.PLATFORM_LINUX, 8.0, 20.0, 400.0, 500.0, false, 0.0, false, 0.0, false, 0.0)
    check(ws5[0] == 60.0 && ws5[1] == 60.0, 'wheel step Linux three lines')
    var ws6 = core.platform_wheel_step(core.PLATFORM_IOS, 8.0, 20.0, 400.0, 500.0, false, 0.0, false, 0.0, false, 0.0)
    check(ws6[0] == 20.0 && ws6[1] == 20.0, 'wheel step mobile one line')
    var ws7 = core.platform_wheel_step(core.PLATFORM_WEB, 8.0, 20.0, 400.0, 500.0, false, 0.0, false, 0.0, false, 0.0)
    check(ws7[0] == 20.0 && ws7[1] == 20.0, 'wheel step web one line')

    // Clipboard newline normalisation.
    // The cases of platform/tests.rs pasted_text_uses_unix_newlines are in u_platform_test.x.
    check(core.platform_unix_newlines('') == '', 'unix newlines empty')
    var w = core.platform_windows_newlines('a\nb')
    check(w == 'a\r\nb' && w.len() == 4, 'windows newlines LF to CRLF')
    check(core.platform_windows_newlines('a\r\nb') == 'a\r\nb', 'windows newlines keeps CRLF')
    check(core.platform_windows_newlines('plain') == 'plain', 'windows newlines leaves plain text')
    check(core.platform_windows_newlines('\n') == '\r\n', 'windows newlines lone LF')

    println('platform_backends tests:', g_pass, 'passed,', g_fail, 'failed')
}
