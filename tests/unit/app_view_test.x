import allocator as ac
import cpui.src.core
import cpui.src.font.{font_set_default, font_spec_name, font_spec_path, font_stack_monospaced}
import cpui.src.render
import cpui.src.testkit as tk

// Unit tests of crates/cpui/src/app/view.rs, and how the native runner takes the Options fields
// that View::new, View::attributes and Runner::new/create read (app.rs, app/runner.rs).
//
// an_old_dialog_cannot_consume_a_new_request_with_the_same_id is in integration/native_window_test.x.

fn decorations_change_only_when_the_setting_changes() {
    var none = core.app_view_decoration_change(true, false, false, false)
    tk.check(!none[0], 'decorations: none asked, no change')
    var windows = core.platform_native_backend_name() == 'win32-user32'
    // Not on mobile or the web: nax targets neither.
    var supported = true
    [bool; 2] currents = [true, false]
    var k = 0
    for k < 2 {
        var current = currents[k]
        var same = core.app_view_decoration_change(current, true, current, false)
        tk.check(!same[0], 'decorations: the same setting is no change')
        var other = core.app_view_decoration_change(current, true, !current, false)
        tk.check(other[0] == supported && (!other[0] || other[1] == !current), 'decorations: another setting changes')
        var transparent = core.app_view_decoration_change(current, true, !current, true)
        var expected = supported && !windows
        tk.check(transparent[0] == expected && (!transparent[0] || transparent[1] == !current), 'decorations: a transparent window, except on Windows')
        k += 1
    }
}

fn asking_for_attention_every_frame_asks_once_until_the_window_is_focused() {
    var asked = core.platform_attention_new()
    var a1 = asked.ask(true, core.ATTENTION_CRITICAL)
    tk.check(a1[0] && a1[1] && a1[2] == core.ATTENTION_CRITICAL, 'attention: asks critical')
    var a2 = asked.ask(true, core.ATTENTION_CRITICAL)
    tk.check(!a2[0], 'attention: not restarted')
    var a3 = asked.ask(true, core.ATTENTION_INFORMATIONAL)
    tk.check(a3[0] && a3[1] && a3[2] == core.ATTENTION_INFORMATIONAL, 'attention: passing')
    asked.focus(true)
    var a4 = asked.ask(true, core.ATTENTION_INFORMATIONAL)
    tk.check(!a4[0], 'attention: a focused window does not ask')
    asked.focus(false)
    var a5 = asked.ask(true, core.ATTENTION_INFORMATIONAL)
    tk.check(a5[0] && a5[1] && a5[2] == core.ATTENTION_INFORMATIONAL, 'attention: focus ended it')
    var a6 = asked.ask(false, 0)
    tk.check(a6[0] && !a6[1], 'attention: Some(None)')
    var a7 = asked.ask(false, 0)
    tk.check(!a7[0], 'attention: None')
}

fn a_centered_window_stays_on_the_screen() {
    var screen = render.rect_new(0.0, 0.0, 1600.0, 1000.0)
    var m = core.platform_window_middle(screen, 800.0, 600.0, screen)
    tk.check(m[0] == 400.0 && m[1] == 200.0, 'centered: in the middle')
    // Over a parent near the right edge, and larger than the screen.
    var parent = render.rect_new(1300.0, 100.0, 300.0, 200.0)
    var m2 = core.platform_window_middle(parent, 400.0, 300.0, screen)
    tk.check(m2[0] == 1200.0 && m2[1] == 50.0, 'centered: over a parent, on the screen')
    var m3 = core.platform_window_middle(screen, 2000.0, 1200.0, screen)
    tk.check(m3[0] == 0.0 && m3[1] == 0.0, 'centered: larger than the screen')
}

// ---- The Options fields the native runner takes ----

type view_app_t:core.app_t = struct {
    int frames
}

pub fn view_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.frames += 1
    ui.text('选项').show()
}

// Runner::new: the main window shares the options' keymap (Options::keymap: only the main
// window's is used).
fn the_main_window_takes_the_keymap_of_the_options() {
    var app = view_app_t{}
    var keymap = core.action_keymap_new()
    keymap.bind('mod-s', 'save', tk.is_apple())
    var options = core.options_new('键').size(200.0, 120.0).with_keymap(keymap)
    tk.check(options.keymap.keys('save', tk.is_apple()).len() == 1, 'keymap: Options::keymap holds the binding')
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), options, false)
    tk.check(nat.runner.ui.keymap().keys('save', tk.is_apple()).len() == 1, 'keymap: the window has it')
    tk.check(nat.runner.ui.ctx.actions.keymap.eq(&keymap), 'keymap: the same bindings')
    nat.close_native_window()
}

