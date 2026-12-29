import allocator as ac
import cpui.src.core
import cpui.src.testkit as tk

// text.replace_range(start..end, put).
fn splice(ptr<string> text, int start, int end, string put) {
    core.edit_string_splice(text, start, end, put.ref(), put.len())
}

// crates/cpui/src/edit/tests.rs: the unit tests of edit.rs, run against its port in core/edit.x
// (Cursor -> cursor_t, backward/forward/next_word/prev_word/word_at -> edit_*, History ->
// edit_history_t).

fn range_is(int start, int end, (int, int) got):bool {
    return got[0] == start && got[1] == end
}

fn backspace_and_delete_take_whole_graphemes_or_the_selection() {
    var text = 'a👍🏽b'
    // emoji = 1..text.len() - 1
    var emoji_start = 1
    var emoji_end = text.len() - 1
    tk.check(range_is(emoji_start, emoji_end, core.edit_backward(text, core.cursor_at(emoji_end))), 'backward takes the whole emoji')
    tk.check(range_is(emoji_start, emoji_end, core.edit_forward(text, core.cursor_at(emoji_start))), 'forward takes the whole emoji')
    tk.check(range_is(text.len(), text.len(), core.edit_forward(text, core.cursor_at(text.len()))), 'forward at the end takes nothing')
    tk.check(range_is(1, 5, core.edit_backward(text, core.cursor_span(5, 1))), 'backward takes the selection')
}

type undone_t = struct {
    string text
    core.cursor_t cursor
}

fn at(int ms):f64 {
    return (ms as f64) / 1000.0
}

fn replace(ptr<core.edit_history_t> history, ptr<string> text, ptr<core.cursor_t> cursor, int start, int end, string insert, int join, int ms) {
    history.replace(text, cursor, start, end, insert.ref(), insert.len(), join, at(ms))
}

fn copy(string s):string {
    return string.alloc(&ac.heap, s.ref(), s.len())
}

// Typing and deleting join one step while the caret stays where the last edit left it and
// within a second; a step of its own never joins, and an edit after undo drops the redo.
fn undo_steps() {
    var history = core.edit_history_new()
    var text = ''
    var cursor = core.cursor_at(0)
    replace(&history, &text, &cursor, 0, 0, 'a', core.EDIT_JOIN_TYPING, 0)
    replace(&history, &text, &cursor, 1, 1, 'b', core.EDIT_JOIN_TYPING, 100)
    replace(&history, &text, &cursor, 2, 2, 'c', core.EDIT_JOIN_TYPING, 200)
    replace(&history, &text, &cursor, 1, 3, '', core.EDIT_JOIN_DELETING, 300)
    replace(&history, &text, &cursor, 0, 1, '', core.EDIT_JOIN_DELETING, 400)
    // A second later, typing starts a step of its own, as does a paste right after it.
    replace(&history, &text, &cursor, 0, 0, 'x', core.EDIT_JOIN_TYPING, 1500)
    replace(&history, &text, &cursor, 1, 1, 'yz', core.EDIT_JOIN_NEVER, 1510)
    tk.check(text == 'xyz', 'the edits give xyz')
    var undone = vec<undone_t>.alloc(&ac.heap, undone_t{}, 0)
    for history.undo(&text, &cursor) {
        undone.push(undone_t{text: copy(text), cursor: cursor})
    }
    tk.check(undone.len() == 4, 'four steps undone')
    if undone.len() == 4 {
        tk.check(undone[0].text == 'x' && undone[0].cursor.same(core.cursor_at(1)), 'undo 1: x at 1')
        tk.check(undone[1].text == '' && undone[1].cursor.same(core.cursor_at(0)), 'undo 2: empty at 0')
        tk.check(undone[2].text == 'abc' && undone[2].cursor.same(core.cursor_at(3)), 'undo 3: abc at 3')
        tk.check(undone[3].text == '' && undone[3].cursor.same(core.cursor_at(0)), 'undo 4: empty at 0')
    }
    var r1 = history.redo(&text, &cursor)
    var r2 = false
    if r1 { r2 = history.redo(&text, &cursor) }
    tk.check(r1 && r2, 'two redos')
    tk.check(text == '' && cursor.same(core.cursor_at(0)), 'redone to empty at 0')
    replace(&history, &text, &cursor, 0, 0, 'q', core.EDIT_JOIN_TYPING, 2000)
    tk.check(!history.redo(&text, &cursor), 'an edit after undo drops the redo')
    // Text replaced from outside the history cannot be undone into.
    text = copy('replaced')
    tk.check(!history.undo(&text, &cursor), 'replaced text cannot be undone')
    tk.check(text == 'replaced', 'replaced text stays')
}

