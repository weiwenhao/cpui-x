import cpui.core as core
import cpui.render as render
import allocator as ac

// Ports of cpui's tests/integration caret.rs, ime.rs (the text input parts) and password.rs, and of
// the text input parts of focus.rs. Whether the caret shows is read from the input's
// Content::Input, which is what paint draws it from.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 0.0
// How long the caret shows, and then hides, while the input keeps focus.
f64 BLINK = 0.53

// The window: frames draw offscreen through the platform's fonts, as cpui-test's Harness does,
// so that the text is measured and clicks land on characters.
core.offscreen_t g_screen = core.offscreen_t{}
bool g_has_screen = false
f32 g_screen_w = 0.0
f32 g_screen_h = 0.0

fn frame(ptr<core.app_runner_t> r):core.frame_output_t {
    g_now += 0.016
    return g_screen.frame(r, g_now)
}

// Harness::with: a runner in a `w` × `h` window, started and through its first frame. Rust's
// first frame always lays out twice (Context::built_size changes); here that is two frames.
fn new_runner(core.app_runner_app_t app, f32 w, f32 h):core.app_runner_t {
    if !g_has_screen || g_screen_w != w || g_screen_h != h {
        if g_has_screen { g_screen.target.pixels.deinit() }
        g_screen = core.offscreen_new(w, h, 1.0 as f32)
        g_has_screen = true
        g_screen_w = w
        g_screen_h = h
    } else {
        g_screen.invalidate()
    }
    var r = core.app_runner_new(app, w, h)
    r.start()
    frame(&r)
    return r
}


fn advance(ptr<core.app_runner_t> r, f64 seconds):core.frame_output_t {
    g_now += seconds
    return g_screen.frame(r, g_now)
}

fn click_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.push_pointer_move(x, y)
    r.push_pointer_down(x, y)
    frame(r)
    r.push_pointer_up(x, y)
    frame(r)
}

fn key(ptr<core.app_runner_t> r, int k):core.frame_output_t {
    r.ui.ctx.input.keys.push(k)
    return frame(r)
}

fn type_text(ptr<core.app_runner_t> r, string text):core.frame_output_t {
    r.ui.ctx.input.push_text(text)
    return frame(r)
}

fn compose(ptr<core.app_runner_t> r, string preedit):core.frame_output_t {
    r.ui.ctx.input.preedit = preedit
    return frame(r)
}

// The Content::Input of the `nth` input drawn.
fn input_content(ptr<core.app_runner_t> r, int nth):(bool, core.ui_text_input_content_t) {
    var seen = 0
    var i = 0
    for i < r.ui.elements.len() {
        if r.ui.elements[i].kind == core.UI_CORE_CONTENT_INPUT {
            if seen == nth { return (true, *r.ui.input_of(&r.ui.elements[i])) }
            seen += 1
        }
        i += 1
    }
    return (false, core.ui_text_input_content_t{})
}

fn caret_shown(ptr<core.app_runner_t> r):bool {
    var c = input_content(r, 0)
    return c[0] && c[1].caret
}

// The text the `nth` input shows.
fn shown_text(ptr<core.app_runner_t> r, int nth):string {
    var c = input_content(r, nth)
    if !c[0] { return '' }
    return r.ui.text_slice(c[1].text)
}

// ---------------------------------------------------------------------------
// caret.rs
// ---------------------------------------------------------------------------

pub type caret_form_t:core.app_t = struct {
    string value
    render.rect_t input
    bool has_selection
    core.text_selection_t selection
}

pub fn caret_form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0 as f32).w_px(320.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var input = ui.text_input(&self.value).response()
        self.input = input.rect()
        var sel = ui.text_selection(input)
        self.has_selection = sel[0]
        self.selection = sel[1]
    })
}

// Focused and at rest, with the caret showing from this moment.
fn focused(ptr<caret_form_t> f):core.app_runner_t {
    var r = new_runner(core.app_runner_app_for(f), 800.0 as f32, 600.0 as f32)
    frame(&r)
    click_at(&r, f.input.x + f.input.w / 2.0, f.input.y + f.input.h / 2.0)
    check(caret_shown(&r), 'a pressed input shows its caret at once')
    return r
}

