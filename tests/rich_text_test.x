import cpui.core as core
import cpui.render as render
import allocator as ac

// Ports of cpui's rich text tests: ui/rich_text/tests.rs (how runs look), rich/tests.rs (measuring
// across runs, keeping tags whole, the pieces of a line) and tests/integration/rich_text.rs
// (wrapping, links and tags by pointer, keyboard and screen reader, selection, theme colors,
// right-to-left text). Frames draw offscreen through the platform's fonts.
//
// Differences: the accessibility Click action of a_screen_reader_sees_one_text_and_each_link is
// not sent (no action requests in the offscreen harness); the platform's fonts stand in for the
// bundled Noto subsets.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f32 SIZE = 14.0

// ---- ui/rich_text/tests.rs ----

fn run(int kind):core.rich_run_t {
    return core.rich_run_new(0, 1, kind)
}

fn same(render.color_t a, render.color_t b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}

fn test_plain_runs_take_the_paragraph_size_and_color() {
    var t = core.theme_light(true)
    var ink = render.color_hex(0x123456)
    var r = run(core.RUN_KIND_TEXT)
    var look = core.rich_look(&r, t, 17.0, ink, core.rich_inherited_font_t{})
    check(look.font.size == 17.0 && look.font.kind == render.FONT_KIND_UI, 'plain: paragraph size, ui font')
    check(same(look.color, ink) && !look.has_background && look.pad == 0.0 && look.underline == 0.0, 'plain: paragraph color, no background')
}

fn test_styles_combine() {
    var t = core.theme_light(true)
    var bold = run(core.RUN_KIND_TEXT)
    bold.has_weight = true
    bold.weight = render.font_weight_bold()
    bold.has_italic = true
    bold.italic = true
    bold.mono = true
    bold.underline = true
    bold.line_through = true
    var look = core.rich_look(&bold, t, 14.0, t.foreground, core.rich_inherited_font_t{})
    check(look.font.weight == render.font_weight_bold() && look.font.italic && look.font.kind == render.FONT_KIND_MONO, 'styles combine')
    check(look.underline == 1.0 && look.line_through, 'underline and line through')
}

fn test_code_is_monospaced_on_the_muted_background() {
    var i = 0
    for i < 2 {
        var t = core.theme_light(true)
        if i == 1 { t = core.theme_dark(true) }
        var r = run(core.RUN_KIND_CODE)
        var look = core.rich_look(&r, t, 14.0, t.foreground, core.rich_inherited_font_t{})
        check(look.font.kind == render.FONT_KIND_MONO && look.has_background && same(look.background, t.muted), 'code: mono on muted')
        check(look.pad == core.RICH_CODE_PAD && look.radius == t.radius_sm && same(look.color, t.foreground), 'code: pad, radius, color')
        i += 1
    }
}

fn test_links_use_the_accent_and_underline_under_the_pointer() {
    var i = 0
    for i < 2 {
        var t = core.theme_light(true)
        if i == 1 { t = core.theme_dark(true) }
        var link = run(core.RUN_KIND_LINK)
        var rest = core.rich_look(&link, t, 14.0, t.foreground, core.rich_inherited_font_t{})
        check(same(rest.color, t.accent) && rest.underline == 0.0, 'link at rest: accent, no underline')
        link.hover = 1.0
        var over = core.rich_look(&link, t, 14.0, t.foreground, core.rich_inherited_font_t{})
        check(same(over.color, t.accent_hover) && over.underline == 1.0, 'link under the pointer: hover accent, underline')
        i += 1
    }
}

fn test_tags_look_like_neutral_badges() {
    var i = 0
    for i < 2 {
        var t = core.theme_light(true)
        if i == 1 { t = core.theme_dark(true) }
        var tone = core.ui_tone_colors(core.TONE_NEUTRAL, t)
        var tag = run(core.RUN_KIND_TAG)
        var rest = core.rich_look(&tag, t, 14.0, t.muted_foreground, core.rich_inherited_font_t{})
        check(rest.has_background && same(rest.background, tone[0]) && same(rest.color, tone[1]) && rest.pad == core.RICH_TAG_PAD, 'tag: neutral badge')
        check(rest.radius >= 9999.0, 'tag: a pill')
        tag.pressed = true
        var held = core.rich_look(&tag, t, 14.0, tone[1], core.rich_inherited_font_t{})
        check(!same(held.background, tone[0]), 'tag: held darkens')
        i += 1
    }
}

fn test_a_run_s_own_colors_win() {
    var t = core.theme_light(true)
    var ink = render.color_hex(0xff0000)
    var tint = render.color_hex(0x00ff00)
    var kind = 0
    for kind < 4 {
        var r = run(kind)
        r.has_color = true
        r.color = ink
        r.has_background = true
        r.background = tint
        var look = core.rich_look(&r, t, 14.0, t.foreground, core.rich_inherited_font_t{})
        check(same(look.color, ink) && look.has_background && same(look.background, tint), 'a run\'s own colors win')
        kind += 1
    }
}

// ---- rich/tests.rs ----

// A Ui measuring with the platform's fonts, holding `text` as its strings and runs cut at `cuts`
// (end, kind, pad; the last runs to the end).
type fonts_t = struct {
    core.offscreen_t target
    core.app_runner_t runner
}

pub type empty_app_t:core.app_t = struct {
    int n
}

pub fn empty_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.text('x').show()
}

fn fonts(ptr<empty_app_t> app):fonts_t {
    var runner = core.app_runner_new(core.app_runner_app_for(app), 400.0, 300.0)
    var f = fonts_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    f.runner.start()
    return f
}

