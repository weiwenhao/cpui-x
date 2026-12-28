import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/bidi.rs: right-to-left text: alignment, hit testing and editing.

const HELLO = 'שלום עולם'
// A zero-width word joiner (U+2060), typed to find the caret.
const JOINER = '⁠'

type page_t:core.app_t = struct {
    string value
    bool wrapped
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text(HELLO).w_fill().selectable().show()
        var input = ui.text_input(&self.value)
        if self.wrapped { input = input.multiline(4).w(core.sizing_fixed(120.0)) }
        input.show()
    })
}

// The app holding a copy of `value`, as Rust's `value.into()`: the input owns its string and
// frees the one it replaces.
fn page_new(string value):page_t {
    return page_t{value: tk.cat(value, '')}
}

fn page(ptr<page_t> app):tk.harness_t {
    return tk.sized(core.app_runner_app_for(app), 400.0, 200.0)
}

// ---- PageExt ----

fn focus_input(ptr<tk.harness_t> h, ptr<page_t> app) {
    var role = core.ACCESS_ROLE_TEXT_INPUT
    if app.wrapped { role = core.ACCESS_ROLE_MULTILINE_TEXT_INPUT }
    var at = h.only(role).center()
    h.click_at(at[0], at[1])
}

// Copies the selection and returns the clipboard text.
fn copied(ptr<tk.harness_t> h):(bool, string) {
    var out = h.key(core.KEY_COPY)
    return (out.has_clipboard, out.clipboard)
}

// The byte offset of `needle` in `hay`, or -1.
fn find(string hay, string needle):int {
    var i = 0
    for i + needle.len() <= hay.len() {
        var j = 0
        for j < needle.len() && hay[i + j] == needle[j] {
            j += 1
        }
        if j == needle.len() { return i }
        i += 1
    }
    return -1
}

fn starts_with(string s, string prefix):bool {
    if prefix.len() > s.len() { return false }
    var i = 0
    for i < prefix.len() {
        if s[i] != prefix[i] { return false }
        i += 1
    }
    return true
}

// text.chars().count()
fn chars(string s):int {
    var n = 0
    var i = 0
    for i < s.len() {
        if (s[i] & 0xc0) != 0x80 { n += 1 }
        i += 1
    }
    return n
}

// `s` `n` times.
fn repeat(string s, int n):string {
    var out = ''
    var i = 0
    for i < n {
        out = tk.cat(out, s)
        i += 1
    }
    return out
}

// The caret's byte offset: a zero-width word joiner is typed there. Typing changes where the
// caret is drawn, so a walk starts over before each reading.
fn caret(ptr<tk.harness_t> h, ptr<page_t> app):int {
    h.type_text(JOINER)
    var at = find(app.value, JOINER)
    tk.check(at >= 0, 'caret: typed at the caret')
    return at
}

// Where the caret is drawn: the input method's caret area, read without editing.
fn drawn(ptr<tk.harness_t> h):(f32, f32) {
    var out = h.frame()
    tk.check(out.has_ime_area, 'drawn: a focused input reports its caret')
    return (out.ime_area.x, out.ime_area.y)
}

// A stop of a walk: the caret's offset and where it is drawn.
type stop_t = struct {
    int offset
    f32 x
    f32 y
}

fn stop_t.same(self, stop_t o):bool {
    return self.offset == o.offset && self.x == o.x && self.y == o.y
}

fn keys(int a, int b):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    out.push(a)
    out.push(b)
    return out
}

fn walk_start(string text, bool wrapped, vec<int> setup, int key, int presses):stop_t {
    var app = page_new(text)
    var h = page(&app)
    app.wrapped = wrapped
    h.frame()
    focus_input(&h, &app)
    var i = 0
    for i < setup.len() {
        h.key(setup[i])
        i += 1
    }
    i = 0
    for i < presses {
        h.key(key)
        i += 1
    }
    var at = drawn(&h)
    var offset = caret(&h, &app)
    return stop_t{offset: offset, x: at[0], y: at[1]}
}

// Presses the `setup` keys in an input holding `text`, then `key` until the caret stops moving.
// Returns each stop's offset and where its caret is drawn.
fn walk(string text, bool wrapped, vec<int> setup, int key):vec<stop_t> {
    var seen = vec<stop_t>.alloc(&ac.heap, stop_t{}, 0)
    seen.push(walk_start(text, wrapped, setup, key, 0))
    var limit = 2 * chars(text) + 4
    var presses = 1
    for presses < limit {
        var stop = walk_start(text, wrapped, setup, key, presses)
        if seen[seen.len() - 1].same(stop) { break }
        seen.push(stop)
        presses += 1
    }
    return seen
}

