// ui/feedback.rs: badges, alerts, spinners, keys and empty states. Ports ui/feedback/tests.rs and
// the feedback cases of cpui's tests/integration/access.rs.
import allocator as ac
import cpui.src.core
import cpui.src.font.{font_system_t}
import cpui.src.render
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0
// The runner frames without a renderer, so text gets no width unless a measure
// model is installed: every test runner measures with the tiny Latin face of
// ui_core_test (missing glyphs advance by the .notdef width).
font_system_t g_fonts = font_system_t{}

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    runner.run_frame(g_now)
}

fn click_at(ptr<core.app_runner_t> runner, f32 x, f32 y) {
    runner.push_pointer_move(x, y)
    runner.push_pointer_down(x, y)
    frame(runner)
    runner.push_pointer_up(x, y)
    frame(runner)
}

fn key(ptr<core.app_runner_t> runner, int k) {
    runner.push_key_down(k)
    frame(runner)
    runner.push_key_up(k)
    frame(runner)
}

fn all(core.access_tree_t tree, int role):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { out.push(i) }
        i += 1
    }
    return out
}

// The node of `role` whose value or description is `text`, or -1.
fn find_text(core.access_tree_t tree, int role, string text):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && ((n.has_value && n.value == text) || (n.has_description && n.description == text)) { return i }
        i += 1
    }
    return -1
}

fn runner_of(anyptr state, core.app_runner_ui_fn_t ui_fn, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui_fn)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    runner.ui.set_measure_system(&g_fonts)
    frame(&runner)
    return runner
}

fn center_of(render.rect_t r):(f32, f32) {
    return (r.x + r.w / 2.0, r.y + r.h / 2.0)
}

// ---------------------------------------------------------------------------
// ui/feedback/tests.rs
// ---------------------------------------------------------------------------

fn tone_test() {
    // tone_text_reads_on_its_tint
    [int; 4] tones = [core.TONE_ACCENT, core.TONE_SUCCESS, core.TONE_WARNING, core.TONE_DANGER]
    var ok = true
    var k = 0
    for k < 2 {
        var theme = core.theme_light(true)
        if k == 1 { theme = core.theme_dark(true) }
        var i = 0
        for i < 4 {
            var colors = core.ui_tone_colors(tones[i], theme)
            var tint = colors[0]
            var behind = theme.background.mix(tint.alpha(1.0), tint.a)
            if core.theme_contrast(colors[1], behind) < 4.5 { ok = false }
            i += 1
        }
        k += 1
    }
    check(ok, 'tone text reads on its tint')
}

// ---------------------------------------------------------------------------
// access.rs: keys_and_alerts_are_read_once
// ---------------------------------------------------------------------------

fn read_once_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    ui.kbd('⌘K').show()
    ui.text('').show()
    ui.alert('已保存').title('完成').show()
}

fn read_once_test() {
    int none = 0
    var runner = runner_of(&none as anyptr, read_once_ui as core.app_runner_ui_fn_t, 300.0, 200.0)
    var tree = runner.ui.accessibility()
    var listed = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role != core.ACCESS_ROLE_WINDOW { listed.push(i) }
        i += 1
    }
    check(listed.len() == 2, 'keys and alerts are read once')
    if listed.len() == 2 {
        var kbd = tree.nodes[listed[0]]
        var alert = tree.nodes[listed[1]]
        check(kbd.role == core.ACCESS_ROLE_LABEL && !kbd.has_label && kbd.value == '⌘K', 'a key is a label holding its text')
        check(alert.role == core.ACCESS_ROLE_ALERT && alert.label == '完成' && alert.value == '已保存', 'an alert is named by its title')
    }
}

// ---------------------------------------------------------------------------
// access.rs: a_closable_alert_reports_its_button_apart_from_a_press_on_it
// ---------------------------------------------------------------------------

type alerts_t = struct {
    bool pressed
    bool closed
}

fn long():string { return 'averyveryveryveryveryveryveryveryveryveryveryverylongfilenamewithnowheretowrap' }

fn alerts_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<alerts_t>
    ui.alert('Plain').show()
    ui.alert('Short').closable().show()
    if !s.closed {
        var alert = ui.alert(long()).closable().response()
        s.pressed = s.pressed || alert.clicked
        s.closed = alert.closed
    }
}

fn alert_test() {
    var s = alerts_t{}
    var runner = runner_of(&s as anyptr, alerts_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var tree = runner.ui.accessibility()
    var plain = tree.nodes[find_text(tree, core.ACCESS_ROLE_ALERT, 'Plain')].bounds
    var short = tree.nodes[find_text(tree, core.ACCESS_ROLE_ALERT, 'Short')].bounds
    var saved = tree.nodes[find_text(tree, core.ACCESS_ROLE_ALERT, long())].bounds
    check(short.h == plain.h, 'the close button adds no height')
    check(saved.h > plain.h, 'the long word breaks onto more lines')
    var c = center_of(saved)
    click_at(&runner, c[0], c[1])
    check(s.pressed && !s.closed, 'a press on the alert is not its button')
    // The button is listed by its name, and takes the keyboard; the first Tab is the short one's.
    tree = runner.ui.accessibility()
    var buttons = all(tree, core.ACCESS_ROLE_BUTTON)
    check(buttons.len() == 2 && tree.nodes[buttons[0]].label == 'Close', 'the close button is named')
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_ENTER)
    check(s.closed, 'Enter on the focused close button closes the alert')
}