fn set_runs(ptr<core.ui_core_t> ui, string text, [int; 4] ends, [int; 4] kinds, [f32; 4] pads, int count) {
    ui.begin_build(400.0, 300.0)
    ui.push_text(text)
    var from = 0
    var i = 0
    for i < count {
        var to = ends[i]
        if i + 1 == count { to = text.len() }
        var r = core.rich_run_new(from as u32, to as u32, kinds[i])
        r.look.font = render.font_ui(SIZE)
        r.look.pad = pads[i]
        ui.runs.push(r)
        from = to
        i += 1
    }
}

fn measure(ptr<core.ui_core_t> ui, string s):f32 {
    return core.ui_core_measure_text(ui.measure_model, render.font_ui(SIZE), s).width
}

fn widths_of(ptr<core.ui_core_t> ui, string text, int a, int b):f32 {
    var widths = core.rich_run_widths_t{ui: ui, first: 0, end: ui.runs.len(), base: 0, font: render.font_ui(SIZE)}
    return widths.measure().width_fn(&widths as anyptr, text, a, b)
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.01
}

fn test_a_range_measures_as_its_runs_with_their_padding() {
    var app = empty_app_t{}
    var f = fonts(&app)
    // The frame points the Ui's measuring at this copy's fonts.
    f.target.frame(&f.runner, g_now)
    var ui = &f.runner.ui
    var text = 'plain code'
    set_runs(ui, text, [6, 10, 0, 0], [core.RUN_KIND_TEXT, core.RUN_KIND_CODE, 0, 0], [0.0, 4.0, 0.0, 0.0], 2)
    var whole = widths_of(ui, text, 0, text.len())
    check(near(whole, measure(ui, 'plain ') + measure(ui, 'code') + 8.0), 'a range measures as its runs with their padding')
    // Only the side of a run inside the range has its padding.
    var start = widths_of(ui, text, 3, 8)
    check(near(start, measure(ui, 'in ') + measure(ui, 'co') + 4.0), 'only the side inside the range has padding')
    check(widths_of(ui, text, 3, 3) == 0.0, 'an empty range is 0 wide')
}

fn test_a_tag_keeps_its_words_together_and_breaks_beside() {
    var app = empty_app_t{}
    var f = fonts(&app)
    // The frame points the Ui's measuring at this copy's fonts.
    f.target.frame(&f.runner, g_now)
    var ui = &f.runner.ui
    var text = 'ask @ada lovelace now'
    set_runs(ui, text, [4, 17, 0, 0], [core.RUN_KIND_TEXT, core.RUN_KIND_TAG, core.RUN_KIND_TEXT, 0], [0.0, 6.0, 0.0, 0.0], 3)
    var widths = core.rich_run_widths_t{ui: ui, first: 0, end: 3, base: 0, font: render.font_ui(SIZE)}
    var m = widths.measure()
    check(!m.glued_fn(m.context, 4) && m.glued_fn(m.context, 9) && !m.glued_fn(m.context, 17), 'a tag glues inside, not at its edges')
    var tag = widths_of(ui, text, 4, 17)
    // Room for "ask @ada" but not the whole tag.
    var narrow = tag - 1.0 + measure(ui, 'ask ')
    var lines = core.text_wrap_break_lines(text, narrow, m)
    check(lines.len() == 3 && lines[0].end == 3 && lines[1].start == 4 && lines[1].end == 17 && lines[2].start == 18, 'ask / @ada lovelace / now')
}

fn test_right_to_left_text_is_found() {
    var a = 'hello שלום'
    var b = 'مرحبا'
    var c = 'a⁧b'
    var d = 'hello, 你好, café'
    check(core.rich_has_rtl(a, 0, a.len()) && core.rich_has_rtl(b, 0, b.len()) && core.rich_has_rtl(c, 0, c.len()), 'right to left text is found')
    check(!core.rich_has_rtl(d, 0, d.len()), 'left to right text is not')
}

// Lays out all of the strings as one line in `dir`: the pieces in order, checked to fill the line
// left to right.
fn lay_out(ptr<core.ui_core_t> ui, int dir):(int, int) {
    var from = ui.pieces.len()
    var width = ui.rich_lay_out(0, ui.runs.len(), render.font_ui(SIZE), 0, (ui.strings.len()) as u32, dir, 0)
    var to = ui.pieces.len()
    var last = 0.0 as f32
    if to > from { last = ui.pieces[to - 1].x + ui.pieces[to - 1].w + ui.pieces[to - 1].pad_right }
    check(near(width, last), 'pieces fill the line')
    var i = from + 1
    var ordered = true
    for i < to {
        if !(ui.pieces[i - 1].x < ui.pieces[i].x) { ordered = false }
        i += 1
    }
    check(ordered, 'pieces go left to right')
    return (from, to)
}

fn piece_text(ptr<core.ui_core_t> ui, int k):string {
    return ui.text_slice(core.ui_core_range_t{start: ui.pieces[k].text_start, end: ui.pieces[k].text_end})
}

