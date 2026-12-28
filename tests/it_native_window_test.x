import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// The native window of app/view.rs, app/runner.rs and platform.rs, read back from a hidden system
// window: the options it opens with, the cursor, attention, the badge, the system's window drag,
// file dialogs, the screens and the appearance. Where no native backend is linked only the
// context's part is checked.

fn apple():bool {
    return core.platform_native_backend_name() == 'appkit-dynamic'
}

type win_app_t:core.app_t = struct {
    int frames
    int cursor
    bool ask_attention
    int attention
    bool cancel_attention
    bool set_badge
    string badge
    bool clear_badge
    bool show_dialog
    core.file_dialog_t dialog
    int outcome
    vec<string> paths
    bool read_monitors
    int monitor_count
    int primaries
    bool monitors_inside
    bool has_window_monitor
    bool window_monitor_listed
    bool set_appearance
    int appearance
    int downs
}

pub fn win_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.frames += 1
    if ui.take_key(core.KEY_DOWN) { self.downs += 1 }
    ui.set_cursor(self.cursor)
    if self.ask_attention { ui.request_attention(self.attention) }
    if self.cancel_attention { ui.cancel_attention() }
    if self.set_badge { ui.set_badge(self.badge) }
    if self.clear_badge { ui.clear_badge() }
    if self.set_appearance { ui.set_appearance(self.appearance) }
    if self.show_dialog {
        self.show_dialog = false
        ui.show_file_dialog('open', self.dialog)
    }
    var outcome = ui.file_dialog_outcome('open')
    if outcome.kind != core.FILE_DIALOG_OUTCOME_NONE {
        self.outcome = outcome.kind
        self.paths = outcome.paths
    }
    if self.read_monitors {
        var monitors = ui.monitors()
        self.monitor_count = monitors.len()
        self.primaries = 0
        self.monitors_inside = true
        var i = 0
        for i < monitors.len() {
            var m = monitors[i]
            if m.primary { self.primaries += 1 }
            if m.scale < 1.0 || m.work_area.w <= 0.0 || m.work_area.w > m.bounds.w + 0.5 || m.work_area.h > m.bounds.h + 0.5 {
                self.monitors_inside = false
            }
            i += 1
        }
        var current = ui.window_monitor()
        self.has_window_monitor = current[0]
        self.window_monitor_listed = false
        if current[0] {
            i = 0
            for i < monitors.len() {
                var b = monitors[i].bounds
                if b.x == current[1].bounds.x && b.y == current[1].bounds.y && b.w == current[1].bounds.w && b.h == current[1].bounds.h {
                    self.window_monitor_listed = true
                }
                i += 1
            }
        }
    }
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d <= 1.0
}

// view.rs an_old_dialog_cannot_consume_a_new_request_with_the_same_id.
fn an_old_dialog_cannot_consume_a_new_request_with_the_same_id() {
    // Two requests for the same id: the old one, 1, and the current one, 2.
    var pending = true
    u64 current = 2
    tk.check(!core.app_view_finish_file_dialog(pending, current, 1), 'an old answer is dropped')
    tk.check(core.app_view_finish_file_dialog(pending, current, 2), 'the current answer finishes the request')
    pending = false
    tk.check(!core.app_view_finish_file_dialog(pending, current, 2), 'it finishes it once')
}

// apple/title_bar.rs double_click: what System Settings choose.
fn a_title_bar_double_click_follows_the_setting() {
    tk.check(core.platform_double_click_of('Minimize') == core.PLATFORM_DOUBLE_CLICK_MINIMIZE, 'Minimize minimizes')
    tk.check(core.platform_double_click_of('None') == core.PLATFORM_DOUBLE_CLICK_NOTHING, 'None does nothing')
    tk.check(core.platform_double_click_of('Maximize') == core.PLATFORM_DOUBLE_CLICK_ZOOM, 'Maximize zooms')
    tk.check(core.platform_double_click_of('') == core.PLATFORM_DOUBLE_CLICK_ZOOM, 'zoom by default')
    var read = core.platform_native_title_bar_double_click_action()
    tk.check(read >= core.PLATFORM_DOUBLE_CLICK_ZOOM && read <= core.PLATFORM_DOUBLE_CLICK_NOTHING, 'the setting reads as one of the three')
}