// ---------------------------------------------------------------------------
// access.rs: a_closable_badge_lists_its_button_described_by_the_badge
// ---------------------------------------------------------------------------

type tags_t = struct {
    [string; 3] tags
    int count
    bool locked
    bool clicked
}

fn tags_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<tags_t>
    // In a card clicked as a whole, as the tags of an item in a list are.
    var card = ui.row().gap(6.0).p(8.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        ui.badge('Plain').show()
        var kept = 0
        var i = 0
        for i < s.count {
            if !ui.badge(s.tags[i]).closable().closed() {
                s.tags[kept] = s.tags[i]
                kept += 1
            }
            i += 1
        }
        s.count = kept
        s.locked = s.locked || ui.badge('Locked').closable().disabled(true).closed()
    })
    s.clicked = s.clicked || card.clicked
}

fn badge_test() {
    var s = tags_t{count: 3}
    s.tags[0] = 'Rust'
    s.tags[1] = 'Design'
    s.tags[2] = 'Docs'
    var runner = runner_of(&s as anyptr, tags_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var tree = runner.ui.accessibility()
    var plain = tree.nodes[find_text(tree, core.ACCESS_ROLE_LABEL, 'Plain')].bounds
    var rust = tree.nodes[find_text(tree, core.ACCESS_ROLE_LABEL, 'Rust')].bounds
    check(rust.h == plain.h, 'the close button adds no height')
    var button = tree.nodes[find_text(tree, core.ACCESS_ROLE_BUTTON, 'Rust')].bounds
    check(button.x >= rust.x && button.y >= rust.y && button.x + button.w <= rust.x + rust.w && button.y + button.h <= rust.y + rust.h, 'the button is inside the badge')
    // Every button has the same name, and the text of its badge tells them apart.
    check(tree.nodes[find_text(tree, core.ACCESS_ROLE_BUTTON, 'Docs')].label == 'Close', 'every close button is named Close')
    // It takes the keyboard; the first Tab is the first badge's.
    key(&runner, core.KEY_TAB)
    key(&runner, core.KEY_ENTER)
    check(s.count == 2 && s.tags[0] == 'Design' && s.tags[1] == 'Docs', 'Enter closes the focused badge')
    tree = runner.ui.accessibility()
    var c = center_of(tree.nodes[find_text(tree, core.ACCESS_ROLE_BUTTON, 'Docs')].bounds)
    click_at(&runner, c[0], c[1])
    check(s.count == 1 && s.tags[0] == 'Design', 'a click closes a badge')
    check(!s.clicked, 'the button takes its presses from the card')
    tree = runner.ui.accessibility()
    c = center_of(tree.nodes[find_text(tree, core.ACCESS_ROLE_LABEL, 'Design')].bounds)
    click_at(&runner, c[0], c[1])
    check(s.clicked, 'the rest of the badge leaves them to the card')
    // A disabled one is listed as such and ignores presses.
    tree = runner.ui.accessibility()
    var locked = tree.nodes[find_text(tree, core.ACCESS_ROLE_BUTTON, 'Locked')]
    check(locked.disabled, 'a disabled close button is listed as such')
    c = center_of(locked.bounds)
    click_at(&runner, c[0], c[1])
    check(!s.locked, 'a disabled close button ignores presses')
}

// ---------------------------------------------------------------------------
// Spinner and empty state: what Spinner::show and Empty::build place.
// ---------------------------------------------------------------------------

fn spinner_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    ui.spinner().show()
    ui.spinner().size(32.0).show()
    ui.empty('No files').description('Drop files here').show()
}

fn spinner_empty_test() {
    int none = 0
    var runner = runner_of(&none as anyptr, spinner_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var tree = runner.ui.accessibility()
    var spinners = all(tree, core.ACCESS_ROLE_PROGRESS_INDICATOR)
    check(spinners.len() == 2, 'a spinner is a progress indicator')
    if spinners.len() == 2 {
        var theme = core.theme_light(true)
        check(tree.nodes[spinners[0]].bounds.w == theme.font_size + 2.0 && tree.nodes[spinners[1]].bounds.w == 32.0, 'a spinner is as large as asked')
    }
    check(runner.ui.ctx.repaint, 'a spinner asks for the next frame')
    var title = find_text(tree, core.ACCESS_ROLE_LABEL, 'No files')
    var text = find_text(tree, core.ACCESS_ROLE_LABEL, 'Drop files here')
    check(title >= 0 && text >= 0 && tree.nodes[text].bounds.y > tree.nodes[title].bounds.y, 'an empty state shows its title above its description')
}

fn main() {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    g_fonts = tk.font_system_of(&latin[0] as anyptr, 352)
    check(g_fonts.ok, 'the measure face opens')
    tone_test()
    read_once_test()
    alert_test()
    badge_test()
    spinner_empty_test()
    println(g_pass, 'passed,', g_fail, 'failed')
}