fn test_pieces_follow_the_visual_order() {
    var app = empty_app_t{}
    var f = fonts(&app)
    // The frame points the Ui's measuring at this copy's fonts.
    f.target.frame(&f.runner, g_now)
    var ui = &f.runner.ui
    var text = 'abc שלום עולם def'
    set_runs(ui, text, [4, 13, 0, 0], [core.RUN_KIND_TEXT, core.RUN_KIND_LINK, core.RUN_KIND_TEXT, 0], [0.0, 0.0, 0.0, 0.0], 3)
    // The Hebrew words read from the right, so the run holding the first is the right piece.
    var span = lay_out(ui, render.TEXT_DIRECTION_LTR)
    check(span[1] - span[0] == 4, 'four pieces')
    if span[1] - span[0] == 4 {
        var k = span[0]
        check(piece_text(ui, k) == 'abc ' && piece_text(ui, k + 1) == 'עולם' && piece_text(ui, k + 2) == 'שלום ' && piece_text(ui, k + 3) == ' def', 'abc, the second word, the first, def')
        check(!ui.pieces[k].rtl && ui.pieces[k + 1].rtl && ui.pieces[k + 2].rtl && !ui.pieces[k + 3].rtl, 'directions of the pieces')
    }
    // In a right-to-left paragraph "def" ends the line, on its left.
    var span2 = lay_out(ui, render.TEXT_DIRECTION_RTL)
    check(span2[1] > span2[0] && piece_text(ui, span2[0]) == 'def' && piece_text(ui, span2[1] - 1) == 'abc', 'def on the left, abc on the right')
}

fn test_padding_goes_on_the_outer_sides_of_a_run() {
    var app = empty_app_t{}
    var f = fonts(&app)
    // The frame points the Ui's measuring at this copy's fonts.
    f.target.frame(&f.runner, g_now)
    var ui = &f.runner.ui
    var text = 'run code'
    set_runs(ui, text, [4, 8, 0, 0], [core.RUN_KIND_TEXT, core.RUN_KIND_CODE, 0, 0], [0.0, 4.0, 0.0, 0.0], 2)
    var span = lay_out(ui, render.TEXT_DIRECTION_LTR)
    check(ui.pieces[span[0] + 1].pad_left == 4.0 && ui.pieces[span[0] + 1].pad_right == 4.0, 'a whole run has room on both sides')
    // A run broken over two lines has room only where it starts and where it ends.
    var from = ui.pieces.len()
    ui.rich_lay_out(0, 2, render.font_ui(SIZE), 0, 6, render.TEXT_DIRECTION_LTR, 0)
    ui.rich_lay_out(0, 2, render.font_ui(SIZE), 6, 8, render.TEXT_DIRECTION_LTR, 1)
    var p = from
    check(ui.pieces.len() - from == 3, 'three pieces over two lines')
    check(ui.pieces[p].pad_left == 0.0 && ui.pieces[p].pad_right == 0.0 && ui.pieces[p + 1].pad_left == 4.0 && ui.pieces[p + 1].pad_right == 0.0 && ui.pieces[p + 2].pad_left == 0.0 && ui.pieces[p + 2].pad_right == 4.0, 'room where it starts and where it ends')
}

fn test_a_tab_reaches_its_stop_from_the_start_of_the_line_across_runs() {
    var app = empty_app_t{}
    var f = fonts(&app)
    // The frame points the Ui's measuring at this copy's fonts.
    f.target.frame(&f.runner, g_now)
    var ui = &f.runner.ui
    var text = 'ii\tc'
    set_runs(ui, text, [1, 4, 0, 0], [core.RUN_KIND_TEXT, core.RUN_KIND_LINK, 0, 0], [0.0, 0.0, 0.0, 0.0], 2)
    var stop = measure(ui, '0') * (4.0 as f32)
    // The second run starts after the first "i", yet its tab ends where one of the whole line
    // would.
    var span = lay_out(ui, render.TEXT_DIRECTION_LTR)
    check(near(ui.pieces[span[1] - 1].x, stop), 'the text after the tab starts at its stop')
    var whole = widths_of(ui, text, 0, text.len())
    check(near(whole, stop + measure(ui, 'c')), 'and is measured so')
}

// Lays out `word` right to left in runs cut at `at` (none for 0); the width of its pieces.
fn split_width(ptr<core.ui_core_t> ui, string word, int at):f32 {
    ui.begin_build(400.0, 300.0)
    ui.push_text(word)
    if at > 0 {
        var first = core.rich_run_new(0, at as u32, core.RUN_KIND_TEXT)
        first.look.font = render.font_ui(SIZE)
        ui.runs.push(first)
    }
    var second = core.rich_run_new(at as u32, word.len() as u32, core.RUN_KIND_TEXT)
    second.look.font = render.font_ui(SIZE)
    ui.runs.push(second)
    var span = lay_out(ui, render.TEXT_DIRECTION_RTL)
    var w = 0.0 as f32
    var k = span[0]
    for k < span[1] {
        w += ui.pieces[k].w
        k += 1
    }
    return w
}

fn test_a_word_split_across_runs_of_one_font_is_shaped_as_one() {
    var app = empty_app_t{}
    var f = fonts(&app)
    // The frame points the Ui's measuring at this copy's fonts.
    f.target.frame(&f.runner, g_now)
    var ui = &f.runner.ui
    // An Arabic word is laid out at its joined width whether it comes in one run or two of the
    // same font, so its letters keep the forms they take within the word.
    var word = 'مرحبا'
    var expected = split_width(ui, word, 0)
    [int; 3] cuts = [2, 4, 6]
    var i = 0
    for i < 3 {
        check(near(split_width(ui, word, cuts[i]), expected), 'a word split across runs is shaped as one')
        i += 1
    }
}

// ---- tests/integration/rich_text.rs ----

type harness_t = struct {
    core.offscreen_t target
    core.app_runner_t runner
}