fn the_options_apply_when_the_window_opens() {
    var app = win_app_t{}
    var options = core.options_new('选项窗口').size(320.0, 200.0).position(40.0, 60.0).min_size(200.0, 100.0).max_size(900.0, 700.0).with_resizable(false).with_always_on_top(true).with_click_through(true).with_transparent(true).with_integrated_title_bar(true).appearance(core.APPEARANCE_DARK).with_zoom(1.25).with_locale(core.locale_ja()).text_scale(core.text_scale_fixed(1.5))
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), options, false)
    var ctx = &nat.runner.ui.ctx
    tk.check(ctx.appearance() == core.APPEARANCE_DARK, 'the context takes the appearance')
    tk.check(ctx.zoom() == 1.25, 'and the zoom')
    tk.check(ctx.locale().eq(core.locale_ja()), 'and the locale')
    tk.check(ctx.text_scale().kind == core.TEXT_SCALE_FIXED && ctx.text_scale().value == 1.5, 'and the text size')
    tk.check(ctx.theme().background.argb() == options.theme_dark.background.argb(), 'the dark theme shows')
    tk.check(ctx.theme().font_size == options.theme_dark.font_size * 1.5, 'at the text size')
    if !nat.has_window {
        nat.runner.start()
        nat.step_integrated(0.0)
        tk.check(app.frames >= 1, 'without a window the interface still draws')
        return
    }
    var h = nat.handle
    tk.check(core.platform_native_window_title(h) == '选项窗口', 'the title')
    var outer = core.platform_native_window_outer_rect(h)
    tk.check(outer.x == 40 && outer.y == 60, 'the position, its top left corner with the title bar')
    tk.check(!outer.visible, 'created hidden')
    var limits = core.platform_native_window_size_limits(h)
    tk.check(limits[0] == 200 && limits[1] == 100 && limits[2] == 900 && limits[3] == 700, 'the size limits')
    tk.check((core.platform_native_window_flags(h) & 1) == 0, 'not resizable')
    tk.check(core.platform_native_window_is_always_on_top(h), 'always on top')
    tk.check(core.platform_native_window_is_click_through(h) && nat.click_through, 'click through')
    tk.check(nat.transparent && nat.renderer.state.is_transparent(), 'transparent, with a renderer that keeps alpha')
    if apple() {
        var info = core.platform_native_window_rect(h)
        tk.check(info.width == 320, 'the content width')
        tk.check(!core.platform_native_window_is_opaque(h) && !core.platform_native_window_has_shadow(h), 'not opaque, without a shadow')
        tk.check(core.platform_native_window_titlebar_transparent(h) && !core.platform_native_window_title_visible(h) && core.platform_native_window_fullsize_content(h), 'the integrated title bar')
        tk.check(core.platform_native_system_dark(h), 'the window takes the dark appearance')
    }
    nat.runner.start()
    nat.step_integrated(0.0)
    tk.check(app.frames >= 1 && nat.shown, 'shown after its first frame')
    tk.check(!core.platform_native_window_outer_rect(h).visible, 'kept off the screen headless')
    nat.close_native_window()
}

fn a_centered_window_opens_in_the_middle_of_the_main_screen() {
    var app = win_app_t{}
    var options = core.options_new('中间').size(300.0, 180.0).centered().with_decorations(false)
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), options, false)
    if !nat.has_window { return }
    var h = nat.handle
    tk.check((core.platform_native_window_flags(h) & 2) == 0, 'without decorations')
    tk.check(nat.center && !nat.shown, 'moves to the middle when it shows')
    nat.runner.start()
    nat.step_integrated(0.0)
    tk.check(nat.shown && !nat.center, 'shown, once')
    var screens = core.platform_monitors(h)
    var monitors = screens[0]
    if monitors.len() == 0 { return }
    var main = 0
    var i = 0
    for i < monitors.len() {
        if monitors[i].primary { main = i }
        i += 1
    }
    var area = monitors[main].work_area
    var outer = core.platform_native_window_outer_rect(h)
    var at = core.platform_window_middle(area, outer.width as f32, outer.height as f32, area)
    tk.check(near(outer.x as f32, at[0]) && near(outer.y as f32, at[1]), 'in the middle of the work area')
    nat.close_native_window()
}

