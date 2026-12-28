import cpui.desktop as desktop
import cpui.core as core
import cpui.testkit as tk
import allocator as ac

// Ports of cpui-desktop's tray/tests.rs, the test of tray/platform/macos.rs and
// global_shortcuts/tests.rs. (single_instance/tests.rs is tests/single_instance_test.x.)

fn bitmap(u32 width, u32 height, vec<u8> rgba):core.bitmap_t {
    var made = core.bitmap_from_rgba(width, height, &rgba[0] as anyptr, rgba.len())
    tk.check(made.ok, 'bitmap made')
    return made.bitmap
}

fn bytes(vec<int> values):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < values.len() {
        out.push(values[i] as u8)
        i += 1
    }
    return out
}

fn ints4(int a, int b, int c, int d):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    v.push(a)
    v.push(b)
    v.push(c)
    v.push(d)
    return v
}

fn cat(vec<int> a, vec<int> b):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < a.len() {
        v.push(a[i])
        i += 1
    }
    i = 0
    for i < b.len() {
        v.push(b[i])
        i += 1
    }
    return v
}

// tray/tests.rs (Windows and Linux in Rust; image::scaled is ported all the same).
fn an_icon_made_smaller_averages_by_alpha_and_keeps_its_shape() {
    // Half red, half clear: one pixel of it is red at half strength, not a darker red.
    var row = cat(ints4(255, 0, 0, 255), ints4(0, 0, 255, 0))
    var half = bitmap(2, 2, bytes(cat(row, row)))
    var one = desktop.tray_image_scaled(half, 1)
    tk.check(one.len() == 4 && one[0] == (255 as u8) && one[1] == (0 as u8) && one[2] == (0 as u8) && one[3] == (128 as u8), 'smaller: half red is red at half strength')
    // A wide icon is centered in the square, with clear rows above and below.
    var white = vec<int>.alloc(&ac.heap, 255, 8)
    var wide = bitmap(2, 1, bytes(white))
    var square = desktop.tray_image_scaled(wide, 4)
    [int; 16] expect = [0, 0, 0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 0]
    var same = square.len() == 64
    var i = 0
    for i < 16 && same {
        if square[i * 4 + 3] as int != expect[i] { same = false }
        i += 1
    }
    tk.check(same, 'smaller: a wide icon is centered with clear rows above and below')
}

// tray/platform/macos.rs
fn only_black_and_transparent_pixels_make_a_template() {
    var black = bitmap(2, 1, bytes(cat(ints4(0, 0, 0, 255), ints4(255, 255, 255, 0))))
    tk.check(desktop.tray_is_template(black), 'template: black and clear')
    var colored = bitmap(2, 1, bytes(cat(ints4(0, 0, 0, 255), ints4(0, 0, 255, 255))))
    tk.check(!desktop.tray_is_template(colored), 'template: not with color')
    var clear = bitmap(1, 1, bytes(ints4(0, 0, 0, 0)))
    tk.check(!desktop.tray_is_template(clear), 'template: not all clear')
}

// global_shortcuts/tests.rs
fn only_a_shortcut_with_a_key_every_system_names_can_be_registered() {
    var apple = tk.is_apple()
    [string; 5] texts = ['mod-shift-space', 'alt-f12', 'ctrl-/', 'ctrl-alt-delete', 'ctrl-9']
    var i = 0
    for i < 5 {
        var parsed = core.shortcut_parse(texts[i], apple)
        var (ok, target) = desktop.gs_target_of(parsed.value, apple)
        tk.check(parsed.ok && ok, tk.cat('shortcut can be registered: ', texts[i]))
        i += 1
    }
    // A key with no name, a character outside ASCII, and Command where there is none.
    var (a, ta) = desktop.gs_target_of(core.shortcut_new_key(core.KEY_SELECT_ALL), apple)
    tk.check(!a, 'shortcut: SelectAll is unsupported')
    var (b, tb) = desktop.gs_target_of(core.shortcut_command(core.keycode_char(233), apple), apple)
    tk.check(!b, 'shortcut: a character outside ASCII is unsupported')
    var cmd = core.shortcut_parse('cmd-k', apple)
    var (c, tc) = desktop.gs_target_of(cmd.value, apple)
    tk.check(c == apple, 'shortcut: Command only where there is one')
}

// Not a Rust test: a Carbon hot key is registered, refused a second time, and let go. Other systems have none yet.
fn global_shortcuts_register_and_let_go() {
    var (shortcuts, error) = desktop.global_shortcuts_new('cpui.test')
    if !tk.is_apple() {
        tk.check(error.kind == desktop.DESKTOP_ERROR_UNSUPPORTED, 'global shortcuts: unsupported')
        return
    }
    tk.check(error.kind < 0, 'global shortcuts: made')
    var parsed = core.shortcut_parse('ctrl-alt-shift-f12', tk.is_apple())
    var first = shortcuts.register(parsed.value, 'test')
    tk.check(first.kind < 0, tk.cat('global shortcuts: registered ', tk.itoa(first.kind)))
    var again = shortcuts.register(parsed.value, 'test')
    tk.check(again.kind == desktop.DESKTOP_ERROR_TAKEN, 'global shortcuts: held twice is taken')
    shortcuts.unregister(parsed.value)
    tk.check(shortcuts.held.len() == 0 && shortcuts.events().len() == 0, 'global shortcuts: let go')
    shortcuts.drop()
}

fn main() {
    global_shortcuts_register_and_let_go()
    an_icon_made_smaller_averages_by_alpha_and_keeps_its_shape()
    only_black_and_transparent_pixels_make_a_template()
    only_a_shortcut_with_a_key_every_system_names_can_be_registered()
    tk.report('desktop_rust')
}
