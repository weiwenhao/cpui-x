import allocator as ac
import cpui.src.core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn keys_are(core.input_frame_t f, int a, int b):bool {
    var n = 0
    if a >= 0 { n += 1 }
    if b >= 0 { n += 1 }
    if f.keys.len() != n { return false }
    if a >= 0 && f.keys[0] != a { return false }
    if b >= 0 && f.keys[1] != b { return false }
    return true
}

// input/tests.rs text_after_a_key_waits_for_a_later_pass
fn test_text_after_a_key_waits_for_a_later_pass() {
    var input = core.input_frame_new()
    input.push_text('x')
    input.push_key(core.KEY_BACKSPACE)
    input.push_text('y')
    input.hold_later()
    check(input.text == 'x' && keys_are(input, core.KEY_BACKSPACE, -1), 'text after a key waits: the key and the text before it')
    input.end_frame()
    input.release_held()
    check(input.text == 'y' && keys_are(input, -1, -1), 'text after a key waits: then the text after it')
}

// A megabyte pasted: more than there is of the stack above the program.
fn test_long_text_is_added() {
    var input = core.input_frame_new()
    var bytes = vec<u8>.alloc(&ac.heap, 120 as u8, 1048576)
    var long = string.alloc(&ac.heap, &bytes[0] as anyptr, bytes.len())
    input.push_text('a')
    input.push_text(long)
    check(input.text.len() == 1048577 && input.text[0] == 97 && input.text[1048576] == 120, 'long text is added')
    input.clear_text()
    long.deinit()
    bytes.deinit()
}

// input/tests.rs keys_after_tab_wait_and_keep_their_place
fn test_keys_after_tab_wait_and_keep_their_place() {
    var input = core.input_frame_new()
    input.keys.push(core.KEY_LEFT)
    input.push_key(core.KEY_TAB)
    input.push_key(core.KEY_BACKSPACE)
    input.push_text('z')
    input.hold_later()
    check(keys_are(input, core.KEY_LEFT, core.KEY_TAB), 'keys after Tab wait')
    input.end_frame()
    input.release_held()
    // Backspace still comes before `z`, so `z` waits once more.
    input.hold_later()
    check(input.text == '' && keys_are(input, core.KEY_BACKSPACE, -1), 'keys after Tab keep their place: Backspace before z')
    input.end_frame()
    input.release_held()
    check(input.text == 'z', 'keys after Tab keep their place: then z')
}

// input/tests.rs a_typed_space_stays_with_its_text
fn test_a_typed_space_stays_with_its_text() {
    var input = core.input_frame_new()
    input.push_text('a')
    input.push_key(core.KEY_SPACE)
    input.push_text(' b')
    input.hold_later()
    check(input.text == 'a b' && keys_are(input, core.KEY_SPACE, -1), 'a typed space stays with its text')
}

// input/tests.rs text_after_a_space_still_follows_the_key_before_it
fn test_text_after_a_space_still_follows_the_key_before_it() {
    var input = core.input_frame_new()
    input.push_key(core.KEY_BACKSPACE)
    input.push_key(core.KEY_SPACE)
    input.push_text(' x')
    input.hold_later()
    check(input.text == '' && keys_are(input, core.KEY_BACKSPACE, -1), 'text after a space still follows the key before it')
}

// input/tests.rs insert_and_delete_copy_paste_and_cut_outside_apple_platforms, on both conventions.
fn test_insert_and_delete_copy_paste_and_cut_outside_apple_platforms() {
    var copy = core.shortcut_new(core.keycode_named(core.KEY_INSERT)).ctrl()
    var paste = core.shortcut_new(core.keycode_named(core.KEY_INSERT)).shift()
    var cut = core.shortcut_new(core.keycode_named(core.KEY_DELETE)).shift()
    check(copy.editing(true) == core.KEY_INSERT && !paste.pastes(true) && cut.editing(true) == core.KEY_DELETE, 'Insert and Delete keep their keys on Apple platforms')
    check(copy.editing(false) == core.KEY_COPY && paste.pastes(false) && cut.editing(false) == core.KEY_CUT, 'Insert and Delete copy, paste and cut elsewhere')
}