fn frame(ptr<harness_t> h):core.frame_output_t {
    g_now += 0.016
    return h.target.frame(&h.runner, g_now)
}

fn press_at(ptr<harness_t> h, f32 x, f32 y) {
    var input = &h.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    input.pressed = true
    input.down = true
    frame(h)
}

fn move_to(ptr<harness_t> h, f32 x, f32 y):core.frame_output_t {
    var input = &h.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    return frame(h)
}

fn release(ptr<harness_t> h) {
    var input = &h.runner.ui.ctx.input
    input.released = true
    input.down = false
    frame(h)
}

fn click_at(ptr<harness_t> h, f32 x, f32 y) {
    press_at(h, x, y)
    release(h)
}

fn middle_click_at(ptr<harness_t> h, f32 x, f32 y) {
    var input = &h.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
    input.middle_pressed = true
    input.middle_down = true
    frame(h)
    input = &h.runner.ui.ctx.input
    input.middle_released = true
    input.middle_down = false
    frame(h)
}

fn key(ptr<harness_t> h, int k):core.frame_output_t {
    h.runner.ui.ctx.input.push_key(k)
    return frame(h)
}

// The clipboard the copy key leaves, '' for none.
fn copied(ptr<harness_t> h):string {
    var out = key(h, core.KEY_COPY)
    if !out.has_clipboard { return '' }
    return out.clipboard
}

// The node of the access tree with `role` and label (or value, for a label) `name`.
type found_t = struct {
    bool some
    u64 id
    render.rect_t bounds
    bool disabled
}

fn get(ptr<harness_t> h, int role, string name):found_t {
    var tree = h.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && ((n.has_label && n.label == name) || (n.has_value && n.value == name)) {
            return found_t{some: true, id: n.id, bounds: n.bounds, disabled: n.disabled}
        }
        i += 1
    }
    return found_t{}
}

fn count_role(ptr<harness_t> h, int role):int {
    var tree = h.runner.ui.accessibility()
    var n = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { n += 1 }
        i += 1
    }
    return n
}

fn focused(ptr<harness_t> h):u64 {
    if !h.runner.ui.ctx.focus.focus_set { return 0 }
    return h.runner.ui.ctx.focus.focus
}

fn center_x(render.rect_t r):f32 { return r.x + r.w / 2.0 }
fn center_y(render.rect_t r):f32 { return r.y + r.h / 2.0 }

fn message():string { return 'Assigned to @alice, see the plan and run cargo test now' }

// The same text as plain text and as runs, in a narrow column, and a message with a link and a
// tag.
pub type page_t:core.app_t = struct {
    string text
    [int; 4] cuts
    int cut_count
    vec<string> clicked
    vec<string> middle_clicked
    bool disabled
}

fn page_new(string text, [int; 4] cuts, int cut_count):page_t {
    return page_t{text: text, cuts: cuts, cut_count: cut_count, clicked: vec<string>.alloc(&ac.heap, '', 0), middle_clicked: vec<string>.alloc(&ac.heap, '', 0)}
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).with_gap(10.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(120.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.text(self.text).aria_label('plain').show()
            ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
                var from = 0
                var i = 0
                for i <= self.cut_count {
                    var to = self.text.len()
                    if i < self.cut_count { to = self.cuts[i] }
                    t.text(self.text[from..to])
                    from = to
                    i += 1
                }
            }).aria_label('runs').show()
        })
        var kr = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('Assigned to ')
            t.tag('@alice', 'user 7')
            t.text(', see ')
            t.link('the plan', 'plan')
            t.text(' and run ')
            t.code('cargo test')
            t.text(' ')
            t.bold('now')
        }).selectable().disabled(self.disabled).key_with_response()
        if kr.key.some {
            if kr.response.clicked { self.clicked.push(kr.key.key) } else { self.middle_clicked.push(kr.key.key) }
        }
    })
}

fn page(ptr<page_t> app):harness_t {
    var runner = core.app_runner_new(core.app_runner_app_for(app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    frame(&h)
    return h
}

// The plain paragraph and the paragraph of runs, by their aria labels.
fn label_sizes(ptr<harness_t> h, string text):(render.rect_t, render.rect_t) {
    return (get(h, core.ACCESS_ROLE_LABEL, 'plain').bounds, get(h, core.ACCESS_ROLE_LABEL, 'runs').bounds)
}

fn test_runs_wrap_as_the_same_plain_text_does() {
    [string; 3] texts = ['Lines break after spaces and nowhere inside a word', '中文在字与字之间换行，标点不会出现在行首。', 'Mixed 中文 and English, cut mid word']
    [[int; 4]; 3] cuts = [[3, 11, 12, 30], [6, 15, 30, 0], [2, 9, 20, 0]]
    [int; 3] counts = [4, 3, 3]
    var i = 0
    for i < 3 {
        var app = page_new(texts[i], cuts[i], counts[i])
        var h = page(&app)
        var sizes = label_sizes(&h, texts[i])
        check(sizes[0].w == sizes[1].w && sizes[0].h == sizes[1].h, 'runs wrap as the same plain text does')
        check(sizes[1].h > 30.0, 'and wrap')
        i += 1
    }
}

// Tags with spaces in them near the ends of lines.
pub type tags_t:core.app_t = struct {
    int n
}

pub fn tags_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(150.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('Ask ')
            t.tag_id('@ada lovelace', 1)
            t.text(' or ')
            t.tag_id('@grace hopper', 2)
        }).show()
    })
}