fn test_the_caret_shows_and_hides_in_turn_while_focus_stays() {
    var f = caret_form_t{value: 'ab'}
    var r = focused(&f)
    advance(&r, BLINK - 0.1)
    check(caret_shown(&r), 'still in its shown half')
    var out = advance(&r, 0.2)
    check(!caret_shown(&r), 'hidden in its hidden half')
    // The input asks for no other frame meanwhile: the next one is the change.
    check(!out.repaint, 'the caret alone does not ask for every frame')
    check(out.has_wake, 'the caret asks to be woken for its next half')
    advance(&r, BLINK - 0.1)
    check(caret_shown(&r), 'shown again after the hidden half')
}

fn test_typing_and_moving_the_caret_show_it_at_once() {
    var f = caret_form_t{value: 'ab'}
    var r = focused(&f)
    advance(&r, BLINK + 0.1)
    check(!caret_shown(&r), 'hidden after its shown half')
    type_text(&r, 'c')
    check(caret_shown(&r), 'typing shows it and restarts the half')
    advance(&r, BLINK - 0.1)
    check(caret_shown(&r), 'typing restarted the shown half')
    advance(&r, 0.2)
    check(!caret_shown(&r), 'hidden again')
    key(&r, core.KEY_LEFT)
    check(caret_shown(&r), 'moving the caret shows it and restarts')
    advance(&r, BLINK - 0.1)
    check(caret_shown(&r), 'moving restarted the shown half')
}

fn test_an_input_method_shows_the_caret_through_a_composition_and_after_it() {
    var f = caret_form_t{value: 'ab'}
    var r = focused(&f)
    advance(&r, BLINK + 0.1)
    check(!caret_shown(&r), 'hidden before composing')
    compose(&r, 'ni')
    check(caret_shown(&r), 'a composition shows the caret at once')
    advance(&r, BLINK * 3.0)
    check(caret_shown(&r), 'it keeps showing while composing')
    // Dropped without committing, the composition shows the caret from then on.
    r.ui.ctx.input.preedit = ''
    frame(&r)
    check(caret_shown(&r), 'the caret shows at once as it ends')
    advance(&r, BLINK - 0.1)
    check(caret_shown(&r), 'shown half after the composition')
    advance(&r, 0.2)
    check(!caret_shown(&r), 'and the blink goes on afterwards')
}

fn test_a_window_that_loses_focus_shows_no_caret() {
    var f = caret_form_t{value: 'ab'}
    var r = focused(&f)
    r.ui.ctx.set_window_focused(false)
    frame(&r)
    check(!caret_shown(&r), 'a window in the back shows no caret')
    advance(&r, BLINK * 2.0)
    check(!caret_shown(&r), 'nor does it blink on')
    r.ui.ctx.set_window_focused(true)
    frame(&r)
    check(caret_shown(&r), 'focus back, the caret shows at once')
}

fn test_a_window_that_loses_focus_keeps_no_press_or_drag() {
    var f = caret_form_t{value: 'abcdefghij'}
    var r = focused(&f)
    var rect = f.input
    var y = rect.y + rect.h / 2.0
    // A drag in the input selects text, as it should while the button is held.
    r.push_pointer_move(rect.x + 8.0, y)
    r.push_pointer_down(rect.x + 8.0, y)
    frame(&r)
    r.push_pointer_move(rect.x + 70.0, y)
    frame(&r)
    check(f.has_selection && f.selection.anchor != f.selection.caret, 'the drag selects')
    r.push_pointer_up(rect.x + 70.0, y)
    frame(&r)
    // Pressed again, the window leaves before the release reaches it.
    r.push_pointer_move(rect.x + 8.0, y)
    r.push_pointer_down(rect.x + 8.0, y)
    frame(&r)
    r.push_pointer_move(rect.x + 30.0, y)
    frame(&r)
    r.ui.ctx.set_window_focused(false)
    frame(&r)
    check(!r.ui.ctx.input.down && !r.ui.ctx.input.pressed && !r.ui.ctx.input.released, 'the press it never saw the end of is gone')
    // Back in front, a move without the button held neither drags nor selects.
    r.ui.ctx.set_window_focused(true)
    frame(&r)
    var anchor = f.selection.anchor
    var caret = f.selection.caret
    r.push_pointer_move(rect.x + 90.0, y)
    frame(&r)
    check(f.selection.anchor == anchor && f.selection.caret == caret, 'no drag goes on after the window returns')
}