fn the_interface_sets_the_cursor() {
    var app = win_app_t{cursor: core.CURSOR_POINTER}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('光标').size(200.0, 120.0), false)
    if !nat.has_window { return }
    var h = nat.handle
    nat.runner.start()
    nat.step_integrated(0.0)
    tk.check(nat.cursor == core.CURSOR_POINTER && core.platform_native_window_cursor(h) == core.CURSOR_POINTER, 'the pointer')
    tk.check(core.platform_native_test_cursor_is(h, core.CURSOR_POINTER), 'the system pointer cursor')
    if apple() {
        tk.check(core.platform_native_test_reset_cursor_rects(h), 'the view shows it over its bounds')
    }
    app.cursor = core.CURSOR_TEXT
    nat.step_integrated(0.02)
    tk.check(core.platform_native_window_cursor(h) == core.CURSOR_TEXT && core.platform_native_test_cursor_is(h, core.CURSOR_TEXT), 'then the text cursor')
    app.cursor = core.CURSOR_MOVE
    nat.step_integrated(0.04)
    tk.check(core.platform_native_window_cursor(h) == core.CURSOR_MOVE && core.platform_native_test_cursor_is(h, core.CURSOR_MOVE), 'the move cursor')
    app.cursor = core.CURSOR_DEFAULT
    nat.step_integrated(0.06)
    tk.check(core.platform_native_window_cursor(h) == core.CURSOR_DEFAULT, 'back to the arrow')
    nat.close_native_window()
}

fn attention_is_asked_once_and_the_badge_shows() {
    var app = win_app_t{ask_attention: true, attention: core.ATTENTION_CRITICAL}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('注意').size(200.0, 120.0), false)
    if !nat.has_window { return }
    nat.runner.start()
    var before = core.platform_native_attention_calls()
    nat.step_integrated(0.0)
    nat.step_integrated(0.02)
    nat.step_integrated(0.04)
    tk.check(core.platform_native_attention_calls() == before + 1, 'asking every frame asks once')
    nat.apply_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_FOCUS})
    nat.step_integrated(0.06)
    tk.check(core.platform_native_attention_calls() == before + 1, 'a focused window does not ask')
    nat.apply_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_BLUR})
    nat.step_integrated(0.08)
    tk.check(core.platform_native_attention_calls() == before + 2, 'focus ended the request')
    app.ask_attention = false
    app.cancel_attention = true
    nat.step_integrated(0.1)
    nat.step_integrated(0.12)
    tk.check(core.platform_native_attention_calls() == before + 3, 'cancelling stops it, once')
    app.cancel_attention = false

    app.set_badge = true
    app.badge = '3'
    nat.step_integrated(0.14)
    tk.check(nat.badge_has && nat.badge == '3', 'the runner keeps the badge')
    if apple() {
        var shown = core.platform_native_badge()
        tk.check(shown[0] && shown[1] == '3', 'the Dock shows the badge')
    }
    app.set_badge = false
    app.clear_badge = true
    nat.step_integrated(0.16)
    tk.check(!nat.badge_has, 'cleared')
    if apple() {
        var gone = core.platform_native_badge()
        tk.check(!gone[0], 'the Dock badge is gone')
    }
    nat.close_native_window()
}

fn the_system_drag_keeps_the_release() {
    var app = win_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('拖动').size(200.0, 120.0), false)
    if !nat.has_window { return }
    nat.runner.start()
    nat.step_integrated(0.0)
    var out = core.frame_output_new()
    out.drag_window = true
    nat.runner.ui.ctx.input.down = true
    nat.apply_frame_output(&out)
    tk.check(!nat.runner.ui.ctx.input.down, 'the system has the press')
    var menu = core.frame_output_new()
    menu.has_window_menu = true
    menu.window_menu_x = 10.0
    menu.window_menu_y = 10.0
    tk.check(nat.apply_frame_output(&menu), 'the window menu, where the system has one')
    nat.close_native_window()
}

fn paths_of(string a, string b):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push(a)
    out.push(b)
    return out
}