// Edits all over a long text are undone and done again one by one, and a byte changed from outside is noticed
// wherever it is.
fn undo_in_a_long_text() {
    var text = string.alloc(&ac.heap, ''.ref(), 0)
    var i = 0
    for i < 3000 {
        splice(&text, text.len(), text.len(), 'line of text ')
        i += 1
    }
    var history = core.edit_history_new()
    var cursor = core.cursor_at(0)
    var seen = vec<string>.alloc(&ac.heap, '', 0)
    var seed = 77 as u64
    i = 0
    for i < 60 {
        seed = seed * (6364136223846793005 as u64) + (1442695040888963407 as u64)
        // Most of them near the one before, some farther off, some long.
        var start = cursor.caret + ((seed >> 40) % 500) as int - 250
        if i % 7 == 0 { start = ((seed >> 33) % (text.len() as u64)) as int }
        if start < 0 { start = 0 }
        if start > text.len() { start = text.len() }
        var end = start
        if i % 3 == 1 { end = start + ((seed >> 50) % 40) as int }
        if i % 13 == 5 { end = start + 6000 }
        if end > text.len() { end = text.len() }
        seen.push(copy(text))
        replace(&history, &text, &cursor, start, end, 'typed', core.EDIT_JOIN_NEVER, i * 10)
        i += 1
    }
    seen.push(copy(text))
    var same = true
    i = 59
    for i >= 0 {
        if !history.undo(&text, &cursor) || text != seen[i] { same = false }
        i -= 1
    }
    tk.check(same && !history.undo(&text, &cursor), 'a long text: every edit undone')
    i = 1
    for i <= 60 {
        if !history.redo(&text, &cursor) || text != seen[i] { same = false }
        i += 1
    }
    tk.check(same, 'a long text: every edit done again')
    [int; 5] places = [0, text.len() - 1, cursor.caret, text.len() / 3, text.len() / 2]
    i = 0
    for i < 5 {
        var fresh = core.edit_history_new()
        var middle = text.len() / 2
        replace(&fresh, &text, &cursor, middle, middle, 'a', core.EDIT_JOIN_TYPING, 0)
        replace(&fresh, &text, &cursor, middle + 1, middle + 1, 'b', core.EDIT_JOIN_TYPING, 10)
        var other = copy(text)
        splice(&other, places[i], places[i] + 1, '#')
        tk.check(!fresh.undo(&other, &cursor), 'a long text: a byte changed from outside is noticed')
        i += 1
    }
}

fn moving_with_extend_keeps_the_anchor() {
    var cursor = core.cursor_at(2)
    cursor.move_to(5, true)
    tk.check(range_is(2, 5, cursor.selection()), 'extend to 5 selects 2..5')
    cursor.move_to(1, true)
    tk.check(range_is(1, 2, cursor.selection()), 'extend to 1 selects 1..2')
    cursor.move_to(4, false)
    tk.check(!cursor.has_selection(), 'moving without extend drops the selection')
}

fn words_skip_spaces_and_punctuation() {
    var text = 'hello, big world'
    tk.check(core.edit_next_word(text, 0) == 5, 'next_word from 0')
    tk.check(core.edit_next_word(text, 5) == 10, 'next_word from 5')
    tk.check(core.edit_prev_word(text, text.len()) == 11, 'prev_word from the end')
    tk.check(core.edit_prev_word(text, 11) == 7, 'prev_word from 11')
    tk.check(range_is(7, 10, core.edit_word_at(text, 8)), 'word_at 8')
    tk.check(range_is(11, 16, core.edit_word_at(text, text.len())), 'word_at the end')
}

fn clamp_snaps_to_char_boundaries() {
    var cursor = core.cursor_span(99, 2)
    tk.check(cursor.clamp('中文').same(core.cursor_span(6, 0)), 'clamp snaps to char boundaries')
}

fn main() {
    backspace_and_delete_take_whole_graphemes_or_the_selection()
    undo_steps()
    undo_in_a_long_text()
    moving_with_extend_keeps_the_anchor()
    words_skip_spaces_and_punctuation()
    clamp_snaps_to_char_boundaries()
    tk.report('u_edit_test')
}