// Input::push_shortcut: the Space key types its space after the key (input.rs push_shortcut).
fn test_space_shortcut_types_its_space() {
    var input = core.input_frame_new()
    input.push_shortcut(core.shortcut_new(core.keycode_named(core.KEY_SPACE)), true)
    check(input.text == ' ' && keys_are(input, core.KEY_SPACE, -1) && input.key_text.len() == 1 && input.key_text[0].at == 0, 'Space pushes its key, then its text')
    input.finish_frame()
    check(input.text.len() == 0 && input.keys.len() == 0 && input.key_text.len() == 0 && !input.has_held(), 'finish_frame clears what nothing held')
}

// Input::finish_frame restores what a frame held for a later pass, for the next frame.
fn test_held_input_carries_into_the_next_frame() {
    var input = core.input_frame_new()
    input.push_key(core.KEY_BACKSPACE)
    input.push_text('q')
    input.hold_later()
    check(input.has_held() && input.held_text == 'q' && input.held_keys.len() == 0, 'the text after the key is held')
    input.finish_frame()
    check(!input.has_held() && input.text == 'q' && input.keys.len() == 0, 'finish_frame hands the held text to the next frame')
}

fn main() {
    test_long_text_is_added()
    test_text_after_a_key_waits_for_a_later_pass()
    test_keys_after_tab_wait_and_keep_their_place()
    test_a_typed_space_stays_with_its_text()
    test_text_after_a_space_still_follows_the_key_before_it()
    test_insert_and_delete_copy_paste_and_cut_outside_apple_platforms()
    test_space_shortcut_types_its_space()
    test_held_input_carries_into_the_next_frame()
    var f = core.input_frame_new()
    check(!f.has_pointer && f.keys.len() == 0 && !f.has_pinch, 'input frame defaults')
    f.pinch_by(2.0, 5.0, 6.0)
    check(f.has_pinch && f.pinch.factor == 2.0, 'input frame pinch_by')
    f.push_shortcut(core.shortcut_command(core.keycode_char(122), true), true)
    check(f.shortcuts.len() == 1 && f.keys.len() == 1 && f.keys[0] == core.KEY_UNDO, 'push_shortcut cmd-z records Undo')
    f.push_shortcut(core.shortcut_new(core.keycode_named(core.KEY_TAB)), true)
    check(f.keys.len() == 2 && f.keys[1] == core.KEY_TAB, 'push_shortcut tab editing key')
    f.pressed = true; f.scroll = 10.0; f.scroll_x = 3.0; f.touch_scroll = true; f.wheel_control = true
    f.end_frame()
    check(!f.pressed && f.scroll == 0.0 && f.scroll_x == 0.0 && !f.touch_scroll && !f.has_pinch && f.keys.len() == 0 && f.shortcuts.len() == 0, 'end_frame clears events')
    f.down = true; f.pointer_x = 4.0; f.down = true
    f.end_frame()
    check(f.down && f.pointer_x == 4.0, 'end_frame keeps held pointer state')
    check(f.text.len() == 0 && f.preedit.len() == 0, 'input frame empty text/preedit')
    f.push_text('ab'); f.push_text('cd')
    check(f.text == 'abcd', 'push_text appends bytes')
    var composed = string.alloc(&ac.heap, 'ni'.ref(), 2)
    f.set_preedit(composed)
    check(f.preedit == 'ni' && f.preedit.ref() != composed.ref(), 'set_preedit copies the text')
    check(!f.has_preedit_cursor, 'preedit default no cursor')
    composed.deinit()
    f.set_preedit('nihao')
    check(f.preedit == 'nihao', 'set_preedit replaces the text')
    f.has_preedit_cursor = true; f.preedit_start = 0; f.preedit_end = 2
    check(f.preedit_end == 2, 'preedit cursor presence/range')
    f.clear_text(); check(f.text.len() == 0, 'clear_text empties')
    println('core_input_frame tests:', g_pass, 'passed,', g_fail, 'failed')
}