fn test_a_tag_stays_on_one_line() {
    var app = tags_t{}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    var p = get(&h, core.ACCESS_ROLE_LABEL, 'Ask @ada lovelace or @grace hopper')
    check(p.some && p.bounds.h > 30.0, 'the paragraph wraps')
    [string; 2] names = ['@ada lovelace', '@grace hopper']
    var i = 0
    for i < 2 {
        var b = get(&h, core.ACCESS_ROLE_LINK, names[i]).bounds
        check(b.h < 30.0, 'a tag on one line')
        check(b.x >= 0.0 && b.right() <= 150.5, 'inside the column')
        i += 1
    }
}

fn test_clicking_a_link_or_tag_reports_its_key() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    var plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan')
    var alice = get(&h, core.ACCESS_ROLE_LINK, '@alice')
    check(plan.some && alice.some, 'the link and the tag are in the tree')
    click_at(&h, center_x(plan.bounds), center_y(plan.bounds))
    click_at(&h, center_x(alice.bounds), center_y(alice.bounds))
    check(app.clicked.len() == 2 && app.clicked[0] == 'plan' && app.clicked[1] == 'user 7', 'clicks report their keys')
    // Text between them is not a link.
    click_at(&h, alice.bounds.right() + 3.0, center_y(alice.bounds))
    check(app.clicked.len() == 2, 'text between them is not a link')
    // The middle button reports the key apart, and takes no focus.
    plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan')
    middle_click_at(&h, center_x(plan.bounds), center_y(plan.bounds))
    check(app.middle_clicked.len() == 1 && app.middle_clicked[0] == 'plan' && app.clicked.len() == 2, 'a middle click reports apart')
    check(focused(&h) != plan.id, 'a middle click takes no focus')
}

fn test_a_link_shows_a_hand_and_plain_text_an_i_beam() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    var plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan').bounds
    move_to(&h, center_x(plan), center_y(plan))
    var out = move_to(&h, center_x(plan), center_y(plan))
    check(out.cursor == core.CURSOR_POINTER, 'a link shows a hand')
    var alice = get(&h, core.ACCESS_ROLE_LINK, '@alice').bounds
    move_to(&h, alice.x - 20.0, center_y(alice))
    out = move_to(&h, alice.x - 20.0, center_y(alice))
    check(out.cursor == core.CURSOR_TEXT, 'selectable text shows an i-beam')
}

fn test_tab_reaches_links_and_tags_in_order_and_enter_or_space_activates() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    key(&h, core.KEY_TAB)
    check(focused(&h) == get(&h, core.ACCESS_ROLE_LINK, '@alice').id, 'Tab reaches the tag first')
    key(&h, core.KEY_ENTER)
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_SPACE)
    check(app.clicked.len() == 2 && app.clicked[0] == 'user 7' && app.clicked[1] == 'plan', 'Enter and Space activate')
}

fn test_a_screen_reader_sees_one_text_and_each_link() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    var text = get(&h, core.ACCESS_ROLE_LABEL, message())
    check(text.some, 'one text holding all the runs')
    var tree = h.runner.ui.accessibility()
    var names = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == core.ACCESS_ROLE_LINK && tree.nodes[i].has_label { names.push(tree.nodes[i].label) }
        i += 1
    }
    check(names.len() == 2 && names[0] == '@alice' && names[1] == 'the plan', 'each link, in order')
    // Each link has its own bounds, inside the paragraph's.
    var p = text.bounds
    var l = get(&h, core.ACCESS_ROLE_LINK, 'the plan').bounds
    check(p.x <= l.x && l.right() <= p.right() && p.y <= l.y && l.bottom() <= p.bottom(), 'inside the paragraph')
    check(l.w < p.w, 'its own bounds')
    // A screen reader's click on a link reports its key.
    var plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan')
    check(h.runner.ui.ctx.accessibility_action(plan.id, core.ACCESS_ACTION_CLICK, core.ACCESS_DATA_NONE, '', 0.0), 'a screen reader can click the link')
    frame(&h)
    check(app.clicked.len() == 1 && app.clicked[0] == 'plan', 'a screen reader\'s click reports the link\'s key')
}

fn test_selecting_across_runs_copies_plain_text() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    var p = get(&h, core.ACCESS_ROLE_LABEL, message()).bounds
    // A triple click on plain text selects everything.
    var alice = get(&h, core.ACCESS_ROLE_LINK, '@alice').bounds
    var i = 0
    for i < 3 {
        click_at(&h, alice.x - 20.0, center_y(alice))
        i += 1
    }
    check(copied(&h) == message(), 'a triple click copies the whole message')
    // Dragging from the paragraph's start to past its end.
    press_at(&h, p.x + 1.0, p.y + 5.0)
    move_to(&h, 390.0, 290.0)
    release(&h)
    check(copied(&h) == message(), 'a drag across copies it as plain text')
    check(app.clicked.len() == 0, 'selecting clicks nothing')
}

