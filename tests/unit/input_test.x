import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// crates/cpui/src/input/tests.rs: the unit tests of input.rs, run against its port (Input ->
// input_frame_t in core/input_frame.x, Shortcut -> shortcut_t in core/input.x).

fn keys_are(vec<int> keys, vec<int> want):bool {
    if keys.len() != want.len() { return false }
    var i = 0
    for i < keys.len() {
        if keys[i] != want[i] { return false }
        i += 1
    }
    return true
}

fn none():vec<int> {
    return vec<int>.alloc(&ac.heap, 0, 0)
}

fn one(int a):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    out.push(a)
    return out
}

fn two(int a, int b):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    out.push(a)
    out.push(b)
    return out
}

fn text_after_a_key_waits_for_a_later_pass() {
    var input = core.input_frame_new()
    input.push_text('x')
    input.push_key(core.KEY_BACKSPACE)
    input.push_text('y')
    input.hold_later()
    tk.check(input.text == 'x' && keys_are(input.keys, one(core.KEY_BACKSPACE)), 'x and Backspace this pass')
    input.end_frame()
    input.release_held()
    tk.check(input.text == 'y' && keys_are(input.keys, none()), 'y in the later pass')
}

fn keys_after_tab_wait_and_keep_their_place() {
    var input = core.input_frame_new()
    input.keys.push(core.KEY_LEFT)
    input.push_key(core.KEY_TAB)
    input.push_key(core.KEY_BACKSPACE)
    input.push_text('z')
    input.hold_later()
    tk.check(keys_are(input.keys, two(core.KEY_LEFT, core.KEY_TAB)), 'Left and Tab this pass')
    input.end_frame()
    input.release_held()
    // Backspace still comes before `z`, so `z` waits once more.
    input.hold_later()
    tk.check(input.text == '' && keys_are(input.keys, one(core.KEY_BACKSPACE)), 'Backspace alone the next pass')
    input.end_frame()
    input.release_held()
    tk.check(input.text == 'z', 'z the pass after')
}

fn a_typed_space_stays_with_its_text() {
    var input = core.input_frame_new()
    input.push_text('a')
    input.push_key(core.KEY_SPACE)
    input.push_text(' b')
    input.hold_later()
    tk.check(input.text == 'a b', 'the text stays whole')
    tk.check(keys_are(input.keys, one(core.KEY_SPACE)), 'Space stays')
}

fn text_after_a_space_still_follows_the_key_before_it() {
    var input = core.input_frame_new()
    input.push_key(core.KEY_BACKSPACE)
    input.push_key(core.KEY_SPACE)
    input.push_text(' x')
    input.hold_later()
    tk.check(input.text == '' && keys_are(input.keys, one(core.KEY_BACKSPACE)), 'the text after Space waits for Backspace')
}

fn with(int key, bool ctrl, bool shift):core.shortcut_t {
    var s = core.shortcut_new(core.keycode_named(key))
    s.mods.ctrl = ctrl
    s.mods.shift = shift
    return s
}

// Rust asks apple() for the platform it runs on; the port takes the convention as an argument,
// so both are checked, the platform's own first.
fn shortcuts_case(bool apple) {
    var copy = with(core.KEY_INSERT, true, false)
    var paste = with(core.KEY_INSERT, false, true)
    var cut = with(core.KEY_DELETE, false, true)
    if apple {
        tk.check(copy.editing(apple) == core.KEY_INSERT && !paste.pastes(apple) && cut.editing(apple) == core.KEY_DELETE, 'Apple: Insert and Delete stay keys')
    } else {
        tk.check(copy.editing(apple) == core.KEY_COPY && paste.pastes(apple) && cut.editing(apple) == core.KEY_CUT, 'elsewhere: copy, paste and cut')
    }
}

fn insert_and_delete_copy_paste_and_cut_outside_apple_platforms() {
    shortcuts_case(tk.is_apple())
    shortcuts_case(!tk.is_apple())
}

fn main() {
    text_after_a_key_waits_for_a_later_pass()
    keys_after_tab_wait_and_keep_their_place()
    a_typed_space_stays_with_its_text()
    text_after_a_space_still_follows_the_key_before_it()
    insert_and_delete_copy_paste_and_cut_outside_apple_platforms()
    tk.report('u_input_test')
}