// How many different places the stops are drawn at.
fn distinct_places(vec<stop_t> seen):int {
    var n = 0
    var i = 0
    for i < seen.len() {
        var j = 0
        var before = false
        for j < i {
            if seen[j].x == seen[i].x && seen[j].y == seen[i].y { before = true }
            j += 1
        }
        if !before { n += 1 }
        i += 1
    }
    return n
}

fn distinct_ints(vec<int> v):int {
    var n = 0
    var i = 0
    for i < v.len() {
        var j = 0
        var before = false
        for j < i {
            if v[j] == v[i] { before = true }
            j += 1
        }
        if !before { n += 1 }
        i += 1
    }
    return n
}

fn offsets(vec<stop_t> seen):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < seen.len() {
        out.push(seen[i].offset)
        i += 1
    }
    return out
}

fn contains(vec<int> v, int x):bool {
    var i = 0
    for i < v.len() {
        if v[i] == x { return true }
        i += 1
    }
    return false
}

// ---- Tests ----

fn a_right_to_left_label_starts_at_the_right() {
    var app = page_new('')
    var h = page(&app)
    // Dragging left from the right edge over the first word selects the logical start.
    h.press_at(338.0, 28.0)
    h.move_to(280.0, 28.0)
    h.release()
    var c = copied(&h)
    var text = ''
    if c[0] { text = c[1] }
    tk.check(text.len() > 0 && starts_with(HELLO, text), tk.cat('a_right_to_left_label_starts_at_the_right: ', text))
}

fn clicking_left_of_hebrew_in_an_input_puts_the_caret_at_its_end() {
    var app = page_new('שלום')
    var h = page(&app)
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).rect()
    // In a right-to-left paragraph the end is on the left.
    h.click_at(input.x + 13.0, input.y + input.h / 2.0)
    h.type_text('א')
    tk.check(app.value == 'שלוםא', tk.cat('clicking_left_of_hebrew_in_an_input_puts_the_caret_at_its_end: ', app.value))
}

fn horizontal_arrows_follow_the_visual_order_of_hebrew_graphemes() {
    var app = page_new('שָלום')
    var h = page(&app)
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).rect()
    h.click_at(input.x + input.w - 12.0, input.y + input.h / 2.0)
    h.key(core.KEY_LEFT)
    h.type_text('א')
    tk.check(app.value == 'שָאלום', tk.cat('horizontal_arrows_follow_the_visual_order_of_hebrew_graphemes: left ', app.value))
    h.key(core.KEY_RIGHT)
    h.type_text('ב')
    tk.check(app.value == 'שָבאלום', tk.cat('horizontal_arrows_follow_the_visual_order_of_hebrew_graphemes: right ', app.value))
}

fn horizontal_arrows_skip_duplicate_visual_positions_in_mixed_text() {
    var app = page_new('abc אבג def')
    var h = page(&app)
    focus_input(&h, &app)
    h.key(core.KEY_HOME)
    var out = h.frame()
    tk.check(out.has_ime_area, 'horizontal_arrows_skip_duplicate_visual_positions_in_mixed_text: a caret area')
    var previous = out.ime_area.x
    var i = 0
    for i < 8 {
        out = h.key(core.KEY_RIGHT)
        tk.check(out.has_ime_area, 'horizontal_arrows_skip_duplicate_visual_positions_in_mixed_text: a caret area')
        var x = out.ime_area.x
        tk.check(x > previous, tk.cat('horizontal_arrows_skip_duplicate_visual_positions_in_mixed_text: the caret stayed or went backwards at step ', tk.itoa(i)))
        previous = x
        i += 1
    }
}

fn a_right_to_left_input_places_its_line_at_the_right() {
    var app = page_new('שלום')
    var h = page(&app)
    focus_input(&h, &app)
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).rect()
    // The line is inset from the left as plain text is, so the caret at the logical start, drawn
    // at the line's far end, sits at the input's right edge rather than after a few glyphs.
    var at = drawn(&h)
    tk.check(at[0] > input.x + input.w * 0.75, tk.cat('a_right_to_left_input_places_its_line_at_the_right: the caret is drawn at ', tk.itoa(at[0] as int)))
}