fn test_links_and_tags_take_their_colors_from_the_theme() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    var theme = core.theme_light(true).with_accent(render.color_hex(0xff0000))
    theme.motion = 0.0
    h.runner.ui.ctx.settings.theme = theme
    frame(&h)
    frame(&h)
    // Some of the link's ink is the accent.
    var l = get(&h, core.ACCESS_ROLE_LINK, 'the plan').bounds
    var accent = false
    var y = l.y as int
    for y < l.bottom() as int {
        var x = l.x as int
        for x < l.right() as int {
            var px = h.target.target.pixel_at(x, y)
            var red = (px >> 16) & 0xff
            var green = (px >> 8) & 0xff
            if red > 230 && green < 77 { accent = true }
            x += 1
        }
        y += 1
    }
    check(accent, 'the link is drawn in the accent')
    // The tag's room left of its text is the muted color, as on a neutral badge.
    var a = get(&h, core.ACCESS_ROLE_LINK, '@alice').bounds
    var room = h.target.target.pixel_at((a.x + 2.0) as int, center_y(a) as int)
    var muted = theme.muted.argb()
    var close = true
    u32 shift = 0
    for shift < 24 {
        var d = (((room >> shift) & 0xff) as int) - (((muted >> shift) & 0xff) as int)
        if d < -5 || d > 5 { close = false }
        shift += 8
    }
    check(close, 'the tag sits on the muted color')
}

// Ui::with_theme: a paragraph of runs built in the scope takes the scope's colors, its links the
// scope's accent and its selection the scope's selection color; one outside keeps the app's.
pub type scoped_page_t:core.app_t = struct {
    core.theme_t scoped
}

pub fn scoped_page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).gap(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('Open ')
            t.link('the plan', 'plan')
        }).show()
        ui.with_theme(self.scoped, fn(ptr<core.ui_core_t> ui) {
            ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
                t.text('Read ')
                t.link('the notes', 'notes')
            }).selectable().show()
        })
    })
}

// Whether a pixel within `r` passes: red, green or exact.
fn any_pixel(ptr<harness_t> h, render.rect_t r, int kind, u32 exact):bool {
    var y = r.y as int
    for y < r.bottom() as int {
        var x = r.x as int
        for x < r.right() as int {
            var px = h.target.target.pixel_at(x, y)
            var red = (px >> 16) & 0xff
            var green = (px >> 8) & 0xff
            var blue = px & 0xff
            if kind == 0 && red > 230 && green < 77 && blue < 77 { return true }
            if kind == 1 && green > 200 && red < 77 && blue < 77 { return true }
            if kind == 2 && (px & 0x00ffffff) == exact { return true }
            x += 1
        }
        y += 1
    }
    return false
}

fn test_a_paragraph_under_a_scoped_theme_takes_its_colors() {
    var scoped = core.theme_light(true).with_accent(render.color_hex(0xff0000))
    scoped.accent_hover = render.color_hex(0xff0000)
    scoped.selection = render.color_hex(0x0000ff)
    scoped.motion = 0.0
    var app = scoped_page_t{scoped: scoped}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    frame(&h)
    var plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan').bounds
    var notes = get(&h, core.ACCESS_ROLE_LINK, 'the notes').bounds
    check(notes.w > 0.0 && plan.w > 0.0, 'scoped: both links laid out')
    check(any_pixel(&h, notes, 0, 0), 'scoped: the link in the scope is drawn in its accent')
    check(!any_pixel(&h, plan, 0, 0), 'scoped: the link outside keeps the app accent')
    // A change of the scoped theme alone redraws the paragraph in it.
    var green = core.theme_light(true).with_accent(render.color_hex(0x00ff00))
    green.accent_hover = render.color_hex(0x00ff00)
    green.selection = render.color_hex(0x0000ff)
    green.motion = 0.0
    app.scoped = green
    frame(&h)
    frame(&h)
    check(any_pixel(&h, notes, 1, 0) && !any_pixel(&h, notes, 0, 0), 'scoped: the changed scope redraws its link')
    // The selection band takes the scope's selection color.
    var p = get(&h, core.ACCESS_ROLE_LABEL, 'Read the notes').bounds
    var i = 0
    for i < 3 {
        click_at(&h, p.x + 4.0, center_y(p))
        i += 1
    }
    frame(&h)
    check(any_pixel(&h, p, 2, 0x0000ff), 'scoped: the selection is drawn in the scope selection color')
}

fn test_a_disabled_paragraph_has_no_reachable_links() {
    var app = page_new('', [0, 0, 0, 0], 0)
    app.disabled = true
    var h = page(&app)
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_ENTER)
    var plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan')
    check(plan.some && plan.disabled, 'the link is listed as disabled')
    // Its bounds are its own, not the paragraph's, so the click below lands on the link.
    var p = get(&h, core.ACCESS_ROLE_LABEL, message()).bounds
    check(plan.bounds.w < p.w / 3.0, 'its own bounds')
    click_at(&h, center_x(plan.bounds), center_y(plan.bounds))
    check(app.clicked.len() == 0, 'a disabled link reports no click')
}

// A link that the app disables while it has focus.
pub type disabling_t:core.app_t = struct {
    bool disabled
    rich_key_t clicked
    bool enter
}

pub fn disabling_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var k = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        t.text('See ')
        t.link_id('docs', 1)
    }).disabled(self.disabled).clicked_key()
    if k.some { self.clicked = rich_key_t{some: true, key: k.id} }
    if ui.key_pressed(core.KEY_ENTER) { self.enter = true }
}

fn test_a_focused_link_disabled_with_its_paragraph_lets_enter_through() {
    var app = disabling_t{}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_ENTER)
    check(app.clicked.some && app.clicked.key == 1 && !app.enter, 'the link takes Enter')
    app = disabling_t{disabled: true}
    frame(&h)
    key(&h, core.KEY_ENTER)
    check(!app.clicked.some && app.enter, 'disabled, Enter goes through as past a disabled button')
}

// Text that does not fit, ending in a link.
pub type cut_t:core.app_t = struct {
    f32 width
    rich_key_t clicked
}

