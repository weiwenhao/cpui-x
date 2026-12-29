mod core

import cpui.src.render

// Value subset of crates/cpui/src/context.rs FrameOutput: every Boolean/scalar
// field and optional value flattened to has_* flags. CursorIcon stays an int.
// String fields are adopted Nax strings; clipboard_image carries the ported type.
pub type frame_output_t = struct {
    bool drawn
    bool repaint
    bool ime
    // What was composed is given up: the input method begins anew.
    bool ime_restart
    bool has_ime_area
    render.rect_t ime_area
    f32 damaged
    bool has_wake
    f64 wake
    int cursor
    bool has_clipboard
    string clipboard
    bool has_clipboard_image
    clipboard_image_t clipboard_image
    bool has_title
    string title
    bool has_fullscreen
    bool fullscreen
    bool has_always_on_top
    bool always_on_top
    bool has_decorations
    bool decorations
    bool has_click_through
    bool click_through
    bool has_window_position
    f32 window_x
    f32 window_y
    bool has_window_size
    f32 window_w
    f32 window_h
    bool minimize_window
    bool has_window_maximized
    bool window_maximized
    bool focus_window
    bool has_attention
    bool attention_has
    int attention
    bool has_badge
    bool badge_has
    string badge
    bool has_window_menu
    f32 window_menu_x
    f32 window_menu_y
    bool drag_window
    bool title_bar_double_click
    bool quit
    bool close_window
    bool request_close
    bool hide_window
    bool has_drag_out
    drag_out_t drag_out
    // FrameOutput::file_dialog: a file dialog to show, by its keyed id. The result comes back in
    // Input::file_dialog, none if cancelled, or the id in Input::file_dialog_unavailable.
    bool has_file_dialog
    u64 file_dialog_id
    file_dialog_t file_dialog
    // FrameOutput::open_windows: windows to open or raise, with their options. Empty until a
    // frame asks for one (no allocation).
    vec<window_open_t> open_windows
}
pub fn frame_output_new():frame_output_t {
    var o = frame_output_t{clipboard_image: clipboard_image_none()}
    o.drag_out = drag_out_none()
    return o
}