fn a_left_to_right_line_of_an_input_starts_at_the_left() {
    var app = page_new('hello')
    var h = page(&app)
    focus_input(&h, &app)
    var input = h.only(core.ACCESS_ROLE_TEXT_INPUT).rect()
    h.key(core.KEY_HOME)
    var at = drawn(&h)
    tk.check(at[0] < input.x + input.w * 0.25, tk.cat('a_left_to_right_line_of_an_input_starts_at_the_left: the caret is drawn at ', tk.itoa(at[0] as int)))
}

fn right_can_cross_a_soft_wrap_in_right_to_left_text() {
    var text = repeat('א', 44)
    var app = page_new(text)
    var h = page(&app)
    app.wrapped = true
    h.frame()
    focus_input(&h, &app)
    h.key(core.KEY_SELECT_ALL)
    h.key(core.KEY_LEFT)
    h.type_text('!')
    tk.check(app.value == tk.cat(text, '!'), tk.cat3('right_can_cross_a_soft_wrap_in_right_to_left_text: Left collapses to the RTL end across lines', ' ', app.value))

    var i = 0
    for i < 50 {
        h.key(core.KEY_RIGHT)
        i += 1
    }
    h.type_text('^')
    tk.check(app.value == tk.cat3('^', text, '!'), tk.cat3('right_can_cross_a_soft_wrap_in_right_to_left_text: Right reaches the start', ' ', app.value))
}

fn left_can_cross_a_soft_wrap_in_a_mixed_paragraph() {
    var text = tk.cat('a ', repeat('א', 44))
    var app = page_new(text)
    var h = page(&app)
    app.wrapped = true
    h.frame()
    focus_input(&h, &app)
    h.key(core.KEY_SELECT_ALL)
    h.key(core.KEY_RIGHT)
    h.type_text('!')
    tk.check(app.value == tk.cat(text, '!'), tk.cat3('left_can_cross_a_soft_wrap_in_a_mixed_paragraph: Right collapses to the end', ' ', app.value))

    var i = 0
    for i < 60 {
        h.key(core.KEY_LEFT)
        i += 1
    }
    h.type_text('^')
    tk.check(app.value == tk.cat3('^', text, '!'), tk.cat3('left_can_cross_a_soft_wrap_in_a_mixed_paragraph: Left reaches the start', ' ', app.value))
}

fn shift_and_selection_collapse_follow_the_visual_direction() {
    var app = page_new('שָלום')
    var h = page(&app)
    focus_input(&h, &app)
    h.key(core.KEY_HOME)
    h.hold_shift(true)
    h.key(core.KEY_LEFT)
    h.hold_shift(false)
    var c = copied(&h)
    tk.check(c[0] && c[1] == 'שָ', 'shift_and_selection_collapse_follow_the_visual_direction: Shift+Left selects the first grapheme')

    h.key(core.KEY_LEFT)
    h.type_text('!')
    tk.check(app.value == 'שָ!לום', tk.cat('shift_and_selection_collapse_follow_the_visual_direction: ', app.value))
}

fn word_arrows_move_in_the_same_visual_direction_as_character_arrows() {
    var app = page_new(HELLO)
    var h = page(&app)
    focus_input(&h, &app)
    h.key(core.KEY_HOME)
    h.key(core.KEY_WORD_LEFT)
    h.type_text('!')
    tk.check(app.value == 'שלום! עולם', tk.cat('word_arrows_move_in_the_same_visual_direction_as_character_arrows: word left ', app.value))
    h.key(core.KEY_WORD_RIGHT)
    h.type_text('^')
    tk.check(app.value == '^שלום! עולם', tk.cat('word_arrows_move_in_the_same_visual_direction_as_character_arrows: word right ', app.value))
}

fn typing_after_arabic_keeps_the_text_in_order() {
    var app = page_new('')
    var h = page(&app)
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])
    h.type_text('مرحبا')
    h.type_text(' 123')
    tk.check(app.value == 'مرحبا 123', tk.cat('typing_after_arabic_keeps_the_text_in_order: ', app.value))
    h.key(core.KEY_HOME)
    h.type_text('x')
    tk.check(app.value == 'xمرحبا 123', tk.cat('typing_after_arabic_keeps_the_text_in_order: Home ', app.value))
}

