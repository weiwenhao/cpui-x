mod core

import allocator as ac
import cpui.src.render

// The calls of crates/cpui/src/platform.rs that View::frame and Runner::create make on the native
// window, above the per-system backends of platform_native.*.x: the screens (monitors), what a
// double click on the title bar does (title_bar_double_click, apple/title_bar.rs double_click),
// minimize, and the types the backends share (one native screen, a file dialog panel read back).

// ---- Screens (platform.rs monitors) ----

// One screen as the system reports it (a winit MonitorHandle): its bounds in physical pixels, its
// scale, whether it is the main one, and its work area in physical pixels where the system tells
// (Windows' rcWork, the frame without the menu bar and the Dock on macOS).
pub type platform_native_monitor_t = struct {
    render.rect_t physical
    f32 scale
    bool primary
    bool has_work
    render.rect_t work
}

// screens::read of the screens `h` can be on.
fn platform_screens_of(platform_native_handle_t h, bool is_macos):vec<platform_screen_t> {
    var handles = platform_native_monitors(h)
    defer handles.deinit()
    return platform_screens_from(handles, is_macos)
}

fn platform_screens_from(vec<platform_native_monitor_t> handles, bool is_macos):vec<platform_screen_t> {
    var raws = platform_monitors_raw(handles)
    defer raws.deinit()
    return platform_screens_read(raws, is_macos)
}

// platform::monitors on what the backend read: the screens laid out (screens::read), each a
// Monitor with its work area within its bounds, and the bounds of each in physical pixels.
pub fn platform_monitors_from(vec<platform_native_monitor_t> handles, bool is_macos):(vec<monitor_t>, vec<render.rect_t>) {
    var screens = platform_screens_from(handles, is_macos)
    var monitors = vec<monitor_t>.alloc(&ac.heap, monitor_t{}, 0)
    var physical = vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0)
    for var i = 0; i < screens.len(); i += 1 {
        var screen = screens[i]
        var bounds = screen.physical
        // Where the system does not tell, the work area is the whole screen.
        var area = bounds
        if handles[i].has_work {
            var work = handles[i].work.intersect(bounds)
            if work.w > 0.0 && work.h > 0.0 { area = work }
        }
        monitors.push(monitor_t{
            bounds: screen.logical,
            work_area: platform_screen_logical_area(screen, area),
            scale: screen.scale,
            primary: screen.primary,
        })
        physical.push(bounds)
    }
    screens.deinit()
    return (monitors, physical)
}

// platform::monitors: the screens `h` can be on, and the bounds of each in physical pixels; none
// without a native window.
pub fn platform_monitors(platform_native_handle_t h):(vec<monitor_t>, vec<render.rect_t>) {
    var handles = platform_native_monitors(h)
    defer handles.deinit()
    return platform_monitors_from(handles, platform_native_backend_name() == 'appkit-dynamic')
}

// ---- The title bar's double click (platform.rs title_bar_double_click) ----

// apple/title_bar.rs DoubleClick: what a double click on the title bar does, as set in System
// Settings.
pub const PLATFORM_DOUBLE_CLICK_ZOOM = 0
pub const PLATFORM_DOUBLE_CLICK_MINIMIZE = 1
pub const PLATFORM_DOUBLE_CLICK_NOTHING = 2

// apple/title_bar.rs double_click: the AppleActionOnDoubleClick setting. Zoom, the default, also
// stands in for settings that cannot be performed here.
pub fn platform_double_click_of(string action):int {
    if action == 'Minimize' { return PLATFORM_DOUBLE_CLICK_MINIMIZE }
    if action == 'None' { return PLATFORM_DOUBLE_CLICK_NOTHING }
    return PLATFORM_DOUBLE_CLICK_ZOOM
}

// platform::minimize: minimizes the window unless it minimizes only with its parent (a window
// over another has no minimize button).
pub fn platform_minimize(platform_native_handle_t h):bool {
    return platform_native_window_minimize(h)
}

// platform::title_bar_double_click: does what a double click on the title bar does: on macOS what
// System Settings choose (zoom, minimize or nothing), elsewhere maximize or restore.
pub fn platform_title_bar_double_click(platform_native_handle_t h):bool {
    var action = platform_native_title_bar_double_click_action()
    if action == PLATFORM_DOUBLE_CLICK_MINIMIZE { return platform_minimize(h) }
    if action == PLATFORM_DOUBLE_CLICK_NOTHING { return true }
    return platform_native_window_set_maximized(h, !platform_native_window_is_maximized(h))
}

// ---- File dialogs ----

// What a file dialog panel was set to, read back from the panel without running it (a test of
// platform/apple/file_dialog.rs present's settings).
pub type platform_native_panel_info_t = struct {
    bool ok
    bool save
    bool can_choose_files
    bool can_choose_directories
    bool multiple
    bool can_create_directories
    string message
    string name
    string directory
    int content_types
}