// ---------------------------------------------------------------------------
// ime.rs: the text input parts
// ---------------------------------------------------------------------------

pub type compose_t:core.app_t = struct {
    string value
    render.rect_t input
}

pub fn compose_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0 as f32).w_px(320.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        self.input = ui.text_input(&self.value).response().rect()
    })
}

fn compose_runner(ptr<compose_t> c):core.app_runner_t {
    var r = new_runner(core.app_runner_app_for(c), 800.0 as f32, 600.0 as f32)
    frame(&r)
    click_at(&r, c.input.x + c.input.w / 2.0, c.input.y + c.input.h / 2.0)
    return r
}

fn test_moving_focus_away_turns_the_input_method_off() {
    var c = compose_t{value: ''}
    var r = compose_runner(&c)
    check(frame(&r).ime, 'a focused input turns the input method on')
    click_at(&r, 390.0, 290.0)
    var out = frame(&r)
    check(!out.ime && !out.has_ime_area, 'focus elsewhere turns it off')
    type_text(&r, 'a')
    check(c.value == '', 'and the input takes no more text')
}

fn test_clicking_same_input_while_composing_clears_preedit() {
    var c = compose_t{value: ''}
    var r = compose_runner(&c)
    var out = compose(&r, 'ni')
    check(out.has_ime_area, 'IME active')
    click_at(&r, c.input.x + c.input.w / 2.0, c.input.y + c.input.h / 2.0)
    frame(&r)
    check(r.ui.ctx.input.preedit == '', 'preedit is empty after clicking inside the composing input')
}

fn test_undo_does_not_run_while_preedit_is_active() {
    var c = compose_t{value: ''}
    var r = compose_runner(&c)
    type_text(&r, 'hello')
    check(c.value == 'hello', 'typed before composing')
    compose(&r, 'ni')
    key(&r, core.KEY_UNDO)
    check(c.value == 'hello', 'Undo is suppressed while preedit is active')
}

fn test_a_composition_shows_in_the_input() {
    var c = compose_t{value: 'ab'}
    var r = compose_runner(&c)
    compose(&r, '你好')
    var content = input_content(&r, 0)
    var shown = shown_text(&r, 0)
    check(content[0] && shown == 'ab你好' && content[1].preedit.start == 2 && content[1].preedit.end == 8, 'the composition is laid out with the text')
    check(c.value == 'ab', 'a composition does not change the value')
    shown.deinit()
}

// ---------------------------------------------------------------------------
// password.rs
// ---------------------------------------------------------------------------

pub type page_t:core.app_t = struct {
    string secret
    string notes
    render.rect_t secret_rect
    render.rect_t notes_rect
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0 as f32).gap(12.0 as f32).w_px(300.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        self.secret_rect = ui.text_input(&self.secret).password().revealable().response().rect()
        self.notes_rect = ui.textarea(&self.notes).response().rect()
    })
}

// Harness::only: the one node of `role`, or -1.
fn only(core.access_tree_t tree, int role):int {
    var found = -1
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role {
            if found >= 0 { return -1 }
            found = i
        }
        i += 1
    }
    return found
}

// Harness::get: the node of `role` named `label`, or -1.
fn named(core.access_tree_t tree, int role, string label):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && tree.nodes[i].has_label && tree.nodes[i].label == label { return i }
        i += 1
    }
    return -1
}

// The password input's value as assistive technology reads it.
fn password_value(ptr<core.app_runner_t> r):string {
    var tree = r.ui.accessibility()
    var at = only(tree, core.ACCESS_ROLE_PASSWORD_INPUT)
    if at < 0 { return '' }
    return tree.nodes[at].value
}