fn arrows_reach_inside_right_to_left_runs_that_start_or_end_a_wrapped_row() {
    // Wraps after the first Hebrew word, and puts the second one alone on a row.
    var text = 'abc אבגדהוזחטי def ghi jkl מנסעפצקרשת mno'
    var run_starts = vec<int>.alloc(&ac.heap, 0, 0)
    var run_ends = vec<int>.alloc(&ac.heap, 0, 0)
    var first = find(text, 'אבגדהוזחטי')
    run_starts.push(first)
    run_ends.push(first + 'אבגדהוזחטי'.len())
    var second = find(text, 'מנסעפצקרשת')
    run_starts.push(second)
    run_ends.push(second + 'מנסעפצקרשת'.len())
    var pass = 0
    for pass < 2 {
        var collapse = core.KEY_LEFT
        var key = core.KEY_RIGHT
        var from = 0
        var to = text.len()
        if pass == 1 {
            collapse = core.KEY_RIGHT
            key = core.KEY_LEFT
            from = text.len()
            to = 0
        }
        var seen = offsets(walk(text, true, keys(core.KEY_SELECT_ALL, collapse), key))
        tk.check(seen[0] == from && seen[seen.len() - 1] == to, tk.cat('arrows_reach_inside_right_to_left_runs_that_start_or_end_a_wrapped_row: ends, pass ', tk.itoa(pass)))
        var run = 0
        for run < 2 {
            // Each char boundary inside the run, after its first character.
            var inside = run_starts[run] + 1
            for inside < run_ends[run] {
                if (text[inside] & 0xc0) != 0x80 {
                    tk.check(contains(seen, inside), tk.cat3('arrows_reach_inside_right_to_left_runs_that_start_or_end_a_wrapped_row: skips ', tk.itoa(inside), tk.cat(' in pass ', tk.itoa(pass))))
                }
                inside += 1
            }
            run += 1
        }
        pass += 1
    }
}

fn arrows_cross_paragraphs_of_both_directions_without_turning_back() {
    var text = 'first line\n\nאבג דהו\nlast'
    var pass = 0
    for pass < 2 {
        var collapse = core.KEY_LEFT
        var key = core.KEY_RIGHT
        var from = 0
        var to = text.len()
        if pass == 1 {
            collapse = core.KEY_RIGHT
            key = core.KEY_LEFT
            from = text.len()
            to = 0
        }
        var seen = walk(text, true, keys(core.KEY_SELECT_ALL, collapse), key)
        var offs = offsets(seen)
        tk.check(offs[0] == from && offs[offs.len() - 1] == to, tk.cat('arrows_cross_paragraphs_of_both_directions_without_turning_back: ends, pass ', tk.itoa(pass)))
        tk.check(distinct_places(seen) == seen.len(), tk.cat('arrows_cross_paragraphs_of_both_directions_without_turning_back: turns back, pass ', tk.itoa(pass)))
        tk.check(distinct_ints(offs) == chars(text) + 1, tk.cat('arrows_cross_paragraphs_of_both_directions_without_turning_back: skips, pass ', tk.itoa(pass)))
        pass += 1
    }
}

fn arrows_stop_at_both_places_where_the_direction_changes() {
    // A right-to-left paragraph ending in Latin: after the space and before `a` are one offset
    // drawn at two places, and after `c`, the paragraph's end, shares one of them.
    var text = 'אבגד abc'
    var leftward = walk(text, false, keys(core.KEY_SELECT_ALL, core.KEY_RIGHT), core.KEY_LEFT)
    var far_left = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < leftward.len() - 1 {
        far_left.push(core.KEY_LEFT)
        i += 1
    }
    var rightward = walk(text, false, far_left, core.KEY_RIGHT)
    var all = vec<int>.alloc(&ac.heap, 0, 0)
    var pass = 0
    for pass < 2 {
        var seen = leftward
        if pass == 1 { seen = rightward }
        // Every edge of the eight characters, each once.
        tk.check(seen.len() == 9 && distinct_places(seen) == 9, tk.cat3('arrows_stop_at_both_places_where_the_direction_changes: stops ', tk.itoa(seen.len()), tk.cat(' places ', tk.itoa(distinct_places(seen)))))
        i = 0
        for i < seen.len() {
            all.push(seen[i].offset)
            i += 1
        }
        pass += 1
    }
    tk.check(distinct_ints(all) == chars(text) + 1, 'arrows_stop_at_both_places_where_the_direction_changes: every offset')
}