type rich_key_t = struct {
    bool some
    u64 key
}

pub fn cut_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).w_px(self.width)).children(fn(ptr<core.ui_core_t> ui) {
        var k = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('A line much too long to fit in a narrow column, and then ')
            t.link_id('hidden', 9)
        }).truncate().clicked_key()
        if k.some { self.clicked = rich_key_t{some: true, key: k.id} }
    })
}

fn test_a_link_cut_off_by_the_ellipsis_cannot_be_reached() {
    var app = cut_t{width: 600.0}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    // Shown in full, it is a link like any other.
    key(&h, core.KEY_TAB)
    var hidden = get(&h, core.ACCESS_ROLE_LINK, 'hidden')
    check(hidden.some && focused(&h) == hidden.id, 'shown in full, Tab reaches it')
    // Cut off while focused: focus leaves it, and screen readers no longer list it.
    app.width = 200.0
    frame(&h)
    frame(&h)
    check(focused(&h) == 0, 'cut off, focus leaves it')
    check(count_role(&h, core.ACCESS_ROLE_LINK) == 0, 'screen readers no longer list it')
    key(&h, core.KEY_ENTER)
    key(&h, core.KEY_TAB)
    key(&h, core.KEY_ENTER)
    check(focused(&h) == 0 && !app.clicked.some, 'nothing reaches it')
}

// A paragraph taller than its scroll area, with a link on every line.
pub type tall_t:core.app_t = struct {
    int n
}

fn words():[string; 8] {
    return ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight']
}

pub fn tall_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.scroll().w_px(200.0).h_px(60.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            var w = words()
            var i = 0
            for i < 8 {
                t.text('Line ')
                t.link(w[i], w[i])
                t.text('\n')
                i += 1
            }
        }).show()
    })
}

fn test_tab_scrolls_each_link_of_a_tall_paragraph_into_view() {
    var app = tall_t{}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    var w = words()
    var i = 0
    for i < 9 {
        var word = w[i % 8]
        if i == 8 {
            // Wrap from the last link to the first, even though the first has scrolled away.
            var b0 = get(&h, core.ACCESS_ROLE_LINK, word).bounds
            check(b0.y < 0.0 && b0.bottom() <= 0.0, 'the first link has scrolled away')
        }
        key(&h, core.KEY_TAB)
        frame(&h)
        var link = get(&h, core.ACCESS_ROLE_LINK, word)
        check(link.some && focused(&h) == link.id, 'Tab reaches the next link')
        check(link.bounds.y >= 0.0 && link.bounds.bottom() <= 60.5, 'and scrolls it into view')
        i += 1
    }
}

// A right-to-left paragraph with a link in each direction.
pub type hebrew_t:core.app_t = struct {
    rich_key_t clicked
}

pub fn hebrew_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).w_px(360.0)).children(fn(ptr<core.ui_core_t> ui) {
        var k = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('שלום ')
            t.link_id('עולם', 1)
            t.text(' and ')
            t.link_id('world', 2)
        }).w_fill().selectable().clicked_key()
        if k.some { self.clicked = rich_key_t{some: true, key: k.id} }
    })
}

fn test_a_right_to_left_paragraph_starts_at_the_right() {
    var app = hebrew_t{}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    var p = get(&h, core.ACCESS_ROLE_LABEL, 'שלום עולם and world').bounds
    var he = get(&h, core.ACCESS_ROLE_LINK, 'עולם').bounds
    var en = get(&h, core.ACCESS_ROLE_LINK, 'world').bounds
    // The first word is at the right edge and the Hebrew link left of it; the Latin words come
    // last, leftmost.
    check(he.right() < p.right() - 20.0, 'the Hebrew link is left of the first word')
    check(en.right() < he.x, 'world is left of the Hebrew link')
    check(en.x > p.x, 'the line ends on the left')
    click_at(&h, center_x(he), center_y(he))
    check(app.clicked.some && app.clicked.key == 1, 'the Hebrew link clicks')
    click_at(&h, center_x(en), center_y(en))
    check(app.clicked.some && app.clicked.key == 2, 'the Latin link clicks')
    // Dragging from the right edge over the first word selects the logical start.
    var y = center_y(p)
    press_at(&h, p.right() - 1.0, y)
    move_to(&h, he.right() + 2.0, y)
    release(&h)
    var c = copied(&h)
    check(c == 'שלום' || c == 'שלום ', 'the drag selects the first word')
}

// Edge cases: nothing at all, empty runs, a line break and a truncated line.
pub type edges_t:core.app_t = struct {
    int n
}

pub fn edges_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(160.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        }).show()
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('')
            t.link_id('', 1)
            t.bold('first\n')
            t.code('second')
        }).selectable().show()
        ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.bold('Ada: ')
            t.text('a line much too long to fit in the column')
        }).truncate().show()
    })
}