// Runner::new and Runner::create: the renderer's fonts are the options' (Options::font,
// mono_font and fonts).
fn the_window_draws_with_the_fonts_of_the_options() {
    var plain = core.options_new('字').size(200.0, 120.0)
    tk.check(plain.fonts.ui.len() == 0 && plain.fonts.mono.len() == 0, 'fonts: none by default')
    var two = plain.font(font_spec_name('Menlo')).font(font_spec_path('fonts/Custom.ttf'))
    tk.check(two.fonts.ui.len() == 2, 'fonts: Options::font appends')
    tk.check(plain.mono_font(font_spec_name('Menlo')).fonts.mono.len() == 1, 'fonts: Options::mono_font appends')

    var a = view_app_t{}
    var defaults = core.app_runner_native_new_options(core.app_runner_app_for(&a), plain, false)
    var families = defaults.font_system.families.len()
    defaults.close_native_window()

    var set = font_set_default()
    var stack = font_stack_monospaced()
    stack.add(font_spec_path('/System/Library/Fonts/Monaco.ttf'))
    tk.check(set.add(stack) == 0, 'fonts: the first stack')
    var options = core.options_new('字').size(200.0, 120.0).with_fonts(set)
    tk.check(options.fonts.stacks.len() == 1, 'fonts: Options::fonts sets them')
    var b = view_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&b), options, false)
    tk.check(nat.font_system.families.len() == families + 1, 'fonts: the window has the stack of the options')
    nat.close_native_window()
}

// Options::app_id, icon and parent: what macOS does with them. The app's identity and a window's
// icon are Windows' and Linux's (macOS knows the app by its bundle and shows its icon); a parent
// that is not open, as none is when the main window opens, is ignored.
fn the_identity_icon_and_parent_of_the_options_open_the_window_as_on_macos() {
    [u8; 4] blue = [37, 99, 235, 255]
    var rgba = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < 16 * 16 {
        rgba.push(blue[0])
        rgba.push(blue[1])
        rgba.push(blue[2])
        rgba.push(blue[3])
        i += 1
    }
    var icon = core.bitmap_from_rgba(16, 16, &rgba[0] as anyptr, rgba.len())
    tk.check(icon.ok, 'identity: the icon is a bitmap')
    var options = core.options_new('Notes').size(200.0, 120.0).with_app_id('com.example.Notes').with_icon(icon.bitmap).parent(core.window_named('settings').id)
    tk.check(options.has_app_id && options.app_id == 'com.example.Notes', 'identity: Options::app_id')
    tk.check(options.has_icon, 'identity: Options::icon')
    tk.check(options.has_parent && options.parent_id == core.window_named('settings').id, 'identity: Options::parent')
    var app = view_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), options, false)
    nat.runner.start()
    nat.step_integrated(0.0)
    tk.check(app.frames >= 1, 'identity: the window opens and draws')
    nat.close_native_window()
}

// platform::text_scale: macOS has no text size setting, so the system's text scale is 1 there;
// Runner::create reads it into Context::set_system_text_scale.
fn the_window_reads_the_systems_text_size() {
    var app = view_app_t{}
    var nat = core.app_runner_native_new_options(core.app_runner_app_for(&app), core.options_new('字号').size(200.0, 120.0), false)
    if core.platform_native_backend_name() == 'appkit-dynamic' {
        tk.check(core.platform_native_text_scale(nat.handle) == 1.0, 'text size: 1 on macOS')
    }
    tk.check(nat.runner.ui.ctx.settings.system_text_scale == core.platform_native_text_scale(nat.handle), 'text size: the context has what the system reads')
    nat.close_native_window()
}

fn main() {
    decorations_change_only_when_the_setting_changes()
    asking_for_attention_every_frame_asks_once_until_the_window_is_focused()
    a_centered_window_stays_on_the_screen()
    the_main_window_takes_the_keymap_of_the_options()
    the_window_draws_with_the_fonts_of_the_options()
    the_identity_icon_and_parent_of_the_options_open_the_window_as_on_macos()
    the_window_reads_the_systems_text_size()
    tk.report('u_app_view')
}