fn the_far_side_of_a_direction_change_takes_typing_and_clicks() {
    var text = 'אבגד abc'
    // From the right end, Left crosses the Hebrew, the space and `c`, `b` and `a`.
    var stops = walk(text, false, keys(core.KEY_SELECT_ALL, core.KEY_RIGHT), core.KEY_LEFT)
    var far_left = stops[stops.len() - 1]
    tk.check(far_left.offset == find(text, 'a'), 'the_far_side_of_a_direction_change_takes_typing_and_clicks: the walk ends before a')
    var app = page_new(text)
    var h = page(&app)
    h.frame()
    focus_input(&h, &app)
    h.key(core.KEY_SELECT_ALL)
    h.key(core.KEY_RIGHT)
    var i = 0
    for i < 8 {
        h.key(core.KEY_LEFT)
        i += 1
    }
    var at = drawn(&h)
    tk.check(at[0] == far_left.x && at[1] == far_left.y, 'the_far_side_of_a_direction_change_takes_typing_and_clicks: drawn before `a`')
    h.type_text('x')
    tk.check(app.value == 'אבגד xabc', tk.cat('the_far_side_of_a_direction_change_takes_typing_and_clicks: typed ', app.value))

    // A click there puts the caret there too, not after `c`.
    var app2 = page_new(text)
    var h2 = page(&app2)
    h2.frame()
    h2.click_at(far_left.x + 1.0, far_left.y + 8.0)
    var at2 = drawn(&h2)
    tk.check(at2[0] == far_left.x && at2[1] == far_left.y, 'the_far_side_of_a_direction_change_takes_typing_and_clicks: drawn where clicked')
    h2.type_text('x')
    tk.check(app2.value == 'אבגד xabc', tk.cat('the_far_side_of_a_direction_change_takes_typing_and_clicks: clicked ', app2.value))
}

fn a_collapsed_selection_keeps_its_edge_where_directions_meet() {
    // Selecting from the end leftwards across `c`, `b` and `a` leaves the Hebrew and the space
    // selected, with the caret left of `a`. Left collapses to the selection's left edge, after
    // the space, not to where the caret was drawn outside it.
    var text = 'אבגד abc'
    // Where the space ends, as after `c`: Select All and Left put the caret there.
    var edge = walk(text, false, keys(core.KEY_SELECT_ALL, core.KEY_LEFT), core.KEY_RIGHT)[0]
    var app = page_new(text)
    var h = page(&app)
    h.frame()
    focus_input(&h, &app)
    h.key(core.KEY_SELECT_ALL)
    h.hold_shift(true)
    var i = 0
    for i < 3 {
        h.key(core.KEY_LEFT)
        i += 1
    }
    h.hold_shift(false)
    var at = drawn(&h)
    tk.check(!(at[0] == edge.x && at[1] == edge.y), 'a_collapsed_selection_keeps_its_edge_where_directions_meet: the caret is left of `a`')
    h.key(core.KEY_LEFT)
    at = drawn(&h)
    tk.check(at[0] == edge.x && at[1] == edge.y, 'a_collapsed_selection_keeps_its_edge_where_directions_meet: collapsed to the edge')
    h.type_text('ה')
    tk.check(app.value == 'אבגד הabc', tk.cat('a_collapsed_selection_keeps_its_edge_where_directions_meet: ', app.value))
}

fn main() {
    a_right_to_left_label_starts_at_the_right()
    clicking_left_of_hebrew_in_an_input_puts_the_caret_at_its_end()
    horizontal_arrows_follow_the_visual_order_of_hebrew_graphemes()
    horizontal_arrows_skip_duplicate_visual_positions_in_mixed_text()
    a_right_to_left_input_places_its_line_at_the_right()
    a_left_to_right_line_of_an_input_starts_at_the_left()
    right_can_cross_a_soft_wrap_in_right_to_left_text()
    left_can_cross_a_soft_wrap_in_a_mixed_paragraph()
    shift_and_selection_collapse_follow_the_visual_direction()
    word_arrows_move_in_the_same_visual_direction_as_character_arrows()
    typing_after_arabic_keeps_the_text_in_order()
    arrows_reach_inside_right_to_left_runs_that_start_or_end_a_wrapped_row()
    arrows_cross_paragraphs_of_both_directions_without_turning_back()
    arrows_stop_at_both_places_where_the_direction_changes()
    the_far_side_of_a_direction_change_takes_typing_and_clicks()
    a_collapsed_selection_keeps_its_edge_where_directions_meet()
    tk.report('it_bidi')
}