// Harness::click(role, label): a click at the middle of the named node.
fn click_named(ptr<core.app_runner_t> r, int role, string label):bool {
    var tree = r.ui.accessibility()
    var at = named(tree, role, label)
    if at < 0 { return false }
    var b = tree.nodes[at].bounds
    click_at(r, b.x + b.w / 2.0, b.y + b.h / 2.0)
    return true
}

fn test_the_button_shows_the_password_and_hides_it_again() {
    var p = page_t{secret: 'hunter2', notes: ''}
    var r = new_runner(core.app_runner_app_for(&p), 340.0 as f32, 300.0 as f32)
    // Hidden at first: assistive technology is not given the text either.
    check(password_value(&r) != 'hunter2', 'hidden at first')
    var tree = r.ui.accessibility()
    var show = named(tree, core.ACCESS_ROLE_BUTTON, r.ui.locale.show_password)
    check(show >= 0 && tree.nodes[show].has_toggled && !tree.nodes[show].toggled, 'the show button is off')
    check(click_named(&r, core.ACCESS_ROLE_BUTTON, r.ui.locale.show_password), 'clicks the show button')
    frame(&r)
    check(password_value(&r) == 'hunter2', 'the button shows the password')
    check(click_named(&r, core.ACCESS_ROLE_BUTTON, r.ui.locale.hide_password), 'clicks the hide button')
    frame(&r)
    check(password_value(&r) != 'hunter2', 'and hides it again')
    check(p.secret == 'hunter2', 'showing it never changes it')
}

fn test_a_text_area_has_three_rows() {
    var p = page_t{secret: 'hunter2', notes: ''}
    var r = new_runner(core.app_runner_app_for(&p), 340.0 as f32, 300.0 as f32)
    var tree = r.ui.accessibility()
    var secret = only(tree, core.ACCESS_ROLE_PASSWORD_INPUT)
    var notes = only(tree, core.ACCESS_ROLE_MULTILINE_TEXT_INPUT)
    check(secret >= 0 && notes >= 0 && tree.nodes[notes].bounds.h > 2.0 * tree.nodes[secret].bounds.h, 'a text area has three rows')
}

// ---------------------------------------------------------------------------
// focus.rs: the text input parts
// ---------------------------------------------------------------------------

pub type focus_form_t:core.app_t = struct {
    string name
    int clicks
}

pub fn focus_form_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0 as f32).gap(10.0 as f32).w_px(300.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.name).placeholder('名字').show()
        if ui.button('提交').response().clicked { self.clicks += 1 }
    })
}

fn test_tab_reaches_the_input_first_and_typing_goes_there() {
    var f = focus_form_t{name: ''}
    var r = new_runner(core.app_runner_app_for(&f), 400.0 as f32, 400.0 as f32)
    frame(&r)
    key(&r, core.KEY_TAB)
    frame(&r)
    type_text(&r, '李')
    check(f.name == '李', 'the first Tab reaches the input and typing goes there')
    key(&r, core.KEY_TAB)
    frame(&r)
    key(&r, core.KEY_SPACE)
    frame(&r)
    check(f.clicks == 1 && f.name == '李', 'the second Tab reaches the button')
}

fn main() {
    test_the_caret_shows_and_hides_in_turn_while_focus_stays()
    test_typing_and_moving_the_caret_show_it_at_once()
    test_an_input_method_shows_the_caret_through_a_composition_and_after_it()
    test_a_window_that_loses_focus_shows_no_caret()
    test_a_window_that_loses_focus_keeps_no_press_or_drag()
    test_moving_focus_away_turns_the_input_method_off()
    test_clicking_same_input_while_composing_clears_preedit()
    test_undo_does_not_run_while_preedit_is_active()
    test_a_composition_shows_in_the_input()
    test_the_button_shows_the_password_and_hides_it_again()
    test_a_text_area_has_three_rows()
    test_tab_reaches_the_input_first_and_typing_goes_there()
    println('ui_text_input tests:', g_pass, 'passed,', g_fail, 'failed')
}