fn a_file_dialog_shows_and_answers() {
    if apple() {
        var exts = vec<string>.alloc(&ac.heap, '', 0)
        exts.push('png')
        exts.push('jpg')
        var open = core.platform_native_test_file_dialog_panel(core.file_dialog_open_files().with_title('选择图片').with_directory('/tmp').with_filter('Images', exts))
        tk.check(open.ok && !open.save && open.can_choose_files && !open.can_choose_directories && open.multiple, 'an open panel for files')
        tk.check(open.message == '选择图片', 'its message is the title')
        tk.check(open.directory.len() >= 4 && open.content_types == 2, 'its folder and types')
        var folder = core.platform_native_test_file_dialog_panel(core.file_dialog_open_folder())
        tk.check(folder.ok && !folder.can_choose_files && folder.can_choose_directories && !folder.multiple, 'an open panel for a folder')
        var save = core.platform_native_test_file_dialog_panel(core.file_dialog_save_file().with_file_name('报告.txt'))
        tk.check(save.ok && save.save && save.can_create_directories && save.name == '报告.txt', 'a save panel with its name')
    }
    var app = win_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('文件').size(200.0, 120.0), false)
    if !nat.has_window { return }
    nat.runner.start()
    core.platform_native_test_file_dialog_answer(true, paths_of('/tmp/a.png', '/tmp/b.png'))
    app.dialog = core.file_dialog_open_files()
    app.show_dialog = true
    nat.step_integrated(0.0)
    tk.check(nat.dialog_open, 'the dialog is asked for')
    var frame = 1
    for frame < 6 && app.outcome == core.FILE_DIALOG_OUTCOME_NONE {
        nat.step_integrated((frame as f64) * 0.02)
        frame += 1
    }
    if apple() {
        tk.check(app.outcome == core.FILE_DIALOG_OUTCOME_CHOSEN, 'the answer comes back chosen')
        tk.check(app.paths.len() == 2 && app.paths[0] == '/tmp/a.png' && app.paths[1] == '/tmp/b.png', 'with its paths')
    } else {
        tk.check(app.outcome == core.FILE_DIALOG_OUTCOME_UNAVAILABLE, 'the dialog could not be shown')
    }
    tk.check(!nat.dialog_open, 'the window may show another')
    if apple() {
        core.platform_native_test_file_dialog_answer(false, vec<string>.alloc(&ac.heap, '', 0))
        app.outcome = core.FILE_DIALOG_OUTCOME_NONE
        app.dialog = core.file_dialog_save_file()
        app.show_dialog = true
        nat.step_integrated(0.2)
        frame = 0
        for frame < 5 && app.outcome == core.FILE_DIALOG_OUTCOME_NONE {
            nat.step_integrated(0.22 + (frame as f64) * 0.02)
            frame += 1
        }
        tk.check(app.outcome == core.FILE_DIALOG_OUTCOME_CANCELLED, 'a cancelled dialog')
    }
    nat.close_native_window()
}

fn the_screens_come_from_the_window() {
    var app = win_app_t{read_monitors: true}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('屏幕').size(200.0, 120.0).position(30.0, 40.0), false)
    nat.runner.start()
    nat.step_integrated(0.0)
    if !nat.has_window {
        tk.check(app.monitor_count == 0 && !app.has_window_monitor, 'no screens without a window')
        return
    }
    var h = nat.handle
    var listed = core.platform_native_monitors(h)
    tk.check(app.monitor_count == listed.len(), 'Ui::monitors lists the system screens')
    if listed.len() > 0 {
        tk.check(app.primaries == 1, 'one of them the main one')
        tk.check(app.monitors_inside, 'each with a scale and a work area within it')
        tk.check(app.has_window_monitor && app.window_monitor_listed, 'the window is on one of them')
    }
    tk.check(nat.screens_watched, 'read, the screens are watched')
    if apple() {
        tk.check(nat.runner.ui.ctx.window_state.monitors_read, 'read once')
        tk.check(core.platform_native_test_post_screens_changed(), 'the screens change')
        nat.pump_events()
        tk.check(!nat.runner.ui.ctx.window_state.monitors_read, 'and are read again when next asked for')
        nat.step_integrated(0.02)
        tk.check(nat.runner.ui.ctx.window_state.monitors_read && app.monitor_count == listed.len(), 'read again')
    }
    nat.close_native_window()
}