fn test_empty_runs_line_breaks_and_truncation_lay_out() {
    var app = edges_t{}
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 300.0)
    var h = harness_t{target: core.offscreen_new(400.0, 300.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    var truncated = get(&h, core.ACCESS_ROLE_LABEL, 'Ada: a line much too long to fit in the column').bounds
    var lines = get(&h, core.ACCESS_ROLE_LABEL, 'first\nsecond').bounds
    var line = truncated.h
    check(line > 10.0 && line < 30.0, 'one line')
    check(lines.h > line * (1.5 as f32), 'the line break starts a second line')
    check(truncated.w <= 160.5, 'the truncated line fits the column')
    // Triple click selects the runs around the line break.
    var i = 0
    for i < 3 {
        click_at(&h, lines.x + 4.0, lines.y + 4.0)
        i += 1
    }
    check(copied(&h) == 'first\nsecond', 'a triple click selects across the line break')
    // A link without text is neither listed nor reached.
    check(count_role(&h, core.ACCESS_ROLE_LINK) == 0, 'a link without text is not listed')
    key(&h, core.KEY_TAB)
    check(focused(&h) == 0, 'nothing has focus')
}

// Element::key_with_response gives the key of a click or a middle click, with the response.
fn test_key_with_response_tells_a_click_from_a_middle_click() {
    var app = page_new('', [0, 0, 0, 0], 0)
    var h = page(&app)
    var plan = get(&h, core.ACCESS_ROLE_LINK, 'the plan').bounds
    middle_click_at(&h, center_x(plan), center_y(plan))
    click_at(&h, center_x(plan), center_y(plan))
    check(app.middle_clicked.len() == 1 && app.clicked.len() == 1, 'a middle click and a click, each with the key')
}

// Letters of one paragraph in alternating colors, or all in one.
pub type letters_t:core.app_t = struct {
    string text
    string tail
    bool split
}

// The byte length of the UTF-8 character that starts with `lead`.
fn utf8_len(u8 lead):int {
    if lead < 0x80 { return 1 }
    if lead < 0xe0 { return 2 }
    if lead < 0xf0 { return 3 }
    return 4
}

pub fn letters_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> rt) {
        if self.split {
            var at = 0
            var i = 0
            for at < self.text.len() {
                var n = utf8_len(self.text[at])
                var color = render.color_hex(0xff0000)
                if i % 2 == 1 { color = render.color_hex(0x0000ff) }
                rt.text(self.text[at..at + n]).text_color(color)
                at += n
                i += 1
            }
        } else {
            rt.text(self.text).text_color(render.color_hex(0))
        }
        var b = 0
        for b < self.tail.len() {
            var m = utf8_len(self.tail[b])
            rt.text(self.tail[b..b + m]).text_color(render.color_hex(0))
            b += m
        }
    }).text_size(12.0).show()
}

fn letters(ptr<letters_t> app):harness_t {
    var runner = core.app_runner_new(core.app_runner_app_for(app), 180.0, 40.0)
    var h = harness_t{target: core.offscreen_new(180.0, 40.0, 1.0), runner: runner}
    h.runner.start()
    frame(&h)
    return h
}

// The platform's fonts stand in for the Noto subsets the Rust test adds.
fn test_changing_color_between_letters_keeps_their_positions() {
    [string; 3] texts = ['与执行中…', '（「中', 'العربية']
    [string; 3] tails = [' 2s', ' 2s', '']
    var t = 0
    for t < 3 {
        var whole_app = letters_t{text: texts[t], tail: tails[t], split: false}
        var whole = letters(&whole_app)
        frame(&whole)
        var colored_app = letters_t{text: texts[t], tail: tails[t], split: true}
        var colored = letters(&colored_app)
        frame(&colored)
        // Both inks have zero green, so this channel records coverage even across color changes.
        var same_ink = true
        var y = 0
        for y < 40 {
            var x = 0
            for x < 180 {
                var a = whole.target.target.pixel_at(x, y) & 0xff00
                var b = colored.target.target.pixel_at(x, y) & 0xff00
                if a != b { same_ink = false }
                x += 1
            }
            y += 1
        }
        check(same_ink, 'changing color between letters keeps their positions')
        if !same_ink { println('  in', texts[t]) }
        t += 1
    }
}

fn main() {
    test_plain_runs_take_the_paragraph_size_and_color()
    test_styles_combine()
    test_code_is_monospaced_on_the_muted_background()
    test_links_use_the_accent_and_underline_under_the_pointer()
    test_tags_look_like_neutral_badges()
    test_a_run_s_own_colors_win()
    test_a_range_measures_as_its_runs_with_their_padding()
    test_a_tag_keeps_its_words_together_and_breaks_beside()
    test_right_to_left_text_is_found()
    test_pieces_follow_the_visual_order()
    test_padding_goes_on_the_outer_sides_of_a_run()
    test_a_tab_reaches_its_stop_from_the_start_of_the_line_across_runs()
    test_a_word_split_across_runs_of_one_font_is_shaped_as_one()
    test_runs_wrap_as_the_same_plain_text_does()
    test_a_tag_stays_on_one_line()
    test_clicking_a_link_or_tag_reports_its_key()
    test_a_link_shows_a_hand_and_plain_text_an_i_beam()
    test_tab_reaches_links_and_tags_in_order_and_enter_or_space_activates()
    test_a_screen_reader_sees_one_text_and_each_link()
    test_selecting_across_runs_copies_plain_text()
    test_links_and_tags_take_their_colors_from_the_theme()
    test_a_paragraph_under_a_scoped_theme_takes_its_colors()
    test_a_disabled_paragraph_has_no_reachable_links()
    test_a_focused_link_disabled_with_its_paragraph_lets_enter_through()
    test_a_link_cut_off_by_the_ellipsis_cannot_be_reached()
    test_tab_scrolls_each_link_of_a_tall_paragraph_into_view()
    test_a_right_to_left_paragraph_starts_at_the_right()
    test_empty_runs_line_breaks_and_truncation_lay_out()
    test_changing_color_between_letters_keeps_their_positions()
    test_key_with_response_tells_a_click_from_a_middle_click()
    println('rich_text tests:', g_pass, 'passed,', g_fail, 'failed')
}