fn the_appearance_reaches_the_window() {
    var app = win_app_t{set_appearance: true, appearance: core.APPEARANCE_DARK}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('外观').size(200.0, 120.0).appearance(core.APPEARANCE_LIGHT), false)
    if !nat.has_window { return }
    var h = nat.handle
    if apple() { tk.check(!core.platform_native_system_dark(h), 'opened light') }
    nat.runner.start()
    nat.step_integrated(0.0)
    tk.check(nat.appearance == core.APPEARANCE_DARK, 'the window follows the interface')
    if apple() {
        tk.check(core.platform_native_system_dark(h) && nat.runner.ui.ctx.settings.system_dark, 'its title bar dark, as the context reads it')
    }
    app.appearance = core.APPEARANCE_LIGHT
    nat.step_integrated(0.02)
    tk.check(nat.appearance == core.APPEARANCE_LIGHT, 'and back')
    if apple() { tk.check(!core.platform_native_system_dark(h), 'light again') }
    nat.close_native_window()
}

// Runner::resumed draws the first frame before any event: one that came first waits for the next.
fn an_event_before_the_first_frame_is_kept_for_the_next() {
    if !apple() { return }
    var app = win_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('先画').size(200.0, 120.0), false)
    if !nat.has_window { return }
    // A window that may show, but waits for the one it is over: it stays off the screen.
    nat.show_allowed = true
    nat.parent_waiting = true
    nat.runner.start()
    core.platform_native_test_post_keycode(125, 1)
    nat.step_integrated(0.0)
    tk.check(app.frames >= 1 && app.downs == 0, 'the first frame comes before the events')
    nat.step_integrated(0.02)
    tk.check(app.downs == 1, 'the key pressed before it is not lost')
    tk.check(!core.platform_native_window_outer_rect(nat.handle).visible, 'off the screen')
    nat.close_native_window()

    // One that is never to show looks for events first.
    var hidden = win_app_t{}
    var other = core.app_runner_native_new_options(core.app_runner_app_for(&hidden), core.options_new('隐藏').size(200.0, 120.0), false)
    other.runner.start()
    core.platform_native_test_post_keycode(125, 1)
    other.step_integrated(0.0)
    tk.check(hidden.downs == 1, 'a window kept hidden takes them with its first frame')
    other.close_native_window()
}

// View::show presents the frame drawn before the window shows only if it is whole and fits; a
// window of another size or scale is drawn again.
fn a_window_shows_with_a_frame_that_fits_it() {
    if !apple() { return }
    var app = win_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('首帧').size(200.0, 120.0), false)
    if !nat.has_window { return }
    var h = nat.handle
    nat.runner.start()
    tk.check(!nat.frame_fits_window(), 'nothing drawn yet')
    nat.step_integrated(0.0)
    tk.check(nat.frame_fits_window(), 'the first frame fits')
    tk.check(nat.present(), 'a hidden window takes it')
    nat.step_integrated(0.02)
    tk.check(nat.renderer.last_skipped, 'with no change nothing is drawn or presented again')

    core.platform_native_window_resize(h, 260, 140)
    tk.check(!nat.frame_fits_window(), 'not once the window has another size')
    nat.step_integrated(0.04)
    tk.check(!nat.renderer.last_skipped && nat.frame_fits_window(), 'the next step draws again')
    tk.check(nat.renderer.width == (260.0 * nat.runner.scale) as i32 && nat.renderer.height == (140.0 * nat.runner.scale) as i32, 'at that size')

    var scale = nat.runner.scale
    nat.apply_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_DPI_CHANGED, a: (scale * 192.0) as i32})
    tk.check(!nat.frame_fits_window(), 'nor at another scale')
    nat.step_integrated(0.06)
    tk.check(!nat.renderer.last_skipped && nat.renderer.width == (520.0 * scale) as i32, 'drawn again at the new scale')
    nat.apply_event(core.platform_native_event_t{kind: core.PLATFORM_NATIVE_EVENT_DPI_CHANGED, a: (scale * 96.0) as i32})
    nat.step_integrated(0.08)
    tk.check(nat.frame_fits_window(), 'and back')
    nat.close_native_window()
}

fn main() {
    an_old_dialog_cannot_consume_a_new_request_with_the_same_id()
    a_title_bar_double_click_follows_the_setting()
    the_options_apply_when_the_window_opens()
    a_centered_window_opens_in_the_middle_of_the_main_screen()
    the_interface_sets_the_cursor()
    attention_is_asked_once_and_the_badge_shows()
    the_system_drag_keeps_the_release()
    a_file_dialog_shows_and_answers()
    the_screens_come_from_the_window()
    the_appearance_reaches_the_window()
    an_event_before_the_first_frame_is_kept_for_the_next()
    a_window_shows_with_a_frame_that_fits_it()
    tk.report('it_native_window')
}
